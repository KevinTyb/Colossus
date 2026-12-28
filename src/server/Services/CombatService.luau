--!strict

--[[
    Player health and the gauntlet strike.

    Health: 100, shown in the HUD. Roblox's default regen script is removed and
    replaced with ours, which waits until the player has been out of combat for a
    few seconds. A defeated player respawns at the Camp and keeps everything.

    Strike: the client only says "I struck". The server picks the closest enemy in
    range and in front of the character, checks the cooldown and that nothing solid
    is in the way, and deals the weapon tier's damage. With the sword the server counts
    the combo itself (the overhead finisher hits harder), and times a charged strike
    from when the player said they began charging: a charged strike hits every enemy
    in front within a longer reach.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.CombatConfig)
local Dash = require(Shared.Movement.Dash)
local MovementConfig = require(Shared.Config.MovementConfig)
local Progression = require(Shared.Progression.Progression)
local Dungeon = require(Shared.Dungeon.Dungeon)
local Health = require(Shared.Combat.Health)
local Remotes = require(Shared.Net.Remotes)
local Strike = require(Shared.Combat.Strike)

local Downed = require(script.Parent.Downed)
local DungeonPowers = require(script.Parent.DungeonPowers)
local EnemyService = require(script.Parent.EnemyService)
local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlayerHealth = require(script.Parent.PlayerHealth)
local ArchiveService = require(script.Parent.ArchiveService)
local ShaftService = require(script.Parent.ShaftService)

local REGEN_TICK = 0.25

local CombatService = {}

local lastStrike: { [Player]: number } = {}
local comboStep: { [Player]: number } = {}
local chargeStart: { [Player]: number } = {}
-- Where each player's awakened-blade dive set off from.
local leapFrom: { [Player]: Vector3 } = {}
-- The combo window, stretched for network jitter.
local COMBO_SLACK = 0.15
local lastDash: { [Player]: number } = {}
-- Client and server clocks drift a little; accept a dash this much early.
local DASH_SLACK = 0.25

local function characterParts(player: Player): (Model?, Humanoid?, BasePart?)
    local character = player.Character
    if character == nil then
        return nil, nil, nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil, nil, nil
    end
    return character, humanoid, root
end

-- True if nothing solid (walls, rocks, cliffs) sits between the player and the enemy.
local function clearLine(character: Model, from: Vector3, enemy: EnemyService.Target): boolean
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character, enemy.model }
    params.RespectCanCollide = true
    local result = workspace:Raycast(from, enemy.root.Position - from, params)
    return result == nil
end

local function toOthers(player: Player, remote: string, ...: any)
    for _, other in Players:GetPlayers() do
        if other ~= player then
            Net.event(remote):FireClient(other, player, ...)
        end
    end
end

local function onCharge(player: Player, charging: unknown)
    if charging == "Leap" then
        local _, _, root = characterParts(player)
        if root ~= nil then
            leapFrom[player] = root.Position
        end
        -- The awakened blade's dive: the charge keeps counting until it lands.
        toOthers(player, Remotes.PlayerCharging, "Leap")
        return
    end
    if charging == true then
        chargeStart[player] = os.clock()
    else
        chargeStart[player] = nil
    end
    toOthers(player, Remotes.PlayerCharging, charging == true)
end

local function onStrike(player: Player, charged: unknown, aim: unknown)
    local now = os.clock()
    if not Strike.isReady(lastStrike[player], now, CombatConfig.StrikeServerSlack) then
        return
    end
    local data = PlayerDataService.getData(player)
    local character, _, root = characterParts(player)
    if data == nil or character == nil or root == nil or Downed.is(player) then
        return
    end
    -- Striking always draws the weapon (the pick goes on the back).
    GauntletService.hold(player, "Weapon")
    -- The combo and the charge belong to the sword; the gauntlet punches as before.
    local weapon = character:FindFirstChild("EngineeringGauntlet")
    local sword = weapon ~= nil and weapon:GetAttribute("Style") == "Sword"
    local fused = sword and weapon ~= nil and weapon:GetAttribute("AuraFused") == true
    local isDive = fused and charged == "Dive"
    local charge = if sword and (charged == true or isDive) then Strike.chargeFraction(chargeStart[player], now) else 0
    chargeStart[player] = nil
    local step = if charge > 0
        then 0
        elseif sword then Strike.nextComboStep(comboStep[player], lastStrike[player], now, COMBO_SLACK)
        else 1
    comboStep[player] = step
    lastStrike[player] = now
    -- Everyone else sees this player's swing too.
    toOthers(player, Remotes.PlayerStruck, step, charge, if isDive and charge > 0 then "Dive" else nil)
    local damage = Strike.damageFor(data.GauntletTier)
        * (
            if isDive and charge > 0
                then Strike.diveMultiplier(charge)
                elseif charge > 0 then Strike.chargedMultiplier(charge)
                else Strike.comboMultiplier(step)
        )
    local powers = DungeonPowers.of(player)
    if powers ~= nil then
        damage *= powers.damage * (if charge > 0 then powers.charged else 1)
    end
    damage = math.floor(damage + 0.5)

    -- The dive lands where the client flew the character, which the server may not
    -- have seen yet: accept that point if it's within a dive of the take-off and no
    -- wall stands between them.
    local origin = root.Position
    local from: Vector3? = leapFrom[player]
    leapFrom[player] = nil
    if isDive and typeof(aim) == "Vector3" and from then
        local landing = aim :: Vector3
        local flat = Vector3.new(landing.X - from.X, 0, landing.Z - from.Z)
        if flat.Magnitude <= CombatConfig.DiveReachMax + 6 and math.abs(landing.Y - from.Y) <= 30 then
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { character }
            params.RespectCanCollide = true
            local lift = Vector3.new(0, 1.5, 0)
            if workspace:Raycast(from + lift, landing - from, params) == nil then
                origin = landing
            end
        end
    end
    local aimedId = if type(aim) == "string" then aim else nil

    local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
    local candidates: { Strike.Candidate } = {}
    local byId: { [string]: EnemyService.Target } = {}
    for _, enemy in EnemyService.targets() do
        byId[enemy.id] = enemy
        local offset = enemy.root.Position - origin
        local flat = Vector3.new(offset.X, 0, offset.Z)
        -- Measured to the enemy's edge (legs and shell reach past the root), so big
        -- enemies can be hit from their side.
        local reach = math.max(enemy.root.Size.X, enemy.root.Size.Z) * 0.8
        local distance = math.max(0, flat.Magnitude - reach)
        local facing = if flat.Magnitude > 0.01 then look:Dot(flat.Unit) else 1
        -- The client's lock-on aimed here: trust the aim, still check the reach.
        if aimedId == enemy.id then
            facing = 1
            distance = math.max(0, distance - CombatConfig.AimedReachSlack)
        end
        if math.abs(offset.Y) < 12 then
            table.insert(candidates, { id = enemy.id, distance = distance, facing = facing })
        end
    end
    if charge > 0 then
        local hits: { EnemyService.Target } = {}
        local further = if powers ~= nil then powers.chargedReach else 0
        local targets: { string } = if isDive
            then Strike.pickDiveTargets(candidates, further)
            else Strike.pickCleaveTargets(candidates, further)
        for _, id in targets do
            local enemy = byId[id]
            if enemy ~= nil and clearLine(character, origin, enemy) then
                table.insert(hits, enemy)
                enemy.damage(player, damage)
            end
        end
        for _, enemy in hits do
            EnemyService.struckHard(enemy.id, player)
        end
        DungeonPowers.struck(player, hits, damage, origin, look, "Charged")
        if #hits == 0 and not ShaftService.onStrike(player, data) then
            ArchiveService.onStrike(player, data)
        end
        return
    end
    local targetId = Strike.pickTarget(candidates)
    local enemy = if targetId ~= nil then byId[targetId] else nil
    local blow: DungeonPowers.Blow = if step == CombatConfig.ComboLength then "Third" else "Usual"
    if enemy == nil or not clearLine(character, root.Position, enemy) then
        DungeonPowers.struck(player, {}, damage, origin, look, blow)
        -- No enemy to hit: the strike may land on the shaft rubble or the Vault seal.
        if not ShaftService.onStrike(player, data) then
            ArchiveService.onStrike(player, data)
        end
        return
    end
    enemy.damage(player, damage)
    DungeonPowers.struck(player, { enemy }, damage, origin, look, blow)
end

-- Movement is the client's; the server only checks the dash is allowed and gives the
-- short guard window that EnemyService reads before landing a hit.
local function onDash(player: Player)
    local data = PlayerDataService.getData(player)
    local character = player.Character
    if data == nil or character == nil then
        return
    end
    local now = os.clock()
    -- Under the Warden's weight nobody dashes.
    local pressed = character:GetAttribute("PressedUntil")
    if type(pressed) == "number" and now < pressed then
        return
    end
    local last = lastDash[player]
    local powers = DungeonPowers.of(player)
    local ok = Dash.canDash(
        Progression.levelForXp(data.Xp),
        if last ~= nil then last - DASH_SLACK else nil,
        now,
        if powers ~= nil then powers.dashWait else nil
    )
    if not ok then
        return
    end
    lastDash[player] = now
    character:SetAttribute("GuardUntil", now + MovementConfig.DashGuardSeconds)
end

local function onCharacter(player: Player, character: Model)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid == nil or not humanoid:IsA("Humanoid") then
        return
    end
    humanoid.MaxHealth = CombatConfig.PlayerMaxHealth
    humanoid.Health = CombatConfig.PlayerMaxHealth
    -- Roblox's default regen heals all the time; ours waits until the fight is over.
    local defaultRegen = character:WaitForChild("Health", 5)
    if defaultRegen ~= nil and defaultRegen:IsA("Script") then
        defaultRegen:Destroy()
    end
    humanoid.Died:Connect(function()
        -- (Whoever falls in the dungeon wakes at its door: DungeonService.)
        if player:GetAttribute(Dungeon.Attribute) ~= nil then
            return
        end
        PlayerDataService.notify(player, "Knocked out! Back to the Camp. You kept everything.", "Warning")
    end)
end

-- True if the character stands in a Luminous Pool (parts tagged "HealPool" with a Radius).
local function inHealPool(character: Model): boolean
    local root = character:FindFirstChild("HumanoidRootPart")
    if root == nil or not root:IsA("BasePart") then
        return false
    end
    local p = root.Position
    for _, pool in CollectionService:GetTagged("HealPool") do
        local radius = pool:GetAttribute("Radius")
        if pool:IsA("BasePart") and type(radius) == "number" then
            local c = pool.Position
            if Health.isInPool(p.X, p.Y, p.Z, c.X, c.Y, c.Z, radius) then
                return true
            end
        end
    end
    return false
end

local function regenLoop()
    while true do
        local now = os.clock()
        for _, player in Players:GetPlayers() do
            local character, humanoid = characterParts(player)
            local isInside = player:GetAttribute(Dungeon.Attribute) ~= nil
            if character ~= nil and humanoid ~= nil and humanoid.Health < humanoid.MaxHealth and not isInside then
                local lastHit = character:GetAttribute("LastHitAt")
                local healed = if inHealPool(character)
                    then Health.poolHeal(humanoid.Health, humanoid.MaxHealth, REGEN_TICK)
                    else Health.regen(
                        humanoid.Health,
                        humanoid.MaxHealth,
                        if type(lastHit) == "number" then lastHit else nil,
                        now,
                        REGEN_TICK
                    )
                if healed ~= humanoid.Health then
                    humanoid.Health = healed
                end
            end
        end
        task.wait(REGEN_TICK)
    end
end

function CombatService.start()
    Players.RespawnTime = CombatConfig.RespawnSeconds
    PlayerHealth.start()
    Net.event(Remotes.Strike).OnServerEvent:Connect(onStrike)
    Net.event(Remotes.Charge).OnServerEvent:Connect(onCharge)
    Net.event(Remotes.Dash).OnServerEvent:Connect(onDash)

    local function watch(player: Player)
        player.CharacterAdded:Connect(function(character: Model)
            onCharacter(player, character)
        end)
        if player.Character ~= nil then
            task.spawn(onCharacter, player, player.Character)
        end
    end
    for _, player in Players:GetPlayers() do
        watch(player)
    end
    Players.PlayerAdded:Connect(watch)
    Players.PlayerRemoving:Connect(function(player: Player)
        lastStrike[player] = nil
        lastDash[player] = nil
        comboStep[player] = nil
        chargeStart[player] = nil
        leapFrom[player] = nil
    end)

    task.spawn(regenLoop)
end

return CombatService
