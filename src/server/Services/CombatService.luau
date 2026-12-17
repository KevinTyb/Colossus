--!strict

--[[
    Player health and the gauntlet strike.

    Health: 100, shown in the HUD. Roblox's default regen script is removed and
    replaced with ours, which waits until the player has been out of combat for a
    few seconds. A defeated player respawns at the Camp and keeps everything.

    Strike: the client only says "I struck". The server picks the closest enemy in
    range and in front of the character, checks the cooldown and that nothing solid
    is in the way, and deals the gauntlet tier's damage.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CombatConfig = require(Shared.Config.CombatConfig)
local Health = require(Shared.Combat.Health)
local Remotes = require(Shared.Net.Remotes)
local Strike = require(Shared.Combat.Strike)

local EnemyService = require(script.Parent.EnemyService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)

local REGEN_TICK = 0.25

local CombatService = {}

local lastStrike: { [Player]: number } = {}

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
local function clearLine(character: Model, from: Vector3, enemy: EnemyService.Enemy): boolean
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character, enemy.model }
    params.RespectCanCollide = true
    local result = workspace:Raycast(from, enemy.root.Position - from, params)
    return result == nil
end

local function onStrike(player: Player)
    local now = os.clock()
    if not Strike.isReady(lastStrike[player], now) then
        return
    end
    local data = PlayerDataService.getData(player)
    local character, _, root = characterParts(player)
    if data == nil or character == nil or root == nil then
        return
    end
    lastStrike[player] = now
    -- Everyone else sees this player's punch too.
    for _, other in Players:GetPlayers() do
        if other ~= player then
            Net.event(Remotes.PlayerStruck):FireClient(other, player)
        end
    end

    local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
    local candidates: { Strike.Candidate } = {}
    for _, enemy in EnemyService.list() do
        local offset = enemy.root.Position - root.Position
        local flat = Vector3.new(offset.X, 0, offset.Z)
        -- Measured to the enemy's edge, so big enemies can be hit from their side.
        local reach = math.max(enemy.root.Size.X, enemy.root.Size.Z) / 2
        local distance = math.max(0, flat.Magnitude - reach)
        local facing = if flat.Magnitude > 0.01 then look:Dot(flat.Unit) else 1
        if math.abs(offset.Y) < 12 then
            table.insert(candidates, { id = enemy.id, distance = distance, facing = facing })
        end
    end
    local targetId = Strike.pickTarget(candidates)
    local enemy = if targetId ~= nil then EnemyService.get(targetId) else nil
    if enemy == nil or not clearLine(character, root.Position, enemy) then
        return
    end
    EnemyService.damage(enemy, player, Strike.damageFor(data.GauntletTier))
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
        PlayerDataService.notify(player, "Knocked out! Back to the Camp. You kept everything.", "Warning")
    end)
end

local function regenLoop()
    while true do
        local now = os.clock()
        for _, player in Players:GetPlayers() do
            local character, humanoid = characterParts(player)
            if character ~= nil and humanoid ~= nil and humanoid.Health < humanoid.MaxHealth then
                local lastHit = character:GetAttribute("LastHitAt")
                local healed = Health.regen(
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
    Net.event(Remotes.Strike).OnServerEvent:Connect(onStrike)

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
    end)

    task.spawn(regenLoop)
end

return CombatService
