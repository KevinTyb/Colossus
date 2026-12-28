--!strict

--[[
    The Salvager's weekly goods: looks for big piles of the resources that a finished player has
    no other use for. Pure: tested in Lune.

    Every week he has five, the same for every player on every server: one cheap, three that
    cost most of a full storage, and one that also takes what has to be made first. Weeks turn
    on Monday at midnight UTC. What somebody has bought is theirs for good, and what they
    missed comes round again.

    So far all of them are colours for the blade (Config/BladeColours). Besides, he always has a
    second mending: whoever takes one down into the dungeon gets up again once in that run.
]]

local BladeColours = require("../Config/BladeColours")
local Inventory = require("../Inventory/Inventory")

type ColourId = BladeColours.ColourId

export type Good = { colour: ColourId, cost: Inventory.Cost }
-- What a player has bought, as saved, and how many mendings they have left.
export type State = { owned: { [ColourId]: boolean }, mendings: number }
export type Refusal = "NotHere" | "Owned" | "NotEnough" | "Full"

local SECONDS_PER_DAY, DAYS_PER_WEEK = 86400, 7
-- 1 January 1970 was a Thursday, three days after a Monday.
local AFTER_MONDAY = 3

local function good(colour: ColourId, cost: Inventory.Cost): Good
    return table.freeze({ colour = colour, cost = table.freeze(cost) })
end

-- The weeks in turn, each from the cheapest to the dearest.
local weeks: { { Good } } = {
    {
        good("Rust", { Iron = 150, MechanicalScrap = 100 }),
        good("Honey", { Copper = 400, Iron = 250 }),
        good("Dusk", { Iron = 400, EnergyCrystal = 80 }),
        good("Verdigris", { Copper = 450, MechanicalScrap = 250 }),
        good("Sunrise", { Iron = 500, Copper = 400, AncientAlloy = 12, EnergyConduit = 6 }),
    },
    {
        good("Moss", { Iron = 200, Copper = 80 }),
        good("Blossom", { Copper = 400, EnergyCrystal = 60 }),
        good("Ember", { Iron = 450, MechanicalScrap = 300 }),
        good("Frost", { Iron = 300, EnergyCrystal = 100 }),
        good("Aurora", { Copper = 500, EnergyCrystal = 120, AncientAlloy = 12, AdvancedCircuit = 3 }),
    },
    {
        good("River", { Copper = 200, MechanicalScrap = 80 }),
        good("Bone", { Iron = 500, Copper = 200 }),
        good("Storm", { Copper = 350, EnergyCrystal = 100 }),
        good("Nightshade", { MechanicalScrap = 400, Copper = 300 }),
        good("Eclipse", { Iron = 500, MechanicalScrap = 400, AncientAlloy = 16, AdvancedCircuit = 4 }),
    },
}
for _, goods in weeks do
    table.freeze(goods)
end
table.freeze(weeks)

local WeeklyGoods = {}

WeeklyGoods.weeks = weeks

-- The second mending: what he wants for one, how many you can have at once, and the share of
-- your health it gets you up with. `MendingId` is what the client asks for.
WeeklyGoods.MendingId = "Mending" :: "Mending"
WeeklyGoods.MendingCost =
    table.freeze({ Iron = 350, Copper = 250, MechanicalScrap = 150, EnergyCrystal = 40 }) :: Inventory.Cost
WeeklyGoods.MostMendings = 3
WeeklyGoods.MendingShare = 0.5

function WeeklyGoods.new(): State
    return { owned = {}, mendings = 0 }
end

-- The number of the week that a day (ExpeditionBoard.dayAt) belongs to.
function WeeklyGoods.weekOf(day: number): number
    return (day + AFTER_MONDAY) // DAYS_PER_WEEK
end

-- What he has that week.
function WeeklyGoods.inWeek(week: number): { Good }
    return weeks[week % #weeks + 1]
end

-- Seconds until the next goods, on this day of the week and at this time.
function WeeklyGoods.secondsLeft(day: number, unix: number): number
    local daysLeft = DAYS_PER_WEEK - 1 - (day + AFTER_MONDAY) % DAYS_PER_WEEK
    return daysLeft * SECONDS_PER_DAY + SECONDS_PER_DAY - unix % SECONDS_PER_DAY
end

-- This colour, if he has it that week.
function WeeklyGoods.find(week: number, colour: string): Good?
    for _, entry in WeeklyGoods.inWeek(week) do
        if entry.colour == colour then
            return entry
        end
    end
    return nil
end

function WeeklyGoods.owns(state: State, colour: ColourId): boolean
    return state.owned[colour] == true
end

-- The colours a player owns, in the order they are listed in.
function WeeklyGoods.ownedColours(state: State): { BladeColours.Colour }
    local list: { BladeColours.Colour } = {}
    for _, colour in BladeColours.all do
        if WeeklyGoods.owns(state, colour.id) then
            table.insert(list, colour)
        end
    end
    return list
end

-- The colour on their sword: the one they chose, if they own it, or nil for its own.
function WeeklyGoods.worn(state: State, choice: BladeColours.Choice?): BladeColours.Colour?
    if choice == nil or choice == "Own" then
        return nil
    end
    local id: ColourId = choice :: any
    return if WeeklyGoods.owns(state, id) then BladeColours.get(id) else nil
end

-- Pays for it out of `items`. Returns why not, or nil once it is theirs.
function WeeklyGoods.buy(state: State, items: Inventory.Items, week: number, colour: string): Refusal?
    local entry = WeeklyGoods.find(week, colour)
    if entry == nil then
        return "NotHere"
    elseif WeeklyGoods.owns(state, entry.colour) then
        return "Owned"
    elseif not Inventory.canAfford(items, entry.cost) then
        return "NotEnough"
    end
    Inventory.spend(items, entry.cost)
    state.owned[entry.colour] = true
    return nil
end

-- Pays for a mending. Returns why not, or nil once it is theirs.
function WeeklyGoods.buyMending(state: State, items: Inventory.Items): Refusal?
    if state.mendings >= WeeklyGoods.MostMendings then
        return "Full"
    elseif not Inventory.canAfford(items, WeeklyGoods.MendingCost) then
        return "NotEnough"
    end
    Inventory.spend(items, WeeklyGoods.MendingCost)
    state.mendings += 1
    return nil
end

-- Uses one up. False if they have none.
function WeeklyGoods.useMending(state: State): boolean
    if state.mendings <= 0 then
        return false
    end
    state.mendings -= 1
    return true
end

function WeeklyGoods.snapshot(state: State): State
    return { owned = table.clone(state.owned), mendings = state.mendings }
end

-- What a save holds, cleaned.
function WeeklyGoods.sanitize(raw: unknown): State
    local clean = WeeklyGoods.new()
    if type(raw) ~= "table" then
        return clean
    end
    local mendings = (raw :: { [any]: any }).mendings
    if type(mendings) == "number" and mendings == mendings then
        clean.mendings = math.clamp(math.floor(mendings), 0, WeeklyGoods.MostMendings)
    end
    local owned = (raw :: { [any]: any }).owned
    if type(owned) ~= "table" then
        return clean
    end
    for id, isOwned in owned :: { [any]: any } do
        if isOwned == true and BladeColours.isColourId(id) then
            clean.owned[id] = true
        end
    end
    return clean
end

return table.freeze(WeeklyGoods)
