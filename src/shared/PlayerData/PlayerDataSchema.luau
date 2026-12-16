--!strict

--[[
    The shape of a player's saved data, and how to clean it after loading.
    ProfileStore saves this table as-is, so it must stay plain data:
    string keys, numbers, booleans and tables only.
]]

local Inventory = require("../Inventory/Inventory")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Restoration = require("../Restoration/Restoration")

export type PlayerData = {
    SchemaVersion: number,
    Inventory: Inventory.Items,
    QuestItems: QuestItemSet.QuestItemSet,
    Restoration: Restoration.RestorationState,
    GauntletTier: number,
}

local CURRENT_VERSION = 1
local MAX_GAUNTLET_TIER = 3

local PlayerDataSchema = {}

PlayerDataSchema.CurrentVersion = CURRENT_VERSION

-- The template for a brand-new player. Returns a fresh table every call.
function PlayerDataSchema.template(): PlayerData
    return {
        SchemaVersion = CURRENT_VERSION,
        Inventory = Inventory.new(),
        QuestItems = QuestItemSet.new(),
        Restoration = Restoration.new(),
        GauntletTier = 1,
    }
end

-- Returns a clean PlayerData from whatever was loaded. Never errors.
function PlayerDataSchema.sanitize(raw: unknown): PlayerData
    local data = PlayerDataSchema.template()
    if type(raw) ~= "table" then
        return data
    end
    local source = raw :: { [any]: any }
    data.Inventory = Inventory.sanitize(source.Inventory)
    data.QuestItems = QuestItemSet.sanitize(source.QuestItems)
    data.Restoration = Restoration.sanitize(source.Restoration)
    local tier = source.GauntletTier
    if type(tier) == "number" and tier == tier and math.floor(tier) == tier and tier >= 1 then
        data.GauntletTier = math.min(tier, MAX_GAUNTLET_TIER)
    end
    return data
end

return table.freeze(PlayerDataSchema)
