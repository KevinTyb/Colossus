--!strict

--[[
    How the swordswoman looks at each moment of each attack (Config/DuelFight). Pure numbers:
    the client (DuelistPose) works out her arms and legs from them, and the server uses the same
    swing to know when the blade passes over somebody, so what you see is what hits you.

    Angles are in degrees, everything else in studs, in her own frame and for a body nine studs
    tall: yaw 0 is straight ahead and 90 is to her right; pitch 90 is straight up.
]]

export type Key = {
    -- Her hips: up or down from where they are when she stands, and forward.
    lift: number,
    ahead: number,
    -- All of her turned round, to the left. A whole turn is 360.
    spin: number,
    -- Her chest: bent forward, turned to her right, leaning to her right; her head bowed.
    lean: number,
    twist: number,
    sway: number,
    bow: number,
    -- Her sword hand: the way from her, how far out, how high.
    gripYaw: number,
    gripOut: number,
    gripUp: number,
    -- Which way the sword points.
    yaw: number,
    pitch: number,
    -- Her other hand.
    leftYaw: number,
    leftOut: number,
    leftUp: number,
    -- Her feet: how far the right one is behind the left (less than 0: in front), and how far
    -- both are drawn up under her (0 to 1).
    stride: number,
    tuck: number,
}

export type Stage = "Tell" | "Strike" | "Recover"
export type StepShape = { wind: Key, hit: Key }

local DuelMoves = {}

local READY: Key = table.freeze({
    lift = -0.25,
    ahead = 0,
    spin = 0,
    lean = 6,
    twist = 24,
    sway = 0,
    bow = 6,
    gripYaw = 72,
    gripOut = 2,
    gripUp = 4.5,
    yaw = 146,
    pitch = -16,
    leftYaw = -42,
    leftOut = 1.7,
    leftUp = 4.6,
    stride = 1.5,
    tuck = 0,
})
DuelMoves.Ready = READY

local function key(changes: { [string]: number }): Key
    local made: any = table.clone(READY)
    for name, value in changes do
        assert(made[name] ~= nil, name)
        made[name] = value
    end
    return table.freeze(made) :: Key
end

-- Drawn back over her right shoulder, and cut through to her left; and the way back.
local FROM_RIGHT = key({
    lift = -0.7,
    lean = 4,
    twist = 58,
    gripYaw = 104,
    gripOut = 2.7,
    gripUp = 7.1,
    yaw = 142,
    pitch = 22,
    leftYaw = -20,
    leftOut = 2.4,
    leftUp = 6.2,
    stride = 2.5,
})
local TO_LEFT = key({
    lift = -1.2,
    ahead = 0.6,
    lean = 18,
    twist = -46,
    sway = -6,
    gripYaw = -52,
    gripOut = 2.7,
    gripUp = 5,
    yaw = -118,
    pitch = -8,
    leftYaw = -110,
    leftOut = 2.2,
    leftUp = 4.4,
    stride = -3.4,
})
-- Wound up low on her left side, with her back half turned to you.
local HELD_LOW = key({
    lift = -1.4,
    lean = 20,
    twist = -74,
    sway = -8,
    bow = -4,
    gripYaw = -70,
    gripOut = 2.1,
    gripUp = 4.6,
    yaw = -158,
    pitch = -10,
    leftYaw = -64,
    leftOut = 1.8,
    leftUp = 4.6,
    stride = -2.9,
})
local FROM_LEFT = key({
    lift = -0.8,
    ahead = 0.3,
    lean = 8,
    twist = -58,
    gripYaw = -58,
    gripOut = 2.4,
    gripUp = 6.7,
    yaw = -146,
    pitch = 16,
    leftYaw = -80,
    leftOut = 2,
    leftUp = 4.2,
    stride = -2.4,
})
local TO_RIGHT = key({
    lift = -1.1,
    ahead = 0.6,
    lean = 16,
    twist = 48,
    sway = 6,
    gripYaw = 84,
    gripOut = 3,
    gripUp = 5.2,
    yaw = 118,
    pitch = -6,
    leftYaw = -28,
    leftOut = 2.6,
    leftUp = 5.6,
    stride = 3.2,
})
-- Drawn back level at her side, the point at you, and out to the end of her arm.
local AIMED = key({
    lift = -1.2,
    lean = 6,
    twist = 62,
    bow = 2,
    gripYaw = 118,
    gripOut = 2,
    gripUp = 6.5,
    yaw = 2,
    pitch = -1,
    leftYaw = 4,
    leftOut = 2.9,
    leftUp = 6.6,
    stride = 3.2,
})
local RUN_THROUGH = key({
    lift = -1.6,
    ahead = 1,
    lean = 26,
    twist = -30,
    bow = -8,
    gripYaw = 6,
    gripOut = 3.3,
    gripUp = 6.2,
    yaw = 0,
    pitch = 0,
    leftYaw = -142,
    leftOut = 2.8,
    leftUp = 6.4,
    stride = -4.4,
})
-- Down on one heel, and up with the blade over her.
local CROUCHED = key({
    lift = -1.7,
    lean = 26,
    twist = 34,
    gripYaw = 96,
    gripOut = 2.2,
    gripUp = 3.9,
    yaw = 150,
    pitch = -4,
    leftYaw = -30,
    leftOut = 2.2,
    leftUp = 3.6,
    stride = 1.6,
})
local RISEN = key({
    lift = 0.3,
    lean = -10,
    twist = 22,
    bow = 16,
    gripYaw = 40,
    gripOut = 1.5,
    gripUp = 9.2,
    yaw = 168,
    pitch = 34,
    leftYaw = -36,
    leftOut = 2.7,
    leftUp = 7.4,
    stride = 0.8,
    tuck = 0.45,
})
local OVERHEAD = key({
    lift = 0.3,
    lean = -16,
    twist = 14,
    bow = 24,
    gripYaw = 16,
    gripOut = 1.2,
    gripUp = 9.6,
    yaw = 180,
    pitch = 42,
    leftYaw = -14,
    leftOut = 2.4,
    leftUp = 8,
    stride = 0.6,
    tuck = 0.7,
})
local STRUCK_DOWN = key({
    lift = -2,
    ahead = 0.8,
    lean = 38,
    twist = -8,
    bow = 4,
    gripYaw = 4,
    gripOut = 3,
    gripUp = 4.4,
    yaw = 0,
    pitch = -24,
    leftYaw = -120,
    leftOut = 2.7,
    leftUp = 5.6,
    stride = -3.8,
})
local SPRUNG_BACK = key({
    lift = -0.4,
    ahead = -0.5,
    lean = -12,
    twist = 40,
    gripYaw = 60,
    gripOut = 2.4,
    gripUp = 6.2,
    yaw = -30,
    pitch = 30,
    leftYaw = -60,
    leftOut = 2.6,
    leftUp = 5.8,
    stride = -1.4,
    tuck = 0.25,
})
-- Up on her toes in the air, the sword straight up beside her face.
local POISED = key({
    lift = 0.4,
    lean = -4,
    twist = 12,
    bow = 10,
    gripYaw = 34,
    gripOut = 1.6,
    gripUp = 7.6,
    yaw = 0,
    pitch = 86,
    leftYaw = -88,
    leftOut = 2.9,
    leftUp = 6.4,
    stride = 0.5,
    tuck = 0.35,
})

-- She has been beaten: the point of her sword goes down to the floor, her hand to her heart.
local STILL = key({
    lift = -0.1,
    lean = 4,
    twist = 10,
    bow = 30,
    gripYaw = 64,
    gripOut = 1.5,
    gripUp = 4.4,
    yaw = 34,
    pitch = -28,
    leftYaw = 4,
    leftOut = 1,
    leftUp = 6.2,
    stride = 0.5,
})
DuelMoves.Still = STILL

local function turned(from: Key, spin: number): Key
    local made = table.clone(from)
    made.spin = spin
    return table.freeze(made)
end

-- The same on her toes, her feet close together: for going all the way round.
local function whirling(from: Key, spin: number): Key
    local made = table.clone(from)
    made.spin = spin
    made.stride = 1.2
    made.lift = -0.3
    return table.freeze(made)
end

local shapes: { [string]: { StepShape } } = {
    Flow = {
        { wind = FROM_RIGHT, hit = TO_LEFT },
        { wind = FROM_LEFT, hit = TO_RIGHT },
        -- All the way round on her heel, the blade held out to her right.
        { wind = whirling(TO_RIGHT, 40), hit = whirling(TO_RIGHT, 400) },
    },
    Late = {
        { wind = HELD_LOW, hit = TO_RIGHT },
    },
    Reach = {
        { wind = AIMED, hit = RUN_THROUGH },
        { wind = FROM_LEFT, hit = TO_RIGHT },
    },
    Drop = {
        { wind = CROUCHED, hit = RISEN },
        { wind = OVERHEAD, hit = STRUCK_DOWN },
    },
    Answer = {
        { wind = CROUCHED, hit = SPRUNG_BACK },
        { wind = AIMED, hit = RUN_THROUGH },
    },
    Dance = {
        { wind = CROUCHED, hit = POISED },
        { wind = POISED, hit = whirling(TO_RIGHT, 720) },
        { wind = POISED, hit = whirling(TO_LEFT, -720) },
        { wind = POISED, hit = whirling(TO_RIGHT, 1080) },
    },
}
DuelMoves.shapes = shapes

-- A flurry: the blade goes round with her, and up and down as it does (degrees), so many times
-- in a storm of cuts.
local WEAVES, WEAVE_PITCH, WEAVE_LEAN = 5, 38, 14

local function smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

function DuelMoves.mix(a: Key, b: Key, k: number): Key
    local made: any = {}
    local from, to = a :: any, b :: any
    for name, value in from do
        made[name] = value + (to[name] - value) * k
    end
    return made :: Key
end

-- How far through its swing the blade is, `k` (0 to 1) through the blow: it gathers speed, and
-- is past before it slows.
function DuelMoves.swing(k: number): number
    local x = math.clamp(k, 0, 1)
    return 1 - (1 - x ^ 1.3) ^ 1.7
end

local function unwound(at: Key): Key
    -- (A whole turn later she faces the same way: no need to turn back.)
    return if math.abs(at.spin) >= 180 then turned(at, at.spin - math.round(at.spin / 360) * 360) else at
end

-- Which way the blade is from her (degrees: 0 straight ahead, 90 to her right). It counts on
-- through a whole turn.
function DuelMoves.blade(at: Key): number
    return at.yaw - at.spin
end

-- Her shape `k` (0 to 1) of the way through a stage of a step. `isFlurry`: a storm of cuts.
function DuelMoves.at(move: string, step: number, stage: Stage, k: number, isFlurry: boolean?): Key
    local steps: { StepShape }? = shapes[move]
    if steps == nil or step < 1 or step > #steps then
        return READY
    end
    local shape = steps[step]
    if stage == "Tell" then
        local from = if step > 1 then unwound(steps[step - 1].hit) else READY
        -- Drawn back early, then held, still drawing a little: the breath before the blow.
        return DuelMoves.mix(from, shape.wind, 0.92 * smooth(k / 0.62) + 0.08 * k)
    elseif stage == "Strike" then
        if isFlurry then
            local made = DuelMoves.mix(shape.wind, shape.hit, smooth(k / 0.12))
            local wave = math.sin(k * math.pi * 2 * WEAVES)
            made.spin = shape.hit.spin * k
            made.pitch += wave * WEAVE_PITCH * math.min(1, (1 - k) * 6)
            made.sway += wave * WEAVE_LEAN
            made.lift += math.abs(wave) * 0.5
            return made
        end
        return DuelMoves.mix(shape.wind, shape.hit, DuelMoves.swing(k))
    end
    return DuelMoves.mix(unwound(shape.hit), READY, smooth((k - 0.3) / 0.7))
end

return table.freeze(DuelMoves)
