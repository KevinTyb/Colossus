--!strict

--[[
    The old writing that only Echo can read (Shared/Config/Writings, GDD "Lost Knowledge"):
    records what a player has read, and gives its XP the first time.

    The writing is drawn and read on the player's own screen (client WritingController). Here
    it is checked that they have Echo, that this piece shows itself to them, and that they are
    there: the marks are parts tagged "EchoWriting" (World/EchoWritings).

    Studio aids (Workspace attributes):
    - TestEchoGifts: tick it to have Echo awake at once, wherever you are, with none of the
      writing read and the card with its gifts to come. It unticks itself.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local PlayerFlags = require(Shared.Config.PlayerFlags)
local Remotes = require(Shared.Net.Remotes)
local Writings = require(Shared.Config.Writings)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

-- The writing can lie a little way from its mark, and is read from a little way off.
local DISTANCE = 26

local WritingService = {}

local function onRead(player: Player, value: unknown)
    local data = PlayerDataService.getData(player)
    if data == nil or not Writings.isWritingId(value) then
        return
    end
    local id: Writings.WritingId = value :: any
    if Writings.isRead(data.Flags, id) or not Writings.isShown(data.Flags, id) then
        return
    end
    for _, mark in CollectionService:GetTagged("EchoWriting") do
        if
            mark:IsA("BasePart")
            and mark:GetAttribute("WritingId") == id
            and Proximity.distanceTo(player, mark) <= DISTANCE
        then
            local writing = Writings.get(id)
            data.Flags[writing.flag] = true
            ProgressionService.award(player, data, writing.xp)
            PlayerDataService.replicate(player)
            return
        end
    end
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    local TEST = "TestEchoGifts"
    if workspace:GetAttribute(TEST) == nil then
        workspace:SetAttribute(TEST, false)
    end
    local OWL: PlayerFlags.FlagId, CARD: PlayerFlags.FlagId = "EchoAwake", "SeenEchoGifts"
    local function give(player: Player)
        local data = PlayerDataService.getData(player)
        if data == nil then
            return
        end
        data.Flags[OWL] = true
        data.Flags[CARD] = nil
        for _, writing in Writings.all do
            data.Flags[writing.flag] = nil
        end
        player:SetAttribute("Echo", true)
        PlayerDataService.replicate(player)
    end
    workspace:GetAttributeChangedSignal(TEST):Connect(function()
        if workspace:GetAttribute(TEST) == true then
            workspace:SetAttribute(TEST, false)
            for _, player in Players:GetPlayers() do
                give(player)
            end
        end
    end)
    -- Ticked before the game was started: as soon as somebody is there.
    PlayerDataService.onLoaded(function(player: Player)
        if workspace:GetAttribute(TEST) == true then
            workspace:SetAttribute(TEST, false)
            give(player)
        end
    end)
end

function WritingService.start()
    Net.event(Remotes.ReadWriting).OnServerEvent:Connect(onRead)
    watchStudioAids()
end

return WritingService
