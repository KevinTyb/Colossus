--!strict

--[[
    Blessings: after every room of the dungeon you choose one of three, and keep them for that
    run only (docs 20-Dungeon.md). They are what makes one run different from the last.
    Pure: tested in Lune. The server (DungeonPowers) carries them out.
]]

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
    -- What it does, in one line.
    words: string,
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

local list: { Blessing } = {
    { id = "Wave", name = "Wave", words = "Your third blow throws a wave of light", most = 2 },
    { id = "Ember", name = "Ember", words = "What you strike goes on burning", most = 3 },
    { id = "Leap", name = "Leap", words = "Your blows jump on to another machine", most = 3 },
    { id = "Burst", name = "Burst", words = "A machine that falls hurts those around it", most = 2 },
    { id = "SharpEdge", name = "Sharp Edge", words = "You hit a fifth harder", most = 3 },
    { id = "HeavyHand", name = "Heavy Hand", words = "Charged blows hit harder, reach further and throw", most = 2 },
    { id = "QuickFeet", name = "Quick Feet", words = "Your dash is ready again much sooner", most = 2 },
    { id = "CleanStep", name = "Clean Step", words = "Dashing through a blow heals you", most = 2 },
    { id = "Harvest", name = "Harvest", words = "Every machine that falls gives you health", most = 3 },
    { id = "StoneSkin", name = "Stone Skin", words = "Blows hurt you a sixth less", most = 3 },
    { id = "Thorns", name = "Thorns", words = "Whoever hits you is hurt too", most = 2 },
    { id = "NotYet", name = "Not Yet", words = "Once, the blow that would fell you doesn't", most = 1 },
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
        chargedReach = 4 * of("HeavyHand"),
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

-- "Wave, Ember II", in the order of the list.
function Blessings.written(held: Held): string
    local parts: { string } = {}
    for _, blessing in list do
        local count = Blessings.countOf(held, blessing.id)
        if count > 0 then
            table.insert(parts, blessing.name .. (if count > 1 then ` {string.rep("I", count)}` else ""))
        end
    end
    return table.concat(parts, "  ·  ")
end

return table.freeze(Blessings)
