--!strict

--[[
    The Warden's arena (M4, docs 15-Warden.md): where it is, and the storm over it. Pure:
    tested in Lune.

    Kevin's call (25 Dec 2026): the arena is at the TOP of the temple, up the spiral
    stair and through the Vault door, an open plane from the ground to the sky. There is
    no room behind that door: the Vault holds a night, the one the hand closed over the
    valley. So the field is built far away from the valley, high up, and going through
    the door takes the player there (WardenService).

    Phase 1 is dark. In phase 2 a storm breaks, and each lightning strike shows one side
    of what stands round the field. The first four show ruins and what look like towers;
    the fifth shows all of it at once: they are fingers, and the field is the palm of
    the hand. After that every fifth strike shows everything again.

    The storm is worked out from when it began (the arena's StormAt attribute, server
    time), so every player sees the same strikes at the same moment.

    The arena's own frame: the middle of the field on the ground, the Vault door at +Z,
    the fingers at -Z, the thumb at +X.
]]

local WardenArena = {}

-- The middle of the field (world), far from the valley and high above it.
WardenArena.X = 0
WardenArena.Y = 600
WardenArena.Z = -6000

-- Half the floor space a fight has, each way: unseen walls stand at its edges.
WardenArena.HalfSize = 100
-- Within this many studs of the middle a player is in the arena's night (its sky,
-- light and music). Nothing else is anywhere near.
WardenArena.Reach = 500

-- Where the player steps out of the door, and where the Warden comes down.
WardenArena.EntryZ = 90
WardenArena.WardenZ = -14

-- Which side of the field a strike lights up.
WardenArena.Sides = table.freeze({ All = 0, Hand = 1, Thumb = 2, Door = 3, Giant = 4 })

function WardenArena.contains(x: number, y: number, z: number): boolean
    local dx, dy, dz = x - WardenArena.X, y - WardenArena.Y, z - WardenArena.Z
    return dx * dx + dy * dy + dz * dz <= WardenArena.Reach * WardenArena.Reach
end

-- The seconds between strikes. Never a strobe: at least four seconds apart.
WardenArena.GapMin = 4
WardenArena.GapMax = 9
-- The first strike comes this long after the storm begins.
WardenArena.FirstStrike = 0.6
-- A flash climbs this fast, then dies away over this long.
WardenArena.FlashRise = 0.07
WardenArena.FlashFade = 1.7

export type Strike = {
    index: number,
    -- Seconds since the storm began.
    at: number,
    -- WardenArena.Sides.
    side: number,
    -- How bright: 1 is the strongest.
    power: number,
}

-- A steady pseudo-random number from 0 to 1 for a whole number.
local function roll(n: number): number
    local x = math.sin(n * 12.9898 + 4.1414) * 43758.5453
    return x - math.floor(x)
end

-- The order of the first strikes: the kneeling giant, the drowned colonnade by the
-- thumb, the statues behind the door, the "towers", then everything.
local OPENING = { 4, 2, 3, 1, 0 }

local function sideOf(index: number): number
    local opening = OPENING[index]
    if opening ~= nil then
        return opening
    end
    if index % #OPENING == 0 then
        return WardenArena.Sides.All
    end
    -- Any side but the last one lit.
    local last = sideOf(index - 1)
    local pick = math.floor(roll(index) * 3) + 1
    return if last ~= 0 and pick >= last then pick + 1 else pick
end

local function gapAfter(index: number): number
    -- The opening strikes come at an even pace, so the picture builds.
    if index < #OPENING then
        return WardenArena.GapMin + 0.6
    end
    return WardenArena.GapMin + (WardenArena.GapMax - WardenArena.GapMin) * roll(index + 100)
end

-- The strike the storm is on at `elapsed` seconds in (the latest one so far), or nil
-- before the first. `from` is an earlier answer to go on from, so a long fight never
-- counts from the start again.
function WardenArena.strikeAt(elapsed: number, from: Strike?): Strike?
    if elapsed < WardenArena.FirstStrike then
        return nil
    end
    local index, at = 1, WardenArena.FirstStrike
    if from ~= nil and from.at <= elapsed then
        index, at = from.index, from.at
    end
    while true do
        local nextAt = at + gapAfter(index)
        if nextAt > elapsed then
            break
        end
        index += 1
        at = nextAt
    end
    local side = sideOf(index)
    local power = if side == WardenArena.Sides.All then 1 else 0.7 + 0.2 * roll(index + 50)
    return { index = index, at = at, side = side, power = power }
end

-- How bright a flash is `since` seconds after its strike: 0 to 1, one climb and one
-- long fade.
function WardenArena.flash(since: number): number
    if since < 0 or since >= WardenArena.FlashRise + WardenArena.FlashFade then
        return 0
    end
    if since < WardenArena.FlashRise then
        return since / WardenArena.FlashRise
    end
    local left = 1 - (since - WardenArena.FlashRise) / WardenArena.FlashFade
    return left * left
end

-- True if a strike on `side`, the `index`th of the storm, shows a piece that stands on
-- `pieceSide` and is only ever shown from strike `fromStrike` on.
function WardenArena.shows(strike: Strike, pieceSide: number, fromStrike: number): boolean
    if strike.index < fromStrike then
        return false
    end
    return strike.side == WardenArena.Sides.All or strike.side == pieceSide
end

return table.freeze(WardenArena)
