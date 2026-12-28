--!strict

--[[
    Spawns and runs the enemies.

    Every Part tagged "EnemySpawn" with an "EnemyType" attribute gets one enemy, which
    respawns there a while after it is defeated. An "EnemyVariant" attribute (Small,
    Normal or Large) fixes its size; without one, each spawn rolls a size. Enemies are shared: everyone sees and
    fights the same one. Each player who damaged an enemy gets their own drop roll and
    their own XP orbs when it falls. Idle enemies stroll around their spawn point.

    Another service can also order one (`EnemyService.spawn`: the dungeon's machines and bosses,
    DungeonService). It comes once, drops nothing but XP, and can have several second attacks.

    The brain (Shared.Combat.EnemyBrain) decides what to do; this service measures
    distances, moves the Humanoid, and applies hits. Health is the server's own number,
    copied to the model's "Health" attribute for the clients' health bars.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Drops = require(Shared.Combat.Drops)
local EnemyBrain = require(Shared.Combat.EnemyBrain)
local Enemies = require(Shared.Config.Enemies)
local Inventory = require(Shared.Inventory.Inventory)
local Party = require(Shared.Dungeon.Party)
local Remotes = require(Shared.Net.Remotes)
local Items = require(Shared.Config.Items)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Strike = require(Shared.Combat.Strike)

local CollisionGroups = require(script.Parent.Parent.World.CollisionGroups)
local EnemyModels = require(script.Parent.Parent.World.EnemyModels)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlayerHealth = require(script.Parent.PlayerHealth)
local XpOrbService = require(script.Parent.XpOrbService)

local SPAWN_TAG = "EnemySpawn"
local ENEMY_TAG = "Enemy"
local TICK_SECONDS = 0.1
local WINDUP_COLOR = Color3.fromHex("#F4EBD8")

export type Enemy = {
    id: string,
    definition: Enemies.EnemyDefinition,
    -- Where it lives, and the marker it comes back at (nil for one that was ordered).
    home: Vector3,
    spawnPoint: BasePart?,
    order: Order?,
    model: Model,
    root: BasePart,
    humanoid: Humanoid,
    core: BasePart,
    coreColor: Color3,
    coreSize: Vector3,
    body: { BasePart },
    health: number,
    brain: EnemyBrain.Brain,
    -- Players who damaged it, so each of them is rewarded.
    attackers: { [Player]: boolean },
    -- The player it is chasing this tick.
    target: Player?,
    -- Players already hit by the charge under way, so a charge hits each of them once.
    chargeHits: { [Player]: boolean },
    -- Where a slam will land, and where the move under way began.
    slamAt: Vector3?,
    movedFrom: Vector3,
}

-- A body of its own, with whoever moves it elsewhere (Boss/Duelist): here it only has its
-- health, and whatever hangs on that. `kind` is what the screens know it by, and it stays for
-- so many seconds once it has fallen.
export type Own = { kind: string, build: (position: Vector3, scale: number) -> EnemyModels.Built, stays: number }

-- An enemy made for somebody. `at` is a point on the ground.
export type Order = {
    -- (nil: a machine like those in the valley, of the definition's type.)
    own: Own?,
    definition: Enemies.EnemyDefinition,
    at: Vector3,
    -- If it has more than one second attack: it changes to another after each.
    moves: { Enemies.Special }?,
    -- Where a leap at this point may land (nil: right there).
    landing: ((point: Vector3) -> Vector3)?,
    -- What a blow of its does to this player (nil: all of it), and what else happens then.
    hurts: ((player: Player, amount: number) -> number)?,
    -- A blow of its went through a player who dashed.
    dodged: ((player: Player) -> ())?,
    -- What is left of a blow of this player's (nil: all of it).
    takes: ((amount: number, player: Player) -> number)?,
    -- A charged blow of theirs has landed on it.
    struckHard: ((player: Player) -> ())?,
    -- A second attack is over, and this is the way it took, on the ground.
    moved: ((special: Enemies.Special, from: Vector3, to: Vector3) -> ())?,
    -- Runs once it has fallen, by this player's blow.
    fallen: ((player: Player) -> ())?,
    -- Who gets its experience, and how many times over.
    pays: () -> { [Player]: number },
}

-- Anything else the player's strike can hit, such as a boss (BossService): it lands
-- its own damage.
export type Target = {
    id: string,
    model: Model,
    root: BasePart,
    damage: (player: Player, amount: number) -> (),
}

local EnemyService = {}

local enemies: { [string]: Enemy } = {}
local others: { [string]: Target } = {}
local folder: Folder? = nil
local nextId = 0
local random = Random.new()

local function rootOf(player: Player): BasePart?
    local character = player.Character
    if character == nil then
        return nil
    end
    if character:GetAttribute(Party.Down) == true then
        return nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil
    end
    return root
end

local function flatDistance(a: Vector3, b: Vector3): number
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function closestPlayer(position: Vector3): (Player?, number?)
    local best: Player? = nil
    local bestDistance: number? = nil
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if root ~= nil then
            local distance = (root.Position - position).Magnitude
            if bestDistance == nil or distance < bestDistance then
                best = player
                bestDistance = distance
            end
        end
    end
    return best, bestDistance
end

local function setCore(enemy: Enemy, windup: boolean)
    local info = TweenInfo.new(if windup then enemy.definition.windupSeconds else 0.2)
    TweenService:Create(enemy.core, info, {
        Color = if windup then WINDUP_COLOR else enemy.coreColor,
        Size = if windup then enemy.coreSize * 1.6 else enemy.coreSize,
    }):Play()
end

-- False if the blow didn't reach them: they dashed, or are down already.
local function hitPlayer(enemy: Enemy, player: Player, damage: number?): boolean
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if character == nil or humanoid == nil or humanoid.Health <= 0 or character:GetAttribute(Party.Down) == true then
        return false
    end
    -- A dash at the right moment dodges the hit.
    local guard = character:GetAttribute("GuardUntil")
    local order = enemy.order
    if type(guard) == "number" and os.clock() < guard then
        if order ~= nil and order.dodged ~= nil then
            order.dodged(player)
        end
        return false
    end
    local amount = damage or enemy.definition.damage
    if order ~= nil and order.hurts ~= nil then
        amount = order.hurts(player, amount)
    end
    if amount > 0 then
        PlayerHealth.hurt(humanoid, amount)
    end
    -- CombatService reads this to hold off health regen while the player is in a fight.
    character:SetAttribute("LastHitAt", os.clock())
    return true
end

-- A blow of one that is moved elsewhere.
function EnemyService.hit(enemy: Enemy, player: Player, damage: number): boolean
    return hitPlayer(enemy, player, damage)
end

local spawnEnemy: (spawnPoint: BasePart) -> ()
local create: (definition: Enemies.EnemyDefinition, position: Vector3, own: Own?) -> Enemy

-- What else happens when a machine goes down (the expedition board counts them).
type DefeatedCallback = (
    player: Player,
    data: PlayerDataSchema.PlayerData,
    enemy: Enemies.EnemyTypeId,
    cameFrom: Vector3
) -> ()
local defeatedCallbacks: { DefeatedCallback } = {}

-- Calls back for every player who helped bring a machine down, before their state is sent.
function EnemyService.onDefeated(callback: DefeatedCallback)
    table.insert(defeatedCallbacks, callback)
end

local function reward(enemy: Enemy)
    local order = enemy.order
    if order ~= nil then
        for player, times in order.pays() do
            if player.Parent ~= nil and PlayerDataService.getData(player) ~= nil then
                XpOrbService.drop(player, enemy.root.Position, enemy.definition.xp * times)
            end
        end
        return
    end
    for player in enemy.attackers do
        local data = if player.Parent ~= nil then PlayerDataService.getData(player) else nil
        if data ~= nil then
            local capacity = PlayerDataService.getCapacity(player)
            local rolled = Drops.roll(enemy.definition.drops, function()
                return random:NextNumber()
            end)
            for _, itemId: Items.ItemId in Items.order do
                local amount = rolled[itemId]
                if amount ~= nil then
                    Inventory.add(data.Inventory, itemId, amount, capacity)
                end
            end
            PlayerDataService.notify(player, `{enemy.definition.displayName} defeated`, "Success")
            XpOrbService.drop(player, enemy.root.Position, enemy.definition.xp)
            for _, callback in defeatedCallbacks do
                callback(player, data, enemy.definition.id, enemy.home)
            end
            PlayerDataService.replicate(player)
        end
    end
end

local function defeat(enemy: Enemy, by: Player)
    enemies[enemy.id] = nil
    reward(enemy)
    enemy.model:SetAttribute("State", "Defeated")
    enemy.humanoid:Move(Vector3.zero)
    enemy.root.Anchored = true
    -- It falls apart into scrap: every piece comes loose, scatters, then fades.
    for _, instance in enemy.model:GetDescendants() do
        if instance:IsA("Motor6D") or instance:IsA("WeldConstraint") then
            instance:Destroy()
        end
    end
    for _, part in enemy.body do
        part.Massless = false
        part.CanCollide = true
        part.AssemblyLinearVelocity =
            Vector3.new(random:NextNumber(-14, 14), random:NextNumber(10, 22), random:NextNumber(-14, 14))
        part.AssemblyAngularVelocity =
            Vector3.new(random:NextNumber(-8, 8), random:NextNumber(-8, 8), random:NextNumber(-8, 8))
    end
    enemy.core.Anchored = true
    TweenService:Create(enemy.core, TweenInfo.new(0.4), { Transparency = 1, Size = enemy.coreSize * 2.5 }):Play()
    task.delay(1.2, function()
        for _, part in enemy.body do
            if part.Parent ~= nil then
                TweenService:Create(part, TweenInfo.new(0.6), { Transparency = 1 }):Play()
            end
        end
    end)
    local order = enemy.order
    local own = if order ~= nil then order.own else nil
    task.delay(if own ~= nil then own.stays else 2, function()
        enemy.model:Destroy()
    end)
    local spawnPoint = enemy.spawnPoint
    if spawnPoint ~= nil then
        task.delay(enemy.definition.respawnSeconds, function()
            if spawnPoint.Parent ~= nil then
                spawnEnemy(spawnPoint)
            end
        end)
    end
    if order ~= nil and order.fallen ~= nil then
        order.fallen(by)
    end
end

spawnEnemy = function(spawnPoint: BasePart)
    local typeName = spawnPoint:GetAttribute("EnemyType")
    if not Enemies.isEnemyTypeId(typeName) then
        warn(`[EnemyService] {spawnPoint:GetFullName()} has an unknown EnemyType: {tostring(typeName)}`)
        return
    end
    local fixedVariant = spawnPoint:GetAttribute("EnemyVariant")
    local variant: Enemies.Variant = if Enemies.isVariant(fixedVariant)
        then fixedVariant :: Enemies.Variant
        else Enemies.rollVariant(random:NextNumber())
    local enemy = create(Enemies.resolve(typeName :: Enemies.EnemyTypeId, variant), spawnPoint.Position)
    enemy.spawnPoint = spawnPoint
end

create = function(definition: Enemies.EnemyDefinition, position: Vector3, own: Own?): Enemy
    local built: EnemyModels.Built? = nil
    if own ~= nil then
        built = own.build(position, definition.scale)
    end
    -- Final art when it has been imported; the greybox otherwise, or if the art fails.
    local template = if built == nil then EnemyModels.template(definition.id) else nil
    if template ~= nil then
        local fromArt = if definition.id == "Sentinel"
            then EnemyModels.sentinelFromArt
            else EnemyModels.scavengerFromArt
        local ok, result = pcall(fromArt, template, position, definition.scale)
        if ok then
            built = result
        else
            warn(`[EnemyService] {definition.id} art failed, using the greybox: {result}`)
        end
    end
    if built == nil then
        built = if definition.id == "Sentinel"
            then EnemyModels.sentinel(position, definition.scale)
            else EnemyModels.scavenger(position, definition.scale)
    end
    assert(built ~= nil, "enemy model")

    nextId += 1
    local id = `{definition.id}{nextId}`
    built.model.Name = id
    built.model:SetAttribute("EnemyId", id)
    built.model:SetAttribute("EnemyType", if own ~= nil then own.kind else definition.id)
    built.model:SetAttribute("Variant", definition.variant)
    built.model:SetAttribute("Scale", definition.scale)
    built.model:SetAttribute("DisplayName", definition.displayName)
    built.model:SetAttribute("Level", definition.level)
    -- How far the top of the model sits above the root, so nameplates clear big bodies.
    local box, boxSize = built.model:GetBoundingBox()
    built.model:SetAttribute("TopOffset", box.Position.Y + boxSize.Y / 2 - built.root.Position.Y)
    built.model:SetAttribute("Health", definition.health)
    built.model:SetAttribute("MaxHealth", definition.health)
    built.model:SetAttribute("State", "Idle")
    built.humanoid.WalkSpeed = definition.walkSpeed
    for _, state in
        {
            Enum.HumanoidStateType.FallingDown,
            Enum.HumanoidStateType.Ragdoll,
            Enum.HumanoidStateType.Climbing,
            Enum.HumanoidStateType.Seated,
        }
    do
        built.humanoid:SetStateEnabled(state, false)
    end
    CollisionGroups.assign(built.model, CollisionGroups.Enemies)
    CollectionService:AddTag(built.model, ENEMY_TAG)
    built.model.Parent = folder
    if not built.root.Anchored then
        built.root:SetNetworkOwner(nil)
    end

    -- Spawned enemies start their first stroll at different times.
    local brain = EnemyBrain.new(os.clock())
    brain.nextWanderAt = os.clock() + random:NextNumber(0, 3)
    local enemy: Enemy = {
        id = id,
        definition = definition,
        home = position,
        spawnPoint = nil,
        order = nil,
        model = built.model,
        root = built.root,
        humanoid = built.humanoid,
        core = built.core,
        coreColor = built.core.Color,
        coreSize = built.core.Size,
        body = built.body,
        health = definition.health,
        brain = brain,
        attackers = {},
        target = nil,
        chargeHits = {},
        slamAt = nil,
        movedFrom = position,
    }
    enemies[id] = enemy
    return enemy
end

-- Makes an enemy to order. Its model has everything a wild one has.
function EnemyService.spawn(order: Order): Enemy
    -- (The markers of the wild ones stand a stud over the ground, and so does this.)
    local own = order.own
    local enemy = create(order.definition, if own ~= nil then order.at else order.at + Vector3.yAxis, own)
    enemy.order = order
    return enemy
end

-- Takes it away without a trace: nobody is rewarded and nothing comes back.
function EnemyService.remove(enemy: Enemy)
    enemies[enemy.id] = nil
    enemy.model:Destroy()
end

-- After a second attack: another one, if it has more than one.
local function changeMove(enemy: Enemy)
    local moves = if enemy.order ~= nil then enemy.order.moves else nil
    if moves == nil or #moves < 2 then
        return
    end
    local next = moves[random:NextInteger(1, #moves)]
    if next ~= enemy.definition.special then
        enemy.definition = Enemies.withSpecial(enemy.definition, next)
    end
end

-- Sends a one-off effect (sound, telegraph, shockwave) to every client.
-- `seconds` is how long the move lasts and `radius` how far it reaches, where they apply.
local function fx(enemy: Enemy, kind: string, position: Vector3?, seconds: number?, radius: number?)
    Net.event(Remotes.EnemyFx):FireAllClients(enemy.model, kind, position, seconds, radius)
end

local function faceTowards(enemy: Enemy, point: Vector3)
    local position = enemy.root.Position
    local look = Vector3.new(point.X, position.Y, point.Z)
    if (look - position).Magnitude > 0.1 then
        enemy.root.CFrame = CFrame.lookAt(position, look)
    end
end

local function startSpecial(enemy: Enemy, special: Enemies.Special, target: Player?)
    local root = if target ~= nil then rootOf(target) else nil
    local position = enemy.root.Position
    local aim = if root ~= nil then root.Position else position + enemy.root.CFrame.LookVector * 10
    local flat = Vector3.new(aim.X - position.X, 0, aim.Z - position.Z)
    local direction = if flat.Magnitude > 0.1 then flat.Unit else enemy.root.CFrame.LookVector
    enemy.movedFrom = position
    if special.kind == "Charge" then
        -- A straight dash past where the player stood: sidestep it.
        table.clear(enemy.chargeHits)
        faceTowards(enemy, position + direction)
        enemy.humanoid.WalkSpeed = special.speed
        enemy.humanoid:MoveTo(position + direction * special.speed * special.activeSeconds)
        fx(enemy, "Charge", position, special.activeSeconds)
    else
        -- A leap to where the player stands, landing at the end of the active time.
        -- Lands just short of the player rather than on top of them.
        local short = math.min(flat.Magnitude, 3)
        local landing = Vector3.new(aim.X, position.Y, aim.Z) - direction * short
        local order = enemy.order
        if order ~= nil and order.landing ~= nil then
            landing = order.landing(landing)
        end
        enemy.slamAt = landing
        faceTowards(enemy, landing)
        enemy.root.Anchored = true
        local half = special.activeSeconds / 2
        local start = enemy.root.CFrame
        local peak = start:Lerp(CFrame.new(landing) * start.Rotation, 0.5) + Vector3.new(0, special.height, 0)
        local up = TweenService:Create(
            enemy.root,
            TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { CFrame = peak }
        )
        up.Completed:Connect(function()
            if enemy.root.Parent ~= nil and enemies[enemy.id] ~= nil then
                TweenService:Create(
                    enemy.root,
                    TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
                    { CFrame = CFrame.new(landing) * start.Rotation }
                ):Play()
            end
        end)
        up:Play()
        fx(
            enemy,
            "SlamLeap",
            Vector3.new(landing.X, landing.Y - enemy.humanoid.HipHeight - enemy.root.Size.Y / 2, landing.Z),
            special.activeSeconds,
            special.radius
        )
    end
end

-- During a charge: anyone it runs into is hit, once each.
local function chargeContact(enemy: Enemy, special: Enemies.Special)
    local position = enemy.root.Position
    local reach = special.radius + math.max(enemy.root.Size.X, enemy.root.Size.Z) * 0.5
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if
            root ~= nil
            and not enemy.chargeHits[player]
            and flatDistance(root.Position, position) <= reach
            and math.abs(root.Position.Y - position.Y) < 8
        then
            enemy.chargeHits[player] = true
            hitPlayer(enemy, player, special.damage)
        end
    end
end

local function endSpecial(enemy: Enemy, special: Enemies.Special)
    local order = enemy.order
    if order ~= nil and order.moved ~= nil then
        local down = Vector3.yAxis * (enemy.humanoid.HipHeight + enemy.root.Size.Y / 2)
        local to = enemy.slamAt or enemy.root.Position
        order.moved(special, enemy.movedFrom - down, to - down)
    end
    if special.kind == "Charge" then
        enemy.humanoid.WalkSpeed = enemy.definition.walkSpeed
        enemy.humanoid:MoveTo(enemy.root.Position)
        return
    end
    -- The slam lands: a shockwave that hurts everyone nearby, most at the centre.
    local landing = enemy.slamAt or enemy.root.Position
    enemy.slamAt = nil
    enemy.root.Anchored = false
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if root ~= nil and math.abs(root.Position.Y - landing.Y) < 10 then
            local damage = Enemies.slamDamage(special, flatDistance(root.Position, landing))
            if damage > 0 then
                hitPlayer(enemy, player, damage)
            end
        end
    end
    local ground = landing.Y - enemy.humanoid.HipHeight - enemy.root.Size.Y / 2
    fx(enemy, "Slam", Vector3.new(landing.X, ground, landing.Z), nil, special.radius)
end

local function update(): boolean
    local now = os.clock()
    for _, enemy in enemies do
        if enemy.order ~= nil and enemy.order.own ~= nil then
            continue
        end
        local position = enemy.root.Position
        local home = enemy.home
        local target, distance = closestPlayer(position)
        local out = EnemyBrain.step(enemy.brain, enemy.definition, {
            now = now,
            targetDistance = distance,
            homeDistance = flatDistance(position, home),
        })
        enemy.target = target

        if out.move == "Target" and target ~= nil then
            local root = rootOf(target)
            if root ~= nil then
                enemy.humanoid:MoveTo(root.Position)
            end
        elseif out.move == "Home" then
            enemy.humanoid:MoveTo(home)
        elseif out.move == "Stop" then
            enemy.humanoid:MoveTo(position)
        end
        -- "Keep" carries on with whatever stroll it is on.

        if out.event == "Wander" then
            local definition = enemy.definition
            local angle = random:NextNumber(0, math.pi * 2)
            local radius = random:NextNumber(definition.wanderRadius * 0.3, definition.wanderRadius)
            local spot = home + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
            enemy.humanoid:MoveTo(spot)
            -- Pause after arriving: the walk time plus a random rest.
            local walk = (spot - position).Magnitude / math.max(definition.walkSpeed, 1)
            enemy.brain.nextWanderAt = now
                + walk
                + random:NextNumber(definition.wanderMinPause, definition.wanderMaxPause)
        end

        local special = enemy.definition.special
        if out.event == "SpecialWindup" and special ~= nil then
            setCore(enemy, true)
            local root = if target ~= nil then rootOf(target) else nil
            if root ~= nil then
                faceTowards(enemy, root.Position)
            end
            fx(enemy, "SpecialWindup", position, special.windupSeconds)
        elseif out.event == "SpecialStart" and special ~= nil then
            startSpecial(enemy, special, target)
        elseif out.event == "SpecialEnd" and special ~= nil then
            setCore(enemy, false)
            endSpecial(enemy, special)
            changeMove(enemy)
        end
        if enemy.brain.mode == "Special" and special ~= nil and special.kind == "Charge" then
            chargeContact(enemy, special)
        end

        if out.event == "Windup" then
            setCore(enemy, true)
            -- Face the target while winding up, so the telegraph reads clearly.
            local root = if target ~= nil then rootOf(target) else nil
            if root ~= nil then
                local look = Vector3.new(root.Position.X, position.Y, root.Position.Z)
                if (look - position).Magnitude > 0.1 then
                    enemy.root.CFrame = CFrame.lookAt(position, look)
                end
            end
        elseif out.event == "Hit" or out.event == "Miss" then
            setCore(enemy, false)
            if out.event == "Hit" and target ~= nil then
                hitPlayer(enemy, target)
            end
        elseif out.event == "Home" then
            enemy.brain.nextWanderAt = now
                + random:NextNumber(enemy.definition.wanderMinPause, enemy.definition.wanderMaxPause)
            -- Back home: heal fully and forget who hit it.
            enemy.health = enemy.definition.health
            enemy.attackers = {}
            enemy.model:SetAttribute("Health", enemy.health)
        end
        enemy.model:SetAttribute("State", enemy.brain.mode)
    end
    return true
end

-- Adds a target the strike can hit besides the enemies (a boss), or takes it away.
function EnemyService.addTarget(target: Target)
    others[target.id] = target
end

function EnemyService.removeTarget(id: string)
    others[id] = nil
end

-- Everything the strike can hit: living enemies and other targets.
function EnemyService.targets(): { Target }
    local list: { Target } = {}
    for _, enemy in enemies do
        table.insert(list, {
            id = enemy.id,
            model = enemy.model,
            root = enemy.root,
            damage = function(player: Player, amount: number)
                EnemyService.damage(enemy, player, amount)
            end,
        })
    end
    for _, target in others do
        table.insert(list, target)
    end
    return list
end

-- Living enemies, for the strike to choose from.
function EnemyService.list(): { Enemy }
    local list: { Enemy } = {}
    for _, enemy in enemies do
        table.insert(list, enemy)
    end
    return list
end

function EnemyService.get(id: string): Enemy?
    return enemies[id]
end

-- Deals damage from a player. The caller has already checked range and cooldown.
function EnemyService.damage(enemy: Enemy, player: Player, amount: number)
    if enemies[enemy.id] == nil then
        return
    end
    enemy.attackers[player] = true
    local order = enemy.order
    local left = if order ~= nil and order.takes ~= nil then order.takes(amount, player) else amount
    local health, defeated = Strike.applyDamage(enemy.health, left)
    enemy.health = health
    enemy.model:SetAttribute("Health", health)
    -- Being hit always starts a chase, even from outside detect range.
    if enemy.brain.mode == "Idle" then
        enemy.brain.mode = "Chase"
        enemy.brain.modeSince = os.clock()
    end
    if defeated then
        defeat(enemy, player)
    end
end

-- A charged blow of this player's has landed on it (its damage is dealt already).
function EnemyService.struckHard(id: string, player: Player)
    local enemy: Enemy? = enemies[id]
    local order = if enemy ~= nil then enemy.order else nil
    if order ~= nil and order.struckHard ~= nil then
        order.struckHard(player)
    end
end

-- Gives it health back.
function EnemyService.mend(enemy: Enemy, amount: number)
    if enemies[enemy.id] ~= nil then
        enemy.health = math.min(enemy.definition.health, enemy.health + amount)
        enemy.model:SetAttribute("Health", enemy.health)
    end
end

function EnemyService.start()
    local created = Instance.new("Folder")
    created.Name = "Enemies"
    created.Parent = workspace
    folder = created

    local function onSpawnPoint(instance: Instance)
        if instance:IsA("BasePart") then
            spawnEnemy(instance)
        end
    end
    for _, instance in CollectionService:GetTagged(SPAWN_TAG) do
        onSpawnPoint(instance)
    end
    CollectionService:GetInstanceAddedSignal(SPAWN_TAG):Connect(onSpawnPoint)

    Players.PlayerRemoving:Connect(function(player: Player)
        for _, enemy in enemies do
            enemy.attackers[player] = nil
        end
    end)

    task.spawn(function()
        while true do
            local ok, err = pcall(update)
            if not ok then
                warn(`[EnemyService] {err}`)
            end
            task.wait(TICK_SECONDS)
        end
    end)
end

return EnemyService
