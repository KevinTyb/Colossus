--!strict

--[[
    The shape of a player's saved data, and how to clean it after loading.
    ProfileStore saves this table as-is, so it must stay plain data:
    string keys, numbers, booleans and tables only.

    Versions:
    1. M1: inventory, quest items, restoration, gauntlet tier.
    2. M2: XP and one-time flags. Saves from version 1 get XP back-filled for the
       repairs and awakening they already did, so early testers aren't sent back to level 1.
    3. M3: found discoveries (the Journal). Saves from version 2 start with none found;
       the Caverns shaft and visited areas are flags, which version 2 already had.
    4. Dialogue questions asked (so a speaker's reaction to a moment comes first only
       once, ever). Older saves start with none asked.
    5. What the player has chosen to wear (their title, their sword's look). Older saves have chosen nothing.
    6. Expeditions: the jobs taken from the Salvager, and the tokens earned with them. Older saves start with none.
    7. The Guardian's daily gift: when the last one was taken, and how many so far. Older saves have had none.
    8. The dungeon: the best run, and how many so far. Older saves have made none.
    9. What the player has bought of the Salvager's weekly goods. Older saves have bought nothing.
    10. The dungeon's armour: what they have, and what they wear of it. Older saves have none.
    11. The day whose first run in the dungeon has paid double, and the second mendings bought
        from the Salvager. Older saves have neither.
]]

local Armour = require("../Dungeon/Armour")
local Colossi = require("../Config/Colossi")
local Dialogue = require("../Config/Dialogue")
local Dungeon = require("../Dungeon/Dungeon")
local ExpeditionBoard = require("../Expeditions/ExpeditionBoard")
local Gauntlets = require("../Config/Gauntlets")
local GuardianGift = require("../Restoration/GuardianGift")
local Inventory = require("../Inventory/Inventory")
local Journal = require("../Discoveries/Journal")
local PlayerFlags = require("../Config/PlayerFlags")
local Progression = require("../Progression/Progression")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Restoration = require("../Restoration/Restoration")
local WeeklyGoods = require("../Expeditions/WeeklyGoods")
local Wearing = require("./Wearing")

export type PlayerData = {
    SchemaVersion: number,
    Inventory: Inventory.Items,
    QuestItems: QuestItemSet.QuestItemSet,
    Restoration: Restoration.RestorationState,
    GauntletTier: number,
    Xp: number,
    Flags: PlayerFlags.Flags,
    Discoveries: Journal.Found,
    Asked: Dialogue.Asked,
    Wearing: Wearing.Wearing,
    Expeditions: ExpeditionBoard.State,
    GuardianGift: GuardianGift.State,
    Dungeon: Dungeon.Best,
    Goods: WeeklyGoods.State,
    Armour: Armour.State,
}

local CURRENT_VERSION = 11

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
        Xp = 0,
        Flags = {},
        Discoveries = Journal.new(),
        Asked = {},
        Wearing = Wearing.new(),
        Expeditions = ExpeditionBoard.new(),
        GuardianGift = GuardianGift.new(),
        Dungeon = Dungeon.new(),
        Goods = WeeklyGoods.new(),
        Armour = Armour.new(),
    }
end

-- The XP a player has earned from restoration progress alone.
function PlayerDataSchema.restorationXp(state: Restoration.RestorationState): number
    local xp = 0
    for colossusId: Colossi.ColossusId, colossus in Colossi.definitions do
        for _, component in colossus.components do
            if Restoration.isRestored(state, colossusId, component.id) then
                xp += component.xp
            end
        end
        if Restoration.isAwakened(state, colossusId) then
            xp += colossus.awakeningXp
        end
    end
    return xp
end

-- The highest gauntlet tier the player's awakenings grant, or 1.
function PlayerDataSchema.awakeningTier(state: Restoration.RestorationState): number
    local tier = 1
    for colossusId: Colossi.ColossusId, colossus in Colossi.definitions do
        local granted = colossus.awakeningGauntletTier
        if granted ~= nil and Restoration.isAwakened(state, colossusId) then
            tier = math.max(tier, granted)
        end
    end
    return tier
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
        data.GauntletTier = math.min(tier, Gauntlets.MaxTier)
    end
    -- A gauntlet earned by awakening is never lost, including by M1 testers who awakened before Tier II existed.
    data.GauntletTier = math.max(data.GauntletTier, PlayerDataSchema.awakeningTier(data.Restoration))
    data.Xp = Progression.sanitizeXp(source.Xp)
    data.Flags = PlayerFlags.sanitize(source.Flags)
    data.Discoveries = Journal.sanitize(source.Discoveries)
    data.Asked = Dialogue.sanitizeAsked(source.Asked)
    data.Wearing = Wearing.sanitize(source.Wearing)
    data.Expeditions = ExpeditionBoard.sanitize(source.Expeditions)
    data.GuardianGift = GuardianGift.sanitize(source.GuardianGift)
    data.Dungeon = Dungeon.sanitize(source.Dungeon)
    data.Goods = WeeklyGoods.sanitize(source.Goods)
    data.Armour = Armour.sanitize(source.Armour)

    -- Version 1 had no XP: credit what the player already restored.
    local version = source.SchemaVersion
    if type(version) ~= "number" or version < 2 then
        data.Xp = math.max(data.Xp, PlayerDataSchema.restorationXp(data.Restoration))
    end
    return data
end

return table.freeze(PlayerDataSchema)
