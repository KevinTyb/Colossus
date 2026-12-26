--!strict

--[[
    The Warden's fight (M4, docs 16-Warden-Fight.md): his mind, his body on the field and
    his health. His numbers and attacks are in Config/WardenFight and their shapes in
    Config/WardenMoves; which attack comes next is Combat/BossBrain. WardenService brings
    players here and runs the storm over them.

    - He waits, unseen by the game's combat, until the first player's intro is over
      (Remotes.WardenReady). Whoever comes in later joins the fight, and he is tougher
      for each of them.
    - The door out is shut while he fights. Falling means waking at the Camp; when
      nobody is left he is whole again.
    - On the server he is only an unseen block that glides over the floor. Every screen
      draws him from the model's attributes: State, Phase, Health, Move, MoveStep,
      MoveStage, MoveAt, MoveSeconds and Gone, and Path* while he flies along one.

    When his first bar runs out the phase change plays (Config/WardenScenes.change; each
    screen draws it from PhaseAt), and everyone in the fight is put in their places for
    it. It ends early once all of them have skipped it.

    Phase 2 has its own mind and numbers (Config/WardenStorm): Boss/WardenStormFight says
    where he goes and Boss/WardenStormBlows lands his hits. When that bar is empty too he
    is beaten: everyone in the fight gets the WardenDefeated flag, and he doesn't come
    back for them. His end plays like the phase change (Config/WardenScenes.fall, from
    PhaseAt), and then their XP comes and the door opens. The field stays quiet unless
    somebody who hasn't beaten him walks in; then whoever is there is in that fight too.

    Studio aids (Workspace attributes):
    - TestWardenProgress (WardenService) sets his health too: 0.25 is half of phase 1,
      0.5 the end of it (the phase change), 0.75 half of phase 2 and 1 the end of him.
    - WardenFullHealth: his real health; without it he has 15% in Studio.
    - ReplayWardenIntro: he fights you again even if you have beaten him.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local BossBrain = require(Shared.Combat.BossBrain)
local Bosses = require(Shared.Config.Bosses)
local PlayerFlags = require(Shared.Config.PlayerFlags)
local Remotes = require(Shared.Net.Remotes)
local WardenArena = require(Shared.World.WardenArena)
local WardenFight = require(Shared.Config.WardenFight)
local WardenMoves = require(Shared.Config.WardenMoves)
local WardenScenes = require(Shared.Config.WardenScenes)
local WardenStorm = require(Shared.Config.WardenStorm)

local BossArena = require(script.Parent.Parent.Boss.BossArena)
local BossGlide = require(script.Parent.Parent.Boss.BossGlide)
local WardenStormBlows = require(script.Parent.Parent.Boss.WardenStormBlows)
local WardenStormFight = require(script.Parent.Parent.Boss.WardenStormFight)
local EnemyService = require(script.Parent.EnemyService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlayerHealth = require(script.Parent.PlayerHealth)
local WardenService = require(script.Parent.WardenService)
local XpOrbService = require(script.Parent.XpOrbService)

local change, ending = WardenScenes.change, WardenScenes.fall
local MET_FLAG: PlayerFlags.FlagId = "WardenMet"
local BEATEN_FLAG: PlayerFlags.FlagId = "WardenDefeated"
-- This high over the field they can only be on the stairs of light.
local STAIRS_CLEAR = 8

-- The block that stands for him: a player's reach is measured to it.
local ROOT_SIZE = Vector3.new(5, 14, 5)
local ROOT_HEIGHT = 8
-- He keeps this far from the field's walls.
local WALL_INSET = 24
local TEST_HEALTH_SHARE = 0.15
local FIGHTERS_SECONDS = 0.2
-- Somebody whose intro never says it is over joins after this long on the field.
local READY_SECONDS = 50
-- Hits are measured to the player's middle; this is their own size.
local PLAYER_RADIUS = 1.5
-- A blow misses whoever is this far above the ground.
local HIT_HEIGHT = 15
local STOP_ACCEL = 60

local WardenFightService = {}

type Sweep = { step: number, damage: number, reach: number, width: number, from: number, hit: { [Player]: boolean } }
type Blow = { kind: WardenFight.Kind, landed: boolean }
type ChainLine = { from: Vector3, ways: { Vector3 }, length: number, width: number, damage: number, at: number }
type Gait = "Circle" | "Near" | "Still"

local model: Model? = nil
local glide: BossGlide.Glide? = nil
local arena: BossArena.Arena? = nil
local spot = CFrame.identity
local brain = BossBrain.new(os.clock())
local phase = 1
-- What he is in phase 2.
local storm: WardenStormFight.Fight? = nil
local health = WardenFight.Health
local maxHealth = WardenFight.Health
local fighters: { [Player]: boolean } = {}
-- Everyone who has been in this fight, so coming back doesn't make him tougher again.
local counted: { [number]: boolean } = {}
-- Everyone who has hurt him in it: they have a share in his end, even if they fall first.
local helped: { [Player]: boolean } = {}
local onFieldSince: { [Player]: number } = {}
local ready: { [Player]: boolean } = {}
-- Who has just seen him end: he doesn't get up again for them until they have left the field.
local doneWithHim: { [Player]: boolean } = {}
local focus: Player? = nil
local sweep: Sweep? = nil
local blow: Blow? = nil
local chains: { ChainLine } = {}
local gone = false
local gait: Gait = "Still"
local gaitUntil = 0
local side = 1
local fightersCheckAt = 0
-- Which moments of the scene he is in (his phase change, or his end) have come, and who has
-- skipped it.
local sceneDone: { [string]: boolean } = {}
local skipped: { [Player]: boolean } = {}
local random = Random.new()

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player: Player): BasePart?
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil
    end
    return root
end

local function onField(root: BasePart): boolean
    local at = root.Position
    return WardenArena.contains(at.X, at.Y, at.Z)
end

local function set(values: { [string]: any })
    local m = model
    if m ~= nil then
        for key, value in values do
            m:SetAttribute(key, value)
        end
    end
end

local function serverNow(): number
    return workspace:GetServerTimeNow()
end

local function tell(player: Player, kind: string, ...: any)
    if player.Parent ~= nil then
        Net.event(Remotes.BossEvent):FireClient(player, kind, ...)
    end
end

-- What everyone on the field sees and hears of him.
local function fx(kind: string, position: Vector3?, seconds: number?, extra: any)
    local m = model
    if m == nil then
        return
    end
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if root ~= nil and onField(root) then
            Net.event(Remotes.BossFx):FireClient(player, m, kind, position, seconds, extra)
        end
    end
end

local function mind(): Bosses.BrainDefinition
    return if phase == 2 then WardenStorm.brain else WardenFight.brain
end

local function fullHealth(players: number): number
    local full = if phase == 2
        then WardenStorm.healthFor(players, WardenFight.HealthPerExtraPlayer)
        else WardenFight.healthFor(players)
    if RunService:IsStudio() and workspace:GetAttribute("WardenFullHealth") ~= true then
        return math.round(full * TEST_HEALTH_SHARE)
    end
    return full
end

local function countedPlayers(): number
    local count = 0
    for _ in counted do
        count += 1
    end
    return count
end

local function syncHealth()
    set({ Health = health, MaxHealth = maxHealth })
    -- (The scene shows the storm itself, when it is time.)
    if brain.mode ~= "PhaseChange" then
        WardenService.setFight(phase, health / math.max(maxHealth, 1))
    end
end

local function clearMoves()
    sweep, blow = nil, nil
    table.clear(chains)
    if storm ~= nil then
        WardenStormFight.clear(storm)
    end
    set({ Move = "", MoveStep = 0, MoveStage = "", MoveAt = 0, MoveSeconds = 0 })
end

local function nearestFighter(from: Vector3): Player?
    local best: Player? = nil
    local bestDistance = math.huge
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil then
            local distance = flat(root.Position - from).Magnitude
            if distance < bestDistance then
                best, bestDistance = player, distance
            end
        end
    end
    return best
end

-- Hurting players ------------------------------------------------------------------

-- In the middle of a dash.
local function isGuarded(character: Model): boolean
    local guard = character:GetAttribute("GuardUntil")
    return type(guard) == "number" and os.clock() < guard
end

local function hitPlayer(player: Player, damage: number, push: Vector3?)
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if character == nil or humanoid == nil or humanoid.Health <= 0 then
        return
    end
    -- A dash at the right moment slips the hit.
    if isGuarded(character) then
        return
    end
    if damage > 0 then
        PlayerHealth.hurt(humanoid, damage)
        character:SetAttribute("LastHitAt", os.clock())
    end
    if push ~= nil then
        tell(player, "Knock", push)
    end
end

type Near = WardenStormBlows.Near

-- Every fighter near the ground, with how far they are and which way from his front
-- (degrees, right positive).
local function around(g: BossGlide.Glide): { Near }
    local found: { Near } = {}
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and root.Position.Y - g.ground < HIT_HEIGHT then
            local offset = flat(root.Position - g.root.Position)
            local local_ = g.root.CFrame:VectorToObjectSpace(offset)
            table.insert(found, {
                player = player,
                root = root,
                distance = offset.Magnitude,
                angle = math.deg(math.atan2(local_.X, -local_.Z)),
                offset = offset,
            })
        end
    end
    return found
end

local function away(near: Near, g: BossGlide.Glide): Vector3
    return if near.distance > 0.1 then near.offset.Unit else g.look
end

-- The sweeping blade: whoever it has passed over since the last look, up to `k` (0 to 1)
-- through the swing.
local function updateSweep(g: BossGlide.Glide, attack: Bosses.Attack, k: number)
    local s = sweep
    if s == nil then
        return
    end
    local to = WardenMoves.blade(WardenMoves.at(attack.id, s.step, "Strike", k))
    local rightwards = to > s.from
    for _, near in around(g) do
        if
            not s.hit[near.player]
            and near.distance <= s.reach + PLAYER_RADIUS
            and math.abs(near.angle) <= s.width / 2
            and WardenFight.passes(s.from, to, near.angle)
        then
            s.hit[near.player] = true
            -- Thrown out, and along with the blade.
            local out = away(near, g)
            local along = Vector3.new(-out.Z, 0, out.X) * (if rightwards then 1 else -1)
            local push = (out + along * 0.7).Unit * attack.knockback + Vector3.new(0, 26, 0)
            hitPlayer(near.player, s.damage, push)
        end
    end
    s.from = to
end

-- The blows that land all at once.
local function land(g: BossGlide.Glide, attack: Bosses.Attack, step: Bosses.AttackStep, kind: WardenFight.Kind)
    for _, near in around(g) do
        local inCone = near.distance <= step.reach + PLAYER_RADIUS and math.abs(near.angle) <= step.width / 2
        if kind == "Rise" and inCone then
            hitPlayer(near.player, step.damage, away(near, g) * attack.knockback * 0.5 + Vector3.new(0, 62, 0))
        elseif kind == "Butt" and inCone then
            hitPlayer(near.player, step.damage, away(near, g) * attack.knockback + Vector3.new(0, 22, 0))
        elseif kind == "Hook" and inCone and near.distance >= WardenFight.HookInside then
            -- Up and in, to just in front of him.
            local pull = g.root.Position + g.look * WardenFight.HookTo - near.root.Position
            hitPlayer(near.player, step.damage, flat(pull) / 0.42 + Vector3.new(0, 40, 0))
        elseif kind == "Cleave" then
            local spread = math.abs(math.sin(math.rad(near.angle)) * near.distance)
            local ahead = math.cos(math.rad(near.angle)) * near.distance
            if ahead > 0 and ahead <= step.reach + PLAYER_RADIUS and spread <= step.width + PLAYER_RADIUS then
                hitPlayer(near.player, step.damage, away(near, g) * attack.knockback + Vector3.new(0, 30, 0))
            end
        end
    end
    if kind == "Cleave" then
        fx("Cleave", Vector3.new(g.root.Position.X, g.ground, g.root.Position.Z) + g.look * step.reach * 0.8, nil, nil)
    end
end

local function startChains(g: BossGlide.Glide, attack: Bosses.Attack, step: Bosses.AttackStep)
    local delay = attack.delay or 1
    local count = attack.count or 5
    local from = Vector3.new(g.root.Position.X, g.ground, g.root.Position.Z)
    local ways: { Vector3 } = {}
    for i = 1, count do
        local turn = math.rad((i - (count + 1) / 2) * WardenFight.ChainSpread)
        table.insert(ways, CFrame.Angles(0, turn, 0):VectorToWorldSpace(g.look))
    end
    table.insert(chains, {
        from = from,
        ways = ways,
        length = step.reach,
        width = step.width,
        damage = step.damage,
        at = os.clock() + delay,
    })
    fx("Chains", from, delay, { ways = ways, length = step.reach, width = step.width * 2 })
end

local function updateChains(g: BossGlide.Glide, now: number)
    for index = #chains, 1, -1 do
        local line = chains[index]
        if now < line.at then
            continue
        end
        table.remove(chains, index)
        for _, near in around(g) do
            local p = near.root.Position - line.from
            -- They come up knee high: a jump clears them.
            if near.root.Position.Y - g.ground > 7 then
                continue
            end
            for _, way in line.ways do
                if WardenFight.fromLine(p.X, p.Z, way.X, way.Z, line.length) <= line.width then
                    hitPlayer(near.player, line.damage, Vector3.new(0, 48, 0))
                    break
                end
            end
        end
    end
end

-- Joining and leaving --------------------------------------------------------------

local function returnToSpot()
    local g = glide
    if g ~= nil then
        BossGlide.snap(g, spot.Position, spot.LookVector)
    end
end

-- What everyone who had a part in beating him is given.
local function reward()
    for player in helped do
        if player.Parent == nil or PlayerDataService.getData(player) == nil then
            continue
        end
        local root = rootOf(player)
        if fighters[player] then
            -- Out of what is left of him.
            XpOrbService.drop(player, spot * Vector3.new(0, 3, -5), WardenFight.Xp)
        elseif root ~= nil then
            XpOrbService.drop(player, root.Position, WardenFight.Xp)
        else
            -- They fell just before the end: it waits for them where they wake.
            player.CharacterAdded:Once(function(character: Model)
                local woken = character:WaitForChild("HumanoidRootPart", 10)
                task.wait(1)
                if woken ~= nil and woken:IsA("BasePart") then
                    XpOrbService.drop(player, woken.Position, WardenFight.Xp)
                end
            end)
        end
        if not fighters[player] then
            PlayerDataService.notify(player, `{WardenFight.DisplayName} is no more.`, "Success")
        end
    end
end

-- Nobody is fighting any more: he is as he was (or he is beaten, and it is over).
local function reset()
    local beaten = brain.mode == "Defeated"
    if beaten then
        reward()
        for player in fighters do
            doneWithHim[player] = true
        end
    end
    for player in fighters do
        tell(player, "End", model, beaten)
    end
    table.clear(fighters)
    table.clear(counted)
    table.clear(helped)
    phase = 1
    focus, gone = nil, false
    BossBrain.reset(brain, os.clock())
    clearMoves()
    WardenService.setStill(false)
    maxHealth = fullHealth(1)
    health = maxHealth
    set({ State = brain.mode, Phase = 1, Gone = false })
    syncHealth()
    returnToSpot()
    WardenService.setExitOpen(true)
end

local function begin()
    phase = 1
    BossBrain.reset(brain, os.clock())
    BossBrain.awaken(brain, os.clock())
    clearMoves()
    WardenService.setStill(false)
    maxHealth = fullHealth(countedPlayers())
    health = maxHealth
    gone = false
    set({ State = brain.mode, Phase = 1, Gone = false })
    syncHealth()
    WardenService.setExitOpen(false)
end

local function join(player: Player)
    if fighters[player] then
        return
    end
    fighters[player] = true
    ready[player] = nil
    local before = fullHealth(math.max(countedPlayers(), 1))
    local newcomer = not counted[player.UserId]
    counted[player.UserId] = true
    if brain.mode == "Dormant" then
        begin()
    elseif newcomer then
        -- As tough as if they'd been here from the start.
        local extra = fullHealth(countedPlayers()) - before
        maxHealth += extra
        if brain.mode ~= "PhaseChange" then
            health += extra
        end
        syncHealth()
    end
    local data = PlayerDataService.getData(player)
    if data ~= nil and data.Flags[MET_FLAG] ~= true then
        data.Flags[MET_FLAG] = true
        PlayerDataService.replicate(player)
    end
    tell(player, "Start", model)
end

local function leave(player: Player)
    if fighters[player] then
        fighters[player] = nil
        tell(player, "End", model, false)
    end
end

local function hasBeaten(player: Player): boolean
    local data = PlayerDataService.getData(player)
    return data ~= nil and data.Flags[BEATEN_FLAG] == true
end

-- Whether they are on the stairs of light, above the field: whoever wakes him, it is nothing
-- to do with them.
local function onStairs(player: Player, root: BasePart): boolean
    return root.Position.Y - spot.Position.Y > STAIRS_CLEAR and not fighters[player] and hasBeaten(player)
end

-- He is only there for somebody who hasn't beaten him.
local function needsHim(player: Player): boolean
    if doneWithHim[player] then
        return false
    end
    if RunService:IsStudio() and workspace:GetAttribute("ReplayWardenIntro") == true then
        return true
    end
    return PlayerDataService.getData(player) ~= nil and not hasBeaten(player)
end

local function updateFighters(now: number)
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if root == nil or not onField(root) then
            onFieldSince[player] = nil
            ready[player] = nil
            doneWithHim[player] = nil
            leave(player)
            continue
        end
        local since = onFieldSince[player] or now
        onFieldSince[player] = since
        local here = ready[player] or now - since > READY_SECONDS
        -- (Nobody joins him once he is down.)
        local wanted = brain.mode ~= "Defeated" and (brain.mode ~= "Dormant" or needsHim(player))
        if here and wanted and not fighters[player] and not onStairs(player, root) then
            join(player)
        end
    end
    if next(fighters) == nil and brain.mode ~= "Dormant" then
        reset()
    end
end

-- Being hurt -----------------------------------------------------------------------

-- One of his scenes begins: he stops where he is.
local function beginScene()
    clearMoves()
    table.clear(sceneDone)
    table.clear(skipped)
    gone = false
    local g = glide
    if g ~= nil then
        g.rush = nil
        BossGlide.stop(g, STOP_ACCEL)
    end
    set({ State = brain.mode, Phase = 2, Gone = false, PhaseAt = serverNow() })
end

-- His second bar has run out: he is beaten, and stays so for everyone who had a part in
-- it, whatever happens to them before his end has played.
local function fall()
    BossBrain.defeat(brain, os.clock())
    beginScene()
    fx("Beaten", nil, nil, nil)
    for player in fighters do
        helped[player] = true
    end
    for player in helped do
        local data = if player.Parent ~= nil then PlayerDataService.getData(player) else nil
        if data ~= nil then
            data.Flags[BEATEN_FLAG] = true
            PlayerDataService.replicate(player)
        end
    end
    WardenService.setStill(true, true)
end

-- His bar has run out, and he is anything but beaten: the phase change begins.
local function openUp()
    BossBrain.changePhase(brain, os.clock())
    beginScene()
    WardenService.setStill(true)
end

local function emptied()
    if phase == 2 then
        fall()
    else
        openUp()
    end
end

-- Him where he first stood, and everyone in the fight side by side in front of him. Their
-- screens are black.
local function takePlaces()
    returnToSpot()
    local count = 0
    for _ in fighters do
        count += 1
    end
    local places = WardenScenes.places
    local index = 0
    for player in fighters do
        index += 1
        local character, root = player.Character, rootOf(player)
        if character ~= nil and root ~= nil then
            local across = (index - (count + 1) / 2) * places.apart
            root.AssemblyLinearVelocity = Vector3.zero
            character:PivotTo(spot * CFrame.new(across, 3, -places.back) * CFrame.Angles(0, math.pi, 0))
        end
    end
end

-- Does something the first time the scene he is in gets that far (seconds).
local function once(name: string, at: number, fn: () -> ())
    if os.clock() - brain.modeSince >= at and not sceneDone[name] then
        sceneDone[name] = true
        fn()
    end
end

-- The moments of his end that are the server's.
local function updateFall()
    once("set", ending.marks.set, takePlaces)
    once("still", ending.marks.still, function()
        WardenService.setStill(true)
    end)
    once("over", ending.seconds, reset)
end

-- The moments of the phase change that are the server's.
local function updateChange()
    once("set", change.marks.set, takePlaces)
    once("reveal", change.marks.reveal, function()
        -- A second full bar, and the storm with it.
        phase = 2
        maxHealth = fullHealth(countedPlayers())
        health = maxHealth
        set({ Health = health, MaxHealth = maxHealth })
        WardenService.setFight(2, 1, true)
    end)
    once("over", change.seconds, function()
        WardenService.setStill(false)
        local g, f = glide, storm
        if g == nil or f == nil then
            return
        end
        -- The scene leaves him hanging in the air; from there he goes up into the clouds.
        local aloft = WardenScenes.places.aloft
        BossGlide.snap(g, (spot * CFrame.new(0, 0, aloft.back)).Position, spot.LookVector, aloft.up)
        BossBrain.begin(brain, WardenStorm.Opening, os.clock())
        WardenStormFight.onEvent(f, { event = "Tell", attack = WardenStorm.Opening, stepIndex = 1 }, nil, os.clock())
    end)
end

-- Once everybody has skipped the scene he is in, every screen goes to its end.
local function onSkip(player: Player)
    local scene = if brain.mode == "PhaseChange" then change elseif brain.mode == "Defeated" then ending else nil
    if scene == nil or not fighters[player] or sceneDone.over then
        return
    end
    skipped[player] = true
    for fighter in fighters do
        if not skipped[fighter] then
            return
        end
    end
    brain.modeSince = math.min(brain.modeSince, os.clock() - scene.seconds)
    set({ PhaseAt = serverNow() - scene.seconds })
end

local function onDamaged(player: Player, amount: number)
    local f = storm
    if not fighters[player] or gone or (f ~= nil and f.gone) or not BossBrain.canBeHurt(brain) then
        return
    end
    helped[player] = true
    health = math.max(0, health - amount)
    local before = model ~= nil and model:GetAttribute("Health")
    syncHealth()
    if phase == 1 and type(before) == "number" and model ~= nil then
        local was = WardenFight.fingersOpen(before / math.max(maxHealth, 1))
        if WardenFight.fingersOpen(health / math.max(maxHealth, 1)) > was then
            fx("Finger", nil, nil, nil)
        end
    end
    if health <= 0 then
        emptied()
    end
end

-- Moving ---------------------------------------------------------------------------

-- Between attacks he drifts round you, comes nearer, or simply waits.
local function drift(g: BossGlide.Glide, target: BasePart, now: number)
    local prowl = mind().phases[1]
    local offset = flat(target.Position - g.root.Position)
    local distance = offset.Magnitude
    local toward = if distance > 0.1 then offset.Unit else g.look
    if now >= gaitUntil then
        local roll = random:NextNumber()
        gait = if roll < 0.55 then "Circle" elseif roll < 0.8 then "Near" else "Still"
        gaitUntil = now + (if gait == "Still" then random:NextNumber(0.6, 1.2) else random:NextNumber(1.4, 2.8))
        if random:NextNumber() < 0.35 then
            side = -side
        end
    end
    local want = if gait == "Near" then prowl.orbit * 0.65 else prowl.orbit
    local velocity: Vector3
    if distance > prowl.orbit + 14 then
        velocity = toward * prowl.burstSpeed
    else
        local radial = math.clamp((distance - want) * 1.4, -prowl.walkSpeed, prowl.walkSpeed)
        local tangent = Vector3.new(-toward.Z, 0, toward.X) * side
        local round = if gait == "Still" then 0 elseif gait == "Near" then 0.35 else 0.85
        velocity = tangent * prowl.walkSpeed * round + toward * radial
    end
    BossGlide.want(g, velocity, prowl.accel)
    BossGlide.face(g, target.Position, 3.2)
end

-- Where he comes back after the dark: behind them.
local function comeBack(g: BossGlide.Glide, target: BasePart?)
    gone = false
    if target ~= nil then
        local look = flat(target.CFrame.LookVector)
        look = if look.Magnitude > 0.05 then look.Unit else g.look
        local a = arena
        local at = target.Position - look * WardenFight.VanishBehind
        if a ~= nil then
            at = BossArena.clamp(a, at, at.Y)
        end
        BossGlide.snap(g, at, target.Position - at)
    end
    set({ Gone = false })
    fx("Return", Vector3.new(g.root.Position.X, g.ground, g.root.Position.Z), nil, nil)
end

-- The turning points of an attack ---------------------------------------------------

local function finishStep(g: BossGlide.Glide, attack: Bosses.Attack)
    if sweep ~= nil then
        updateSweep(g, attack, 1)
        sweep = nil
    end
    blow = nil
end

local function onEvent(g: BossGlide.Glide, out: BossBrain.Output, target: BasePart?)
    local attack = out.attack
    if out.event == "Ready" then
        clearMoves()
        return
    elseif attack == nil then
        return
    end
    if out.event == "AttackEnd" then
        finishStep(g, attack)
        BossGlide.stop(g, STOP_ACCEL)
        set({ MoveStage = "Recover", MoveAt = serverNow(), MoveSeconds = attack.recover })
        return
    end
    local step = attack.steps[out.stepIndex]
    local kinds = WardenFight.kinds[attack.id]
    local kind: WardenFight.Kind = kinds[out.stepIndex]
    if out.event == "Tell" then
        finishStep(g, attack)
        BossGlide.stop(g, STOP_ACCEL)
        if gone then
            comeBack(g, target)
        end
        set({
            Move = attack.id,
            MoveStep = out.stepIndex,
            MoveStage = "Tell",
            MoveAt = serverNow(),
            MoveSeconds = step.tell,
        })
        fx("Tell", nil, step.tell, nil)
        return
    elseif out.event ~= "Strike" then
        return
    end
    set({ MoveStage = "Strike", MoveAt = serverNow(), MoveSeconds = step.active })
    local distance = if target ~= nil then flat(target.Position - g.root.Position).Magnitude else 0
    if kind == "Reap" then
        -- He leans into it, over the ground he needs.
        BossGlide.rush(g, g.look, math.clamp(distance - 15, 0, 9), step.active + 0.12)
        sweep = {
            step = out.stepIndex,
            damage = step.damage,
            reach = step.reach,
            width = step.width,
            from = (WardenMoves.blade(WardenMoves.at(attack.id, out.stepIndex, "Strike", 0))),
            hit = {},
        }
    elseif kind == "Glide" then
        local way = if target ~= nil then target.Position - g.root.Position else g.look
        BossGlide.rush(g, way, math.clamp(distance - WardenFight.GlideStop, 6, step.reach), step.active)
    elseif kind == "Chains" then
        startChains(g, attack, step)
    elseif kind == "Vanish" then
        gone = true
        set({ Gone = true })
    else
        if kind == "Butt" then
            BossGlide.rush(g, g.look, math.clamp(distance - 10, 0, 4), step.active)
        end
        blow = { kind = kind, landed = false }
    end
    fx("Strike", nil, step.active, kind)
end

-- Every frame ----------------------------------------------------------------------

local function update(dt: number)
    local g, a = glide, arena
    if g == nil or a == nil then
        return
    end
    local now = os.clock()
    if now >= fightersCheckAt then
        fightersCheckAt = now + FIGHTERS_SECONDS
        updateFighters(now)
    end
    if brain.mode == "Dormant" then
        return
    end
    if brain.mode == "Defeated" then
        updateFall()
        BossGlide.update(g, dt, a)
        return
    end
    if brain.mode == "PhaseChange" then
        updateChange()
        BossGlide.update(g, dt, a)
        return
    end

    -- Whoever he picked when the attack began, for as long as they last.
    local chosen = focus
    if brain.attack == nil or chosen == nil or not fighters[chosen] or rootOf(chosen) == nil then
        chosen = nearestFighter(g.root.Position)
        focus = chosen
    end
    local target = if chosen ~= nil then rootOf(chosen) else nil
    local f = storm
    local fighting = if phase == 2 then f else nil
    local out = BossBrain.step(brain, mind(), {
        now = now,
        targetDistance = if target ~= nil then flat(target.Position - g.root.Position).Magnitude else nil,
        healthFraction = health / math.max(maxHealth, 1),
        roll = function()
            return random:NextNumber()
        end,
    })
    if out.event ~= "None" then
        if fighting ~= nil and out.event ~= "Ready" then
            WardenStormFight.onEvent(fighting, out, target, now)
        else
            onEvent(g, out, target)
        end
    end

    local attack = brain.attack
    local step = if attack ~= nil and brain.stepIndex > 0 then attack.steps[brain.stepIndex] else nil
    local since = now - brain.modeSince
    if brain.mode == "Awaken" then
        BossGlide.stop(g, STOP_ACCEL)
    elseif brain.mode == "Stalk" and target ~= nil then
        drift(g, target, now)
    elseif fighting ~= nil then
        WardenStormFight.update(fighting, brain, target, now)
    elseif brain.mode == "Tell" and step ~= nil and target ~= nil then
        -- He turns with you while he draws back, then commits.
        BossGlide.face(g, target.Position, if since < step.tell * 0.7 then 4.5 else 0.5)
    elseif brain.mode == "Active" and attack ~= nil and step ~= nil then
        BossGlide.hold(g)
        updateSweep(g, attack, math.clamp(since / step.active, 0, 1))
        local b = blow
        if b ~= nil and not b.landed and since >= step.active * (WardenFight.lands[b.kind] or 0) then
            b.landed = true
            land(g, attack, step, b.kind)
        end
    elseif brain.mode == "Recover" and target ~= nil then
        BossGlide.face(g, target.Position, 0.9)
    end
    if fighting == nil then
        updateChains(g, now)
    elseif brain.mode == "Stalk" then
        -- What his last attack left running still counts.
        WardenStormBlows.update(fighting.blows, now)
    end
    BossGlide.update(g, dt, a)
    set({ State = brain.mode })
end

-- Setting up -----------------------------------------------------------------------

local function build(): Model
    local made = Instance.new("Model")
    made.Name = "Warden"
    -- One unseen block, there for every screen from the start.
    made.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
    local root = Instance.new("Part")
    root.Name = "HumanoidRootPart"
    root.Size = ROOT_SIZE
    root.Transparency = 1
    root.Anchored = true
    root.CanCollide = false
    root.CanQuery = false
    root.CanTouch = false
    root.CastShadow = false
    root.CFrame = spot * CFrame.new(0, ROOT_HEIGHT, 0)
    root.Parent = made
    made.PrimaryPart = root
    for key, value in
        {
            EnemyId = WardenFight.Id,
            EnemyType = WardenFight.Id,
            Boss = true,
            BossId = WardenFight.Id,
            DisplayName = WardenFight.DisplayName,
            Title = WardenFight.Title,
            Level = WardenFight.Level,
            Health = health,
            MaxHealth = maxHealth,
            State = "Dormant",
            Phase = 1,
            Move = "",
            MoveStep = 0,
            MoveStage = "",
            MoveAt = 0,
            MoveSeconds = 0,
            Gone = false,
            PathSeconds = 0,
            RootHeight = ROOT_HEIGHT,
        } :: { [string]: any }
    do
        made:SetAttribute(key, value)
    end
    CollectionService:AddTag(made, "Enemy")
    CollectionService:AddTag(made, "Boss")
    made.Parent = workspace
    return made
end

local function taggedPart(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    if workspace:GetAttribute("WardenFullHealth") == nil then
        workspace:SetAttribute("WardenFullHealth", false)
    end
    -- His health follows the storm's test dial.
    workspace:GetAttributeChangedSignal("TestWardenProgress"):Connect(function()
        local value = workspace:GetAttribute("TestWardenProgress")
        if type(value) ~= "number" or not BossBrain.canBeHurt(brain) then
            return
        end
        local left = if phase == 2 then 2 - value * 2 else 1 - value * 2
        health = math.round(maxHealth * math.clamp(left, 0, 1))
        syncHealth()
        if health <= 0 then
            emptied()
        end
    end)
end

-- His weight on someone: they can't move, and the server lets them slip no hit meanwhile.
local function press(player: Player, seconds: number)
    local character = player.Character
    if character ~= nil then
        character:SetAttribute("PressedUntil", os.clock() + seconds)
        tell(player, "Press", seconds)
    end
end

local function prepareStorm(g: BossGlide.Glide, a: BossArena.Arena)
    local blows = WardenStormBlows.new({
        around = function(): { Near }
            return around(g)
        end,
        hurt = hitPlayer,
        fx = fx,
        press = press,
    })
    storm = WardenStormFight.new(g, a, blows, {
        set = set,
        fx = fx,
        serverNow = serverNow,
        targets = function(): { BasePart }
            local found: { BasePart } = {}
            for player in fighters do
                local root = rootOf(player)
                if root ~= nil then
                    table.insert(found, root)
                end
            end
            return found
        end,
        isGuarded = function(player: Player): boolean
            local character = player.Character
            return character ~= nil and isGuarded(character)
        end,
        say = function(text: string, seconds: number)
            for player in fighters do
                tell(player, "Voice", text, "Warden", seconds)
            end
        end,
    })
end

function WardenFightService.start()
    local spotPart, box = taggedPart("WardenSpot"), taggedPart("WardenArena")
    if spotPart == nil or box == nil then
        return
    end
    spot = spotPart.CFrame
    local field = BossArena.new(box, {}, nil, WALL_INSET)
    arena = field
    maxHealth = fullHealth(1)
    health = maxHealth
    local made = build()
    local root = made.PrimaryPart :: BasePart
    model = made
    local body = BossGlide.new(root, ROOT_HEIGHT, spot.Position.Y)
    glide = body
    prepareStorm(body, field)
    EnemyService.addTarget({ id = WardenFight.Id, model = made, root = root, damage = onDamaged })

    Net.event(Remotes.WardenReady).OnServerEvent:Connect(function(player: Player)
        local at = rootOf(player)
        if at ~= nil and onField(at) then
            ready[player] = true
        end
    end)
    Net.event(Remotes.SkipBossScene).OnServerEvent:Connect(onSkip)
    Players.PlayerRemoving:Connect(function(player: Player)
        fighters[player] = nil
        helped[player] = nil
        skipped[player] = nil
        ready[player] = nil
        onFieldSince[player] = nil
        doneWithHim[player] = nil
        if focus == player then
            focus = nil
        end
    end)
    watchStudioAids()
    RunService.Heartbeat:Connect(function(dt: number)
        local ok, err = pcall(function(): any
            update(dt)
            return nil
        end)
        if not ok then
            warn(`[WardenFightService] {err}`)
        end
    end)
end

return WardenFightService
