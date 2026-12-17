--!strict

--[[
    Hidden discoveries: parts tagged "Discovery" with a "DiscoveryId" attribute get an
    Examine prompt. The first time a player examines one, it goes in their Journal
    (saved), they get its XP, and their client shows the find. Finding all ten adds
    the collection bonus and a title.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Discoveries = require(Shared.Config.Discoveries)
local Journal = require(Shared.Discoveries.Journal)
local Remotes = require(Shared.Net.Remotes)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local TAG = "Discovery"
-- Prompts are checked by the client; the server allows a little slack for lag.
local DISTANCE_SLACK = 4
local HOLD_SECONDS = 0.6

local DiscoveryService = {}

local setUp: { [Instance]: boolean } = {}

local function onExamine(player: Player, part: BasePart, id: Discoveries.DiscoveryId)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, part) > Discoveries.ExamineDistance + DISTANCE_SLACK then
        return
    end
    local result = Journal.record(data.Discoveries, id)
    if not result.isNew then
        return
    end
    ProgressionService.award(player, data, result.xp)
    Net.event(Remotes.Discovered):FireClient(player, id, result.xp, result.completed)
    PlayerDataService.replicate(player)
end

local function setUpDiscovery(instance: Instance)
    if not instance:IsA("BasePart") or setUp[instance] then
        return
    end
    local id = instance:GetAttribute("DiscoveryId")
    if not Discoveries.isDiscoveryId(id) then
        warn(`[DiscoveryService] {instance:GetFullName()} has an unknown DiscoveryId: {tostring(id)}`)
        return
    end
    setUp[instance] = true
    local prompt =
        Proximity.createPrompt(instance, "Examine", "Something old", HOLD_SECONDS, Discoveries.ExamineDistance)
    prompt.Name = "DiscoveryPrompt"
    prompt.Triggered:Connect(function(player: Player)
        onExamine(player, instance, id :: Discoveries.DiscoveryId)
    end)
end

function DiscoveryService.start()
    for _, instance in CollectionService:GetTagged(TAG) do
        setUpDiscovery(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUpDiscovery)
end

return DiscoveryService
