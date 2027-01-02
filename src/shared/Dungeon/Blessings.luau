--!strict

--[[
    Blessings: after every room of the dungeon you choose one of three, and keep them for that
    run only (docs 20-Dungeon.md). They are what makes one run different from the last.
    Pure: tested in Lune. The server (DungeonPowers) carries them out.
]]

local CombatConfig = require("../Config/CombatConfig")

export type BlessingId =
    "Wave"
    | "Ember"
    | "Leap"
    | "Burst"
    | "SharpEdge"
    | "HeavyHand"
    | "QuickFeet"
    | "CleanStep"
    | "Harvest"
    | "StoneSkin"
    | "Thorns"
    | "NotYet"

export type Blessing = {
    id: BlessingId,
    name: string,
    -- Its own colour, wherever you meet it: its stone, its name, and what it does in a fight. (No
    -- teal, which is the old light, and no magenta, which is the Warden's.)
    colorHex: string,
    -- It can be taken this many times; each time it gets stronger.
    most: number,
}

-- How many times you have taken each.
export type Held = { [BlessingId]: number }

-- What all of them together do. Shares are of the usual amount.
export type Powers = {
    -- Every blow, and a charged one on top of that.
    damage: number,
    charged: number,
    -- How much further a charged blow reaches (studs), and whether it throws small ones back.
    chargedReach: number,
    -- What blows do to you.
    hurt: number,
    -- How soon your dash is ready again.
    dashWait: number,
    -- Health: for dashing through a blow, and for every machine that falls.
    dodgeHeals: number,
    fallHeals: number,
    -- Shares of the blow: the wave after the third one, what jumps on, what thorns give back.
    wave: number,
    leap: number,
    -- To so many more.
    leaps: number,
    thorns: number,
    -- What burns, a second, as a share of the blow.
    ember: number,
    -- What a falling machine does to those round it, as a share of its own full health.
    burst: number,
    -- The blows that would fell you and don't.
    lives: number,
}

local Blessings = {}

Blessings.Choices = 3
-- How near you must stand to one to take it (studs).
Blessings.Reach = 9
-- How far the wave runs and how wide it is, how far a blow jumps, how far a burst reaches (studs).
Blessings.WaveReach, Blessings.WaveWide = 34, 9
Blessings.LeapReach = 18
Blessings.BurstReach = 12
-- What burns goes on for this long, and hurts this often (seconds).
Blessings.EmberSeconds, Blessings.EmberEvery = 3, 0.5
-- "Not yet" leaves you with this share of your health, and nothing hurts you for this long.
Blessings.LifeShare, Blessings.LifeSeconds = 0.35, 2
-- How far a charged blow reaches without any (studs).
local CHARGED_REACH = CombatConfig.StrikeRange + CombatConfig.ChargeRangeBonus

local list: { Blessing } = {
    { id = "Wave", name = "Wave", colorHex = "#5AA9FF", most = 2 },
    { id = "Ember", name = "Ember", colorHex = "#FF7A2A", most = 3 },
    { id = "Leap", name = "Leap", colorHex = "#FFE94F", most = 3 },
    { id = "Burst", name = "Burst", colorHex = "#F52619", most = 2 },
    { id = "SharpEdge", name = "Sharp Edge", colorHex = "#F5F7FF", most = 3 },
    { id = "HeavyHand", name = "Heavy Hand", colorHex = "#A8703A", most = 2 },
    { id = "QuickFeet", name = "Quick Feet", colorHex = "#B4F03C", most = 2 },
    { id = "CleanStep", name = "Clean Step", colorHex = "#6A4DFF", most = 2 },
    { id = "Harvest", name = "Harvest", colorHex = "#3FC457", most = 3 },
    { id = "StoneSkin", name = "Stone Skin", colorHex = "#8D9AAE", most = 3 },
    { id = "Thorns", name = "Thorns", colorHex = "#B65CF0", most = 2 },
    { id = "NotYet", name = "Not Yet", colorHex = "#FFB4CE", most = 1 },
}
for _, blessing in list do
    table.freeze(blessing)
end
Blessings.list = table.freeze(list)

local byId: { [string]: Blessing } = {}
for _, blessing in list do
    byId[blessing.id] = blessing
end

function Blessings.get(id: BlessingId): Blessing
    return byId[id]
end

function Blessings.isBlessing(id: unknown): boolean
    return type(id) == "string" and byId[id] ~= nil
end

function Blessings.countOf(held: Held, id: BlessingId): number
    return held[id] or 0
end

--[[
    Three to choose from, all different, and none you can't take any more. (Fewer once almost
    all are taken.) `roll` gives numbers in [0, 1).
]]
function Blessings.offer(held: Held, roll: () -> number): { BlessingId }
    local open: { BlessingId } = {}
    for _, blessing in list do
        if Blessings.countOf(held, blessing.id) < blessing.most then
            table.insert(open, blessing.id)
        end
    end
    local offered: { BlessingId } = {}
    while #offered < Blessings.Choices and #open > 0 do
        local at = math.min(math.floor(roll() * #open) + 1, #open)
        local id = table.remove(open, at)
        if id ~= nil then
            table.insert(offered, id)
        end
    end
    return offered
end

-- Takes one more of it. False if that is not possible any more.
function Blessings.take(held: Held, id: BlessingId): boolean
    local count = Blessings.countOf(held, id)
    if count >= Blessings.get(id).most then
        return false
    end
    held[id] = count + 1
    return true
end

function Blessings.powers(held: Held): Powers
    local function of(id: BlessingId): number
        return Blessings.countOf(held, id)
    end
    return {
        damage = 1 + 0.2 * of("SharpEdge"),
        charged = 1 + 0.25 * of("HeavyHand"),
        chargedReach = CHARGED_REACH * 0.25 * of("HeavyHand"),
        hurt = 0.84 ^ of("StoneSkin"),
        dashWait = 0.5 ^ of("QuickFeet"),
        dodgeHeals = 7 * of("CleanStep"),
        fallHeals = 2.5 * of("Harvest"),
        wave = if of("Wave") > 0 then 0.35 + 0.35 * of("Wave") else 0,
        leap = if of("Leap") > 0 then 0.45 else 0,
        leaps = of("Leap"),
        thorns = 0.6 * of("Thorns"),
        ember = 0.12 * of("Ember"),
        burst = 0.15 * of("Burst"),
        lives = of("NotYet"),
    }
end

local function percent(share: number): string
    -- (One place behind the point, if there is anything there.)
    return `{math.round(share * 1000) / 10}%`
end

-- What it does once you have taken it so many times, all of them together, in one short line.
function Blessings.words(id: BlessingId, count: number): string
    local powers = Blessings.powers({ [id] = count } :: any)
    -- (Health is counted in hundredths of all you have.)
    local full = CombatConfig.PlayerMaxHealth
    if id == "Wave" then
        return `Your third blow throws a wave: {percent(powers.wave)} damage`
    elseif id == "Ember" then
        return `What you strike burns: +{percent(powers.ember * Blessings.EmberSeconds)} damage`
    elseif id == "Leap" then
        local others = if powers.leaps == 1 then "1 more machine" else `{powers.leaps} more machines`
        return `Your blows jump to {others}: {percent(powers.leap)} damage`
    elseif id == "Burst" then
        return `A falling machine deals {percent(powers.burst)} of its health around it`
    elseif id == "SharpEdge" then
        return `+{percent(powers.damage - 1)} damage`
    elseif id == "HeavyHand" then
        local more = percent(powers.charged - 1)
        return `Charged blows: +{more} damage, +{percent(powers.chargedReach / CHARGED_REACH)} reach`
    elseif id == "QuickFeet" then
        return `Your dash is ready {percent(1 - powers.dashWait)} sooner`
    elseif id == "CleanStep" then
        return `Dashing through a blow: +{percent(powers.dodgeHeals / full)} health`
    elseif id == "Harvest" then
        return `Every machine that falls: +{percent(powers.fallHeals / full)} health`
    elseif id == "StoneSkin" then
        return `-{math.round((1 - powers.hurt) * 100)}% damage taken`
    elseif id == "Thorns" then
        return `{percent(powers.thorns)} of the damage you take goes back`
    end
    return `The first blow that would fell you leaves you {percent(Blessings.LifeShare)} health`
end

-- "Ember II": what it is called once you have it so many times.
function Blessings.called(id: BlessingId, count: number): string
    local name = Blessings.get(id).name
    return if count > 1 then `{name} {string.rep("I", count)}` else name
end

-- Those you have, in the order of the list.
function Blessings.taken(held: Held): { BlessingId }
    local ids: { BlessingId } = {}
    for _, blessing in list do
        if Blessings.countOf(held, blessing.id) > 0 then
            table.insert(ids, blessing.id)
        end
    end
    return ids
end

return table.freeze(Blessings)
