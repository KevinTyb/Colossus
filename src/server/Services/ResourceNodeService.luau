--!strict

--[[
    Makes every Part tagged "ResourceNode" minable.

    A node needs a "NodeType" attribute naming a type in Shared.Config.ResourceNodes.
    A node with a "RevealFlag" attribute is hidden until the player's scanner reveals it.
    A node type with a revealLevel above 1 is hidden for players below that level.
    Each player has their own cooldown per node. The server checks distance, tier
    and cooldown before adding anything. With Echo awake there is a little more
    (Gathering/MaterialInsight).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Gathering = require(Shared.Gathering.Gathering)
local Inventory = require(Shared.Inventory.Inventory)
local Items = require(Shared.Config.Items)
local MaterialInsight = require(Shared.Gathering.MaterialInsight)
local PlayerFlags = require(Shared.Config.PlayerFlags)
local Progression = require(Shared.Progression.Progression)
local Remotes = require(Shared.Net.Remotes)
local ResourceNodes = require(Shared.Config.ResourceNodes)
local ToolConfig = require(Shared.Config.ToolConfig)

local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local TAG = "ResourceNode"
-- Recharges at least this long are counted down on the player's Mine prompt.
local SHOWN_COOLDOWN = 3

local ResourceNodeService = {}

local lastMined: { [Player]: { [BasePart]: number } } = {}
local setUp: { [BasePart]: boolean } = {}
-- What each player has gathered towards the next one that Echo finds them.
local insight: { [Player]: MaterialInsight.Saved } = {}

local function onTriggered(player: Player, node: BasePart, nodeType: ResourceNodes.NodeTypeDefinition)
    local data = PlayerDataService.getData(player)
    if data == nil then
        return
    end
    -- A hidden deposit can't be mined until this player's scanner has revealed it.
    local revealFlag = node:GetAttribute("RevealFlag")
    if PlayerFlags.isFlagId(revealFlag) and data.Flags[revealFlag :: PlayerFlags.FlagId] ~= true then
        return
    end
    -- Advanced deposits don't exist for players below their level.
    if not Gathering.isVisibleAt(nodeType, Progression.levelForXp(data.Xp)) then
        return
    end

    local times = lastMined[player]
    if times == nil then
        times = {}
        lastMined[player] = times
    end

    local now = os.clock()
    -- Measured to the closest point of the node, which is never further than the
    -- prompt's own centre-based distance, so honest players always pass.
    local distance = Proximity.distanceTo(player, node)
    local capacity = PlayerDataService.getCapacity(player)
    local ok, reason, added =
        Gathering.mine(data.Inventory, nodeType, data.GauntletTier, times[node], now, distance, capacity)

    if ok then
        times[node] = now
        local name = Items.get(nodeType.item).displayName
        local saved = insight[player]
        if saved == nil then
            saved = {}
            insight[player] = saved
        end
        local extra = MaterialInsight.extra(saved, data.Flags, nodeType.item, added)
        local found = if extra > 0 then Inventory.add(data.Inventory, nodeType.item, extra, capacity) else 0
        -- The HUD itself shows what you gain. Only Echo's find needs a word.
        if found > 0 then
            PlayerDataService.notify(player, `Echo found {found} more {name}`, "Success")
        end
        ProgressionService.award(player, data, nodeType.xp)
        PlayerDataService.replicate(player)
        -- Long recharges are shown on the player's prompt, so they know when to come back.
        if nodeType.cooldownSeconds >= SHOWN_COOLDOWN then
            Net.event(Remotes.NodeCooldown):FireClient(player, node, nodeType.cooldownSeconds)
        end
    elseif reason == "Full" then
        local name = Items.get(nodeType.item).displayName
        PlayerDataService.notify(player, `Your {name} storage is full ({capacity})`, "Warning")
    elseif reason == "TierTooLow" then
        PlayerDataService.notify(player, "This vein is too hard for you, until the Groundskeeper wakes", "Warning")
    end
    -- "TooFar" and "Cooldown" are ignored silently: they happen to honest players with lag.
end

local function setUpNode(instance: Instance)
    if not instance:IsA("BasePart") or setUp[instance] then
        return
    end
    local typeName = instance:GetAttribute("NodeType")
    if not ResourceNodes.isNodeTypeId(typeName) then
        warn(`[ResourceNodeService] {instance:GetFullName()} has an unknown NodeType: {tostring(typeName)}`)
        return
    end
    local nodeType = ResourceNodes.get(typeName :: ResourceNodes.NodeTypeId)
    setUp[instance] = true

    local prompt =
        Proximity.createPrompt(instance, "Mine", nodeType.displayName, nodeType.holdSeconds, nodeType.maxDistance)
    -- Holding Mine takes the pick out and swings it at the node on every screen
    -- (MiningAt on the character; the clients animate it).
    prompt.PromptButtonHoldBegan:Connect(function(player: Player)
        GauntletService.hold(player, "Pick")
        local character = player.Character
        if character ~= nil then
            character:SetAttribute(ToolConfig.MiningAttribute, instance.Position)
        end
    end)
    prompt.PromptButtonHoldEnded:Connect(function(player: Player)
        local character = player.Character
        if character ~= nil then
            character:SetAttribute(ToolConfig.MiningAttribute, nil)
        end
    end)
    prompt.Triggered:Connect(function(player: Player)
        GauntletService.hold(player, "Pick")
        onTriggered(player, instance, nodeType)
    end)
end

function ResourceNodeService.start()
    for _, instance in CollectionService:GetTagged(TAG) do
        setUpNode(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUpNode)
    Players.PlayerRemoving:Connect(function(player: Player)
        lastMined[player] = nil
        insight[player] = nil
    end)
end

return ResourceNodeService
