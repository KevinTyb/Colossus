--!strict

--[[
    Loads and saves each player's data with ProfileStore, and sends their state to
    their client.

    ProfileStore locks the profile to one server at a time, so a player who rejoins
    quickly can't load stale data and duplicate items. When Studio has no API access
    ProfileStore uses an in-memory store automatically: data then lasts only for that
    play session. Turn on Game Settings > Security > Enable Studio Access to API Services
    to test real saving.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.Vendor.ProfileStore)

local Shared = ReplicatedStorage.Shared
local Armour = require(Shared.Dungeon.Armour)
local Dialogue = require(Shared.Config.Dialogue)
local ExpeditionBoard = require(Shared.Expeditions.ExpeditionBoard)
local Inventory = require(Shared.Inventory.Inventory)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local Journal = require(Shared.Discoveries.Journal)
local Levels = require(Shared.Config.Levels)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local PlayerFlags = require(Shared.Config.PlayerFlags)
local Progression = require(Shared.Progression.Progression)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local Remotes = require(Shared.Net.Remotes)
local Restoration = require(Shared.Restoration.Restoration)
local Titles = require(Shared.Progression.Titles)
local WeeklyGoods = require(Shared.Expeditions.WeeklyGoods)

local Net = require(script.Parent.Net)

type PlayerData = PlayerDataSchema.PlayerData

-- Bump the store name only for a deliberate wipe (for example before release).
local STORE_NAME = "PlayerData_v1"
-- Set on a player for every screen to see: the title they wear (client TitleTags).
local TITLE_ATTRIBUTE = "Title"

local PlayerDataService = {}

local store = ProfileStore.New(STORE_NAME, PlayerDataSchema.template())

type Profile = typeof(store:StartSessionAsync("", {}))

local profiles: { [Player]: Profile } = {}
local readyClients: { [Player]: boolean } = {}
local loadedCallbacks: { (Player, PlayerData) -> () } = {}

local function dataOf(profile: Profile): PlayerData
    return (profile :: any).Data :: PlayerData
end

local function onPlayerAdded(player: Player)
    local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
        Cancel = function()
            return player.Parent ~= Players
        end,
    })

    if profile == nil then
        -- Only happens when the server is shutting down or the player already left.
        if player.Parent == Players then
            player:Kick("Your data could not be loaded. Please rejoin.")
        end
        return
    end

    profile:AddUserId(player.UserId)
    profile:Reconcile()

    -- Replace every part of the saved data with a cleaned copy.
    local clean = PlayerDataSchema.sanitize((profile :: any).Data)
    local data = (profile :: any).Data
    for key, value in clean :: { [string]: any } do
        data[key] = value
    end

    profile.OnSessionEnd:Connect(function()
        profiles[player] = nil
        if player.Parent == Players then
            player:Kick("Your data session ended. Please rejoin.")
        end
    end)

    if player.Parent ~= Players then
        profile:EndSession()
        return
    end

    profiles[player] = profile
    for _, callback in loadedCallbacks do
        task.spawn(callback, player, dataOf(profile))
    end
    if readyClients[player] then
        PlayerDataService.replicate(player)
    end
end

local function onPlayerRemoving(player: Player)
    readyClients[player] = nil
    local profile = profiles[player]
    if profile ~= nil then
        profiles[player] = nil
        profile:EndSession()
    end
end

function PlayerDataService.start()
    Net.event(Remotes.ClientReady).OnServerEvent:Connect(function(player: Player)
        readyClients[player] = true
        if profiles[player] ~= nil then
            PlayerDataService.replicate(player)
        end
    end)

    -- "Seen" flags only: they stop a camera hint or cinematic repeating and grant nothing.
    Net.event(Remotes.MarkSeen).OnServerEvent:Connect(function(player: Player, flagId: unknown)
        local data = PlayerDataService.getData(player)
        if data == nil or not PlayerFlags.isClientSettable(flagId) then
            return
        end
        -- The blade only awakens at the top level.
        if flagId == "SeenBladeAwakening" and Progression.levelForXp(data.Xp) < Levels.MaxLevel then
            return
        end
        if data.Flags[flagId :: PlayerFlags.FlagId] ~= true then
            data.Flags[flagId :: PlayerFlags.FlagId] = true
            PlayerDataService.replicate(player)
        end
    end)

    -- Asked questions grant nothing; they only order the dialogue list.
    Net.event(Remotes.DialogueAsked).OnServerEvent:Connect(function(player: Player, id: unknown, topicId: unknown)
        local data = PlayerDataService.getData(player)
        if data == nil or not Dialogue.hasTopic(id, topicId) then
            return
        end
        data.Asked[Dialogue.askedKey(id :: Dialogue.DialogueId, topicId :: string)] = true
    end)

    Net.event(Remotes.WearTitle).OnServerEvent:Connect(function(player: Player, choice: unknown)
        local data = PlayerDataService.getData(player)
        if data == nil or not Titles.isChoice(choice) then
            return
        end
        if choice ~= "None" and not Titles.isEarned(choice :: Titles.TitleId, data.Flags, data.Discoveries) then
            return
        end
        if data.Wearing.title ~= choice then
            data.Wearing.title = choice :: Titles.Choice
            PlayerDataService.replicate(player)
        end
    end)

    Players.PlayerAdded:Connect(onPlayerAdded)
    Players.PlayerRemoving:Connect(onPlayerRemoving)
    for _, player in Players:GetPlayers() do
        task.spawn(onPlayerAdded, player)
    end
end

-- The player's live data, or nil while it is still loading.
function PlayerDataService.getData(player: Player): PlayerData?
    local profile = profiles[player]
    if profile == nil then
        return nil
    end
    return dataOf(profile)
end

-- Storage capacity per item stack. Paid storage and the Carrier companion add to this later.
function PlayerDataService.getCapacity(_player: Player): number
    return InventoryConfig.BaseStackCapacity
end

function PlayerDataService.onLoaded(callback: (Player, PlayerData) -> ())
    table.insert(loadedCallbacks, callback)
end

-- Sends the player's full state to their client.
function PlayerDataService.replicate(player: Player)
    local data = PlayerDataService.getData(player)
    if data == nil or not readyClients[player] then
        return
    end
    local snapshot: Remotes.StateSnapshot = {
        inventory = Inventory.snapshot(data.Inventory),
        questItems = QuestItemSet.snapshot(data.QuestItems),
        restoration = Restoration.snapshot(data.Restoration),
        capacity = PlayerDataService.getCapacity(player),
        gauntletTier = data.GauntletTier,
        xp = data.Xp,
        flags = table.clone(data.Flags),
        discoveries = Journal.snapshot(data.Discoveries),
        asked = table.clone(data.Asked),
        wearing = table.clone(data.Wearing),
        expeditions = ExpeditionBoard.snapshot(data.Expeditions),
        guardianGift = table.clone(data.GuardianGift),
        dungeon = table.clone(data.Dungeon),
        goods = WeeklyGoods.snapshot(data.Goods),
        armour = Armour.snapshot(data.Armour),
    }
    local title = Titles.worn(data.Wearing.title, data.Flags, data.Discoveries)
    player:SetAttribute(TITLE_ATTRIBUTE, if title ~= nil then title.name else nil)
    Net.event(Remotes.StateChanged):FireClient(player, snapshot)
end

function PlayerDataService.notify(player: Player, text: string, kind: Remotes.NoticeKind)
    Net.event(Remotes.Notice):FireClient(player, text, kind)
end

return PlayerDataService
