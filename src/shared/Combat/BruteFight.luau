--!strict

--[[
    What the big bosses of the dungeon have in common (docs 20-Dungeon.md, step 8): the kinds of
    blow they have, and where and when each of them hits. Their numbers are in a table of their
    own (Config/KingFight); the server (Boss/Brute) lands the blows by these rules, and the
    screens draw them by the same ones, so what you see is what hits you.
    Pure: tested in Lune.
]]

local Bosses = require("../Config/Bosses")

-- How the server lands each kind:
--   Sweep   something heavy swung round in front of it: it hits as it passes you
--   Thrust  something long straight ahead: whoever is on the line
--   Slam    down on a spot in front of it, which is marked a moment before
--   Slide   straight ahead over the floor: whoever is in the way
--   Leap    off the floor and down on you, on a mark
--   Call    nothing hits: it calls for help
export type Kind = "Sweep" | "Thrust" | "Slam" | "Slide" | "Leap" | "Call"

-- One step of an attack, as Bosses.AttackStep has it, says when and how hard. This says how:
export type Step = {
    kind: Kind,
    -- Sweep: from which side to which (degrees, 0 straight ahead, its right more than 0).
    from: number?,
    to: number?,
    -- Slam: where it comes down (studs in front of it, and to its right).
    ahead: number?,
    side: number?,
}

export type Fight = {
    -- What the screens know it by (the model's EnemyType).
    kind: string,
    -- The scale it has in Dungeon.bosses, how tall it is then, and how wide (studs).
    scale: number,
    tall: number,
    wide: number,
    -- What the damage of its steps is measured against.
    damage: number,
    steps: { [string]: { Step } },
    brain: Bosses.BrainDefinition,
    -- Begins only when it is told to.
    call: Bosses.Attack?,
    -- One of two: which attack of its own answers one of the other's.
    answers: { [string]: string }?,
    -- And the share of its time it takes for everything once the other one has fallen.
    alonePace: number?,
    -- It takes this share of a blow from the front (so many degrees to each side), unless a charged
    -- one has knocked its shield aside for so many seconds.
    guards: { takes: number, wide: number, openFor: number }?,
    -- It has legs: it can go sideways and backwards. (nil: only the way it faces.)
    strides: boolean?,
    -- How near it comes by itself, and with a blow (studs).
    stops: number,
    -- How quickly it turns (radians a second): on the move, drawing back, once it has
    -- committed itself.
    turns: number,
    turnsBack: number,
    turnsLate: number,
    -- How high a leap goes.
    high: number,
    -- It stays for so many seconds once it has fallen.
    stays: number,
}

local BruteFight = {}

-- How far into its blow (0 to 1) a slam comes down, and a leap.
BruteFight.SlamLands, BruteFight.LeapLands = 0.6, 0.94
-- The spot of a slam or a leap is fixed, and marked, this long before the blow begins (seconds),
-- or half way through a shorter tell.
BruteFight.MarkedBefore = 0.45

function BruteFight.stepOf(fight: Fight, id: string, index: number): Step?
    local steps: { Step }? = fight.steps[id]
    return if steps ~= nil then steps[index] else nil
end

function BruteFight.attackOf(fight: Fight, id: string): Bosses.Attack?
    for _, attack in fight.brain.phases[1].attacks do
        if attack.id == id then
            return attack
        end
    end
    local call = fight.call
    return if call ~= nil and call.id == id then call else nil
end

-- How long before the blow begins its spot is fixed, for a tell of so many seconds.
function BruteFight.markedBefore(tell: number): number
    return math.min(BruteFight.MarkedBefore, tell / 2)
end

-- Something heavy starts slowly and is slow to stop: how far round it is at `k` (0 to 1).
function BruteFight.swung(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

-- Where the middle of a sweep is at `k` (degrees).
function BruteFight.sweepAt(step: Step, k: number): number
    local from, to = step.from or 0, step.to or 0
    return from + (to - from) * BruteFight.swung(k)
end

--[[
    True if a sweep passes over `angle` on its way from `from` to `to` (degrees). It may go all the
    way round, so the two can be more than a turn apart.
]]
function BruteFight.passes(from: number, to: number, angle: number): boolean
    local least, most = math.min(from, to), math.max(from, to)
    return angle + math.ceil((least - angle) / 360) * 360 <= most
end

-- When it lands (0 to 1 of the blow), for a blow that comes down.
function BruteFight.landsAt(kind: Kind): number?
    return if kind == "Slam" then BruteFight.SlamLands elseif kind == "Leap" then BruteFight.LeapLands else nil
end

-- How high it is `k` (0 to 1) of the way through a leap that goes up `high`.
function BruteFight.heightAt(high: number, k: number): number
    local x = math.clamp(k / BruteFight.LeapLands, 0, 1)
    return 4 * high * x * (1 - x)
end

return table.freeze(BruteFight)
