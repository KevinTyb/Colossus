--!strict

--[[
    How Echo holds itself (M4, docs 18-Echo.md): where its head looks, when it blinks, and how
    its wings beat. Pure: tested in Lune.

    Kevin's call (26 Dec 2026): the owl can occasionally do head tilts. An owl does not turn its
    head slowly: it snaps to something, and then holds quite still. Now and then it tips its
    head right over to one side.

    Everything follows from the time and a number for each owl, so every player sees the same
    owl do the same thing without anything being sent.
]]

-- Degrees: to its left, up, and tipped over to its right.
export type Look = { yaw: number, pitch: number, roll: number }

-- It looks somewhere else this often (seconds), up to this much later, and gets there this
-- fast.
local EVERY, LATER, SNAP = 3.4, 1.7, 0.24
-- How often a new look is a tilt, or somewhere to the side. The rest is straight ahead.
local TILTS, GLANCES = 0.24, 0.44
-- It blinks about this often, and a blink is this long.
local BLINK_EVERY, BLINK = 4.1, 0.2
-- Degrees: how high its wings go in a beat, and how low, and how much of the beat goes down.
local FLAP_UP, FLAP_DOWN, DOWN_SHARE = 46, -30, 0.4

local EchoMoves = {}

-- As far as its neck goes.
EchoMoves.MostYaw = 80
EchoMoves.MostPitch = 20
EchoMoves.MostRoll = 45

-- 0 to 1, always the same for the same three numbers.
local function chance(seed: number, index: number, which: number): number
    local x = math.sin(seed * 12.9898 + index * 78.233 + which * 37.719) * 43758.5453
    return x - math.floor(x)
end

local function smooth(x: number): number
    local k = math.clamp(x, 0, 1)
    return k * k * (3 - 2 * k)
end

function EchoMoves.blend(from: Look, to: Look, k: number): Look
    return {
        yaw = from.yaw + (to.yaw - from.yaw) * k,
        pitch = from.pitch + (to.pitch - from.pitch) * k,
        roll = from.roll + (to.roll - from.roll) * k,
    }
end

-- A look its neck can really do.
function EchoMoves.within(look: Look): Look
    return {
        yaw = math.clamp(look.yaw, -EchoMoves.MostYaw, EchoMoves.MostYaw),
        pitch = math.clamp(look.pitch, -EchoMoves.MostPitch, EchoMoves.MostPitch),
        roll = math.clamp(look.roll, -EchoMoves.MostRoll, EchoMoves.MostRoll),
    }
end

-- A head tilt, to one side or the other: 24 to 32 degrees, and once in a while right over.
function EchoMoves.tilt(seed: number, index: number): Look
    local side = if chance(seed, index, 2) < 0.5 then -1 else 1
    local size = chance(seed, index, 3)
    local far = if size > 0.88 then EchoMoves.MostRoll else 24 + 9 * size
    return { yaw = side * 8 * size, pitch = -4, roll = side * far }
end

local function held(seed: number, index: number): Look
    local kind = chance(seed, index, 1)
    if kind < TILTS then
        return EchoMoves.tilt(seed, index)
    end
    local side = if chance(seed, index, 2) < 0.5 then -1 else 1
    local size = chance(seed, index, 3)
    local pitch = 14 * (chance(seed, index, 4) - 0.5)
    if kind < TILTS + GLANCES then
        return { yaw = side * (16 + 50 * size), pitch = pitch, roll = side * 3 }
    end
    return { yaw = side * 7 * size, pitch = pitch * 0.5, roll = 0 }
end

-- Where it looks when nothing asks for its attention.
function EchoMoves.idle(clock: number, seed: number): Look
    local index = math.floor(clock / EVERY)
    local since = clock - index * EVERY - LATER * chance(seed, index, 5)
    return EchoMoves.blend(held(seed, index - 1), held(seed, index), smooth(since / SNAP))
end

-- How far its eyes are open (0 to 1).
function EchoMoves.blink(clock: number, seed: number): number
    local index = math.floor(clock / BLINK_EVERY)
    local since = clock - index * BLINK_EVERY - 2.6 * chance(seed, index, 6)
    -- Now and then it blinks twice.
    if chance(seed, index, 7) < 0.3 and since > BLINK * 1.4 then
        since -= BLINK * 1.4
    end
    if since < 0 or since > BLINK then
        return 1
    end
    return math.abs(since / BLINK * 2 - 1)
end

-- Which way to look at something from its own neck: `x` to its right, `y` up, `z` behind it.
function EchoMoves.at(x: number, y: number, z: number): Look
    local flat = math.sqrt(x * x + z * z)
    return EchoMoves.within({
        yaw = math.deg(math.atan2(-x, -z)),
        pitch = math.deg(math.atan2(y, flat)),
        roll = 0,
    })
end

-- Where its wings are in a beat (degrees, up is more). `beats` counts whole beats; the way
-- down is the quick one.
function EchoMoves.flap(beats: number): number
    local share = beats - math.floor(beats)
    local k = if share < DOWN_SHARE
        then smooth(share / DOWN_SHARE)
        else 1 - smooth((share - DOWN_SHARE) / (1 - DOWN_SHARE))
    return FLAP_UP + (FLAP_DOWN - FLAP_UP) * k
end

return table.freeze(EchoMoves)
