--!strict

--[[
    The sets of the dungeon's armour. Every set is of one rarity, so a boss first rolls the rarity
    (Dungeon/Armour) and then which of its open sets the piece is of.
    Pure: tested in Lune.

    Most sets are there from the first day. From FIRST_WEEK on one of the weekly ones opens every
    Monday, at midnight UTC, on every server at once and without an update. Each stays for good.
    One set is always this week's own, and comes twice as often as the others of its rarity: the
    new one, or if there is no new one the sets that no boss wears take turns.

    New sets go at the end of `sets`: never change the order of the ones that are open.
]]

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Restorer"
export type SetId =
    "ScrapKing"
    | "TwinSentinels"
    | "Swordswoman"
    | "Restorer"
    | "Ashwalker"
    | "Tidebound"
    | "Bloomwarden"
    | "Stormcaller"
    | "Lanternkeeper"
    | "Gearwright"
    | "Frostbound"
    | "Sunforged"
export type Set = { id: SetId, rarity: RarityId }

local sets: { Set } = {
    -- What the bosses wear, and what the Restorers wore.
    { id = "ScrapKing", rarity = "Common" },
    { id = "TwinSentinels", rarity = "Uncommon" },
    { id = "Swordswoman", rarity = "Legendary" },
    { id = "Restorer", rarity = "Restorer" },
    -- No boss wears these.
    { id = "Ashwalker", rarity = "Common" },
    { id = "Tidebound", rarity = "Uncommon" },
    { id = "Bloomwarden", rarity = "Rare" },
    { id = "Stormcaller", rarity = "Epic" },
    -- One each Monday.
    { id = "Lanternkeeper", rarity = "Uncommon" },
    { id = "Gearwright", rarity = "Rare" },
    { id = "Frostbound", rarity = "Epic" },
    { id = "Sunforged", rarity = "Legendary" },
}
for _, set in sets do
    table.freeze(set)
end

-- So many of them belong to somebody, and so many are there from the first day.
local OWNED, FROM_THE_START = 4, 8
-- The week (WeeklyGoods.weekOf) in which the first weekly one opens. Nil until the game is
-- released: then it is the week after that.
local FIRST_WEEK: number? = nil
-- How much more often this week's set comes than another one of its rarity.
local WEEKS_OWN = 2

local rarityOf: { [string]: RarityId } = {}
for _, set in sets do
    rarityOf[set.id] = set.rarity
end

local ArmourSets = {}

ArmourSets.all = table.freeze(sets)
ArmourSets.WeeksOwn = WEEKS_OWN

-- The rarity of a set, or nil if there is none of that name.
function ArmourSets.rarity(id: string): RarityId?
    return rarityOf[id]
end

-- `tryOut` is how many weekly ones are open at least, for Studio.
local function count(week: number, tryOut: number?): number
    local weekly = if FIRST_WEEK ~= nil then week - FIRST_WEEK + 1 else 0
    local more = math.max(weekly, math.floor(tryOut or 0), 0)
    return math.min(FROM_THE_START + more, #sets)
end

-- The sets that are open in this week, in the order they came.
function ArmourSets.open(week: number, tryOut: number?): { Set }
    local list: { Set } = {}
    for i = 1, count(week, tryOut) do
        table.insert(list, sets[i])
    end
    return list
end

-- This week's own set.
function ArmourSets.ofWeek(week: number, tryOut: number?): Set
    local many = count(week, tryOut)
    if many > count(week - 1, tryOut) then
        return sets[many]
    end
    return sets[OWNED + week % (many - OWNED) + 1]
end

-- Which set a piece of this rarity is of, for a roll in [0, 1).
function ArmourSets.pick(rarity: RarityId, week: number, tryOut: number?, roll: number): SetId
    local star = ArmourSets.ofWeek(week, tryOut)
    local lots: { SetId } = {}
    for _, set in ArmourSets.open(week, tryOut) do
        if set.rarity == rarity then
            for _ = 1, if set.id == star.id then WEEKS_OWN else 1 do
                table.insert(lots, set.id)
            end
        end
    end
    return lots[math.min(math.floor(roll * #lots) + 1, #lots)]
end

return table.freeze(ArmourSets)
