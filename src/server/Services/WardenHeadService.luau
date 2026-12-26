--!strict

--[[
    The Warden's head (M4, docs 17-Warden-Defeat.md): what his end leaves on the field, for
    each player who has beaten him to take once. It is a quest item (Config/QuestItems) that
    nothing uses up, and the flag that comes with it lets the Tinker and the Groundskeeper
    speak of it (Config/Dialogue).

    Each player's own screen draws the head and shows or hides the prompt (client
    WardenArenaController); whether they may have it is decided here.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PlayerFlags = require(Shared.Config.PlayerFlags)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local QuestItems = require(Shared.Config.QuestItems)

local PlayerDataService = require(script.Parent.PlayerDataService)
local Proximity = require(script.Parent.Proximity)

local HEAD: QuestItems.QuestItemId = "WardensHead"
local BEATEN_FLAG: PlayerFlags.FlagId = "WardenDefeated"
local TAKEN_FLAG: PlayerFlags.FlagId = "WardenHeadTaken"
local PROMPT_DISTANCE = 12
local HOLD_SECONDS = 1.2

local WardenHeadService = {}

local function take(player: Player, mark: BasePart)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, mark) > PROMPT_DISTANCE then
        return
    end
    if data.Flags[BEATEN_FLAG] ~= true or data.Flags[TAKEN_FLAG] == true then
        return
    end
    data.Flags[TAKEN_FLAG] = true
    QuestItemSet.grant(data.QuestItems, HEAD)
    PlayerDataService.notify(player, `Recovered: {QuestItems.get(HEAD).displayName}`, "Success")
    PlayerDataService.notify(player, "Someone in the valley may know the face. Show it to them.", "Info")
    PlayerDataService.replicate(player)
end

local function setUp(instance: Instance)
    if not instance:IsA("BasePart") then
        return
    end
    local name = QuestItems.get(HEAD).displayName
    local prompt = Proximity.createPrompt(instance, "Take", name, HOLD_SECONDS, PROMPT_DISTANCE)
    prompt.Name = "WardenHeadPrompt"
    prompt.Triggered:Connect(function(player: Player)
        take(player, instance)
    end)
end

function WardenHeadService.start()
    for _, instance in CollectionService:GetTagged("WardenHead") do
        setUp(instance)
    end
    CollectionService:GetInstanceAddedSignal("WardenHead"):Connect(setUp)
end

return WardenHeadService
