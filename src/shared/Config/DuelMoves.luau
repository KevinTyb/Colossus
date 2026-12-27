--!strict

--[[
    How the swordswoman looks at each moment of each attack (Config/DuelFight). Pure numbers:
    the client (DuelistPose) works out her arms and legs from them, and the server uses the same
    swing to know when the blade passes over somebody, so what you see is what hits you.

    Angles are in degrees, everything else in studs, in her own frame and for a body nine studs
    tall: yaw 0 is straight ahead and 90 is to her right; pitch 90 is straight up, and more than
    that leans back over her head.

    She moves like water: a blow runs through her from her hips out to the point of the sword, and
    what it leaves her with carries her on into the next one.
]]

local DuelFight = require("./DuelFight")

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
    -- Her sword arm: 0 bends as it has to, 1 is straight out from her shoulder, past that hand.
    straight: number,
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
    -- One foot passing the other over the floor: the right one more than 0, the left one less.
    pass: number,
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
    straight = 0,
    yaw = 146,
    pitch = -16,
    leftYaw = -42,
    leftOut = 1.7,
    leftUp = 4.6,
    stride = 1.5,
    tuck = 0,
    pass = 0,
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

-- Drawn back high behind her right shoulder, and down through to her left.
local FROM_RIGHT = key({
    lift = -0.6,
    lean = 0,
    twist = 64,
    sway = 6,
    gripYaw = 112,
    gripOut = 2.9,
    gripUp = 7.8,
    straight = 0.6,
    yaw = 150,
    pitch = 30,
    leftYaw = -8,
    leftOut = 2.7,
    leftUp = 6.4,
    stride = 2.7,
})
local TO_LEFT = key({
    lift = -1.35,
    ahead = 0.7,
    lean = 20,
    twist = -64,
    sway = -8,
    gripYaw = -50,
    gripOut = 3,
    gripUp = 4.6,
    straight = 1,
    yaw = -114,
    pitch = -12,
    leftYaw = -138,
    leftOut = 2.9,
    leftUp = 6.6,
    stride = -3.6,
})
-- Wound up low on her left side, with her back half turned to you.
local HELD_LOW = key({
    lift = -1.5,
    lean = 20,
    twist = -78,
    sway = -8,
    bow = -4,
    gripYaw = -70,
    gripOut = 2.1,
    gripUp = 4.6,
    yaw = -160,
    pitch = -12,
    leftYaw = -64,
    leftOut = 1.8,
    leftUp = 4.6,
    stride = -3,
})
-- Gathered low on her left, and up and out to her right, wide open.
local FROM_LEFT = key({
    lift = -1.25,
    ahead = 0.3,
    lean = 18,
    twist = -70,
    sway = -8,
    gripYaw = -64,
    gripOut = 2.5,
    gripUp = 4.5,
    straight = 0.3,
    yaw = -152,
    pitch = -14,
    leftYaw = -96,
    leftOut = 2.3,
    leftUp = 5,
    stride = -2.8,
})
local TO_RIGHT = key({
    lift = -0.6,
    ahead = 0.6,
    lean = 2,
    twist = 58,
    sway = 8,
    gripYaw = 86,
    gripOut = 3.1,
    gripUp = 7.2,
    straight = 1,
    yaw = 122,
    pitch = 16,
    leftYaw = -34,
    leftOut = 2.9,
    leftUp = 5.6,
    stride = 3.4,
})
-- Coiled down to her right, one arm wound across her, before she lets it all go round.
local COILED = key({
    lift = -1.15,
    lean = 14,
    twist = 46,
    sway = 6,
    gripYaw = 116,
    gripOut = 3,
    gripUp = 5.6,
    straight = 0.8,
    yaw = 146,
    pitch = -14,
    leftYaw = 34,
    leftOut = 2,
    leftUp = 6.2,
    stride = 2.6,
})
-- Turning on her toes with both arms wide, the blade trailing a little behind her hand: to her
-- left, and to her right.
local WHEEL_LEFT = key({
    lift = -0.3,
    lean = 6,
    twist = 14,
    gripYaw = 90,
    gripOut = 3.2,
    gripUp = 6.2,
    straight = 1,
    yaw = 116,
    pitch = -8,
    leftYaw = -92,
    leftOut = 4.2,
    leftUp = 6.9,
    stride = 1.2,
})
local WHEEL_RIGHT = key({
    lift = -0.3,
    lean = 6,
    twist = -14,
    gripYaw = 86,
    gripOut = 3.2,
    gripUp = 6.6,
    straight = 1,
    yaw = 58,
    pitch = -8,
    leftYaw = -92,
    leftOut = 4.2,
    leftUp = 6,
    stride = 1.2,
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
    lift = -1.7,
    ahead = 1.1,
    lean = 24,
    twist = -40,
    bow = -8,
    gripYaw = 4,
    gripOut = 4,
    gripUp = 6.4,
    straight = 1,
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
    gripUp = 9.4,
    straight = 0.8,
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
    gripYaw = 20,
    gripOut = 1,
    gripUp = 10,
    straight = 0.7,
    yaw = 0,
    pitch = 140,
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
    gripYaw = 6,
    gripOut = 3.2,
    gripUp = 4.3,
    straight = 1,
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

local shapes: { [string]: { StepShape } } = {
    Flow = {
        { wind = FROM_RIGHT, hit = TO_LEFT },
        { wind = FROM_LEFT, hit = TO_RIGHT },
        -- All the way round on her heel.
        { wind = turned(COILED, -50), hit = turned(WHEEL_LEFT, 345) },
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
        { wind = POISED, hit = turned(WHEEL_LEFT, 720) },
        { wind = POISED, hit = turned(WHEEL_RIGHT, -720) },
        { wind = POISED, hit = turned(WHEEL_LEFT, 1080) },
    },
}
DuelMoves.shapes = shapes

-- What a blow moves, from the middle of her outwards. (Everything else is her body.)
local SWORD_HAND = { gripYaw = true, gripOut = true, gripUp = true }
local BLADE = { yaw = true, pitch = true }
local OTHER_HAND = { leftYaw = true, leftOut = true, leftUp = true }

-- How much of a blow's speed is left at its end, for her hand and for the blade and a turn of all
-- of her; and how long it carries her on (seconds).
local HAND_KEEPS, BLADE_KEEPS, CARRIES = 0.3, 0.35, 0.09
local HAND_LATE, BLADE_LATE, SPIN_LATE = 1.15, 1.7, 1.3
-- She sinks into a cut and its blade dips with her; between two blows she draws a breath.
local SINKS, DIPS, BREATHES = 0.55, 9, 0.3
-- A wind-up that takes the blade this far round (degrees) goes over her head: up by this much.
local FAR_ROUND, OVER_PITCH, OVER_UP = 200, 58, 1.8
-- In a storm of cuts she and the blade rise and fall like a wave: how many waves for each turn.
local WAVES, WAVE_PITCH, WAVE_LEAN, WAVE_HAND = 0.75, 30, 13, 1.7
-- Such a turn gets going over this share of it.
local GETS_GOING = 0.06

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

-- How far through its way something is `k` (0 to 1) through the blow. `late`: it begins slowly
-- and catches up. `keeps`: this share of its speed is left when the blow is over.
local function through(k: number, late: number, keeps: number): number
    local x = math.clamp(k, 0, 1) ^ late
    return (1 - keeps) * (1 - (1 - x) ^ 1.9) + keeps * x
end

local function steady(k: number): number
    local function run(x: number): number
        return x - GETS_GOING * (1 - math.exp(-x / GETS_GOING))
    end
    return run(math.clamp(k, 0, 1)) / run(1)
end

--[[
    The same shape, with the way of the sword said the way `like` says it: straight ahead and
    pitched up 140 is the same as behind her and pitched up 40, but only from the first can it be
    brought down over her head.
]]
function DuelMoves.said(at: Key, like: Key): Key
    local yaw, pitch = at.yaw + 180, 180 - at.pitch
    yaw += math.round((like.yaw - yaw) / 360) * 360
    local asItIs = math.abs(at.yaw - like.yaw) + math.abs(at.pitch - like.pitch)
    if math.abs(yaw - like.yaw) + math.abs(pitch - like.pitch) >= asItIs then
        return at
    end
    local made = table.clone(at)
    made.yaw, made.pitch = yaw, pitch
    return made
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

local function secondsOf(move: string, step: number, stage: Stage): number
    for _, one in DuelFight.brain.phases[1].attacks do
        if one.id == move then
            local at = one.steps[step]
            return if stage == "Tell" then at.tell elseif stage == "Strike" then at.active else one.recover
        end
    end
    return 1
end

-- Which foot passes the other on the way between two shapes, and how high it comes, at its most.
local function passing(from: Key, to: Key): number
    return math.clamp((from.stride - to.stride) / 6, -1, 1) * (1 - math.max(from.tuck, to.tuck))
end

-- What the blow of `step` left her with: it runs out in her over the stage after it, `k` (0 to 1)
-- of the way through that and `since` seconds in.
local function carried(made: any, move: string, step: number, shape: StepShape, since: number, k: number)
    local kind = DuelFight.kindOf(move, step)
    local wind, hit = shape.wind :: any, shape.hit :: any
    local run = since * math.exp(-since / CARRIES) * (1 - smooth(k)) / secondsOf(move, step, "Strike")
    for name, value in wind do
        local keeps = 0
        if name == "spin" then
            keeps = if kind == "Flurry" then 1 else BLADE_KEEPS * SPIN_LATE
        elseif kind ~= "Cut" then
            continue
        elseif SWORD_HAND[name] then
            keeps = HAND_KEEPS * HAND_LATE
        elseif BLADE[name] then
            keeps = BLADE_KEEPS * BLADE_LATE
        end
        made[name] += (hit[name] - value) * keeps * run
    end
end

local function windUp(from: Key, to: Key, k: number): any
    -- Drawn back early, then held, still drawing a little: the breath before the blow.
    local way = smooth(k / 0.62)
    local made = DuelMoves.mix(from, to, 0.92 * way + 0.08 * k) :: any
    local hump = math.sin(way * math.pi)
    made.pass = passing(from, to) * hump
    made.lift += BREATHES * hump
    if math.abs(to.yaw - from.yaw) > FAR_ROUND then
        made.pitch += OVER_PITCH * hump
        made.gripUp += OVER_UP * hump
    end
    return made
end

local function storm(shape: StepShape, k: number): any
    local made = DuelMoves.mix(shape.wind, shape.hit, smooth(k / 0.14)) :: any
    made.spin = shape.hit.spin * steady(k)
    local wave = math.sin(steady(k) * math.abs(shape.hit.spin) / 360 * WAVES * math.pi * 2)
    -- (It dies down again before the end.)
    wave *= math.min(1, (1 - k) * 5)
    made.pitch += wave * WAVE_PITCH
    made.gripUp += wave * WAVE_HAND
    made.leftUp -= wave * WAVE_HAND * 0.8
    made.sway -= wave * WAVE_LEAN
    made.lift += wave * 0.4
    return made
end

-- Straight ahead, not round her: her hand goes from where it is drawn back to where it ends.
local function alongLine(made: any, wind: Key, hit: Key, k: number)
    local a, b = math.rad(wind.gripYaw), math.rad(hit.gripYaw)
    local x = math.sin(a) * wind.gripOut * (1 - k) + math.sin(b) * hit.gripOut * k
    local z = math.cos(a) * wind.gripOut * (1 - k) + math.cos(b) * hit.gripOut * k
    made.gripYaw, made.gripOut = math.deg(math.atan2(x, z)), math.sqrt(x * x + z * z)
end

local function blow(kind: DuelFight.Kind?, shape: StepShape, k: number): any
    local wind, hit = shape.wind :: any, shape.hit :: any
    local made: any = {}
    -- (She falls first, and brings it down as she lands.)
    local at = if kind == "Fall" then (k - 0.3) / (DuelFight.FallLands - 0.3) else k
    local keeps = if kind == "Cut" then 1 else 0
    local body = through(at / 0.85, 1.2, 0)
    local hand = through(at, HAND_LATE, HAND_KEEPS * keeps)
    local blade = through(at, BLADE_LATE, BLADE_KEEPS * keeps)
    local other = through((at - 0.06) / 0.94, 1.5, 0)
    for name, value in wind do
        local way = body
        if SWORD_HAND[name] then
            way = hand
        elseif BLADE[name] then
            way = blade
        elseif OTHER_HAND[name] then
            way = other
        elseif name == "spin" then
            way = through(k, SPIN_LATE, BLADE_KEEPS)
        elseif name == "straight" then
            -- Her arm is out before the blade comes round.
            way = if kind == "Thrust" then smooth((k - 0.12) / 0.4) else smooth(at / 0.22)
        end
        made[name] = value + (hit[name] - value) * way
    end
    made.pass = passing(shape.wind, shape.hit) * math.sin(body * math.pi)
    if kind == "Cut" then
        local hump = math.sin(math.clamp(k, 0, 1) * math.pi)
        made.lift -= SINKS * hump
        made.pitch -= DIPS * hump
    elseif kind == "Thrust" then
        alongLine(made, shape.wind, shape.hit, hand)
    end
    return made
end

-- Her shape `k` (0 to 1) of the way through a stage of a step. `isFlurry`: a storm of cuts.
function DuelMoves.at(move: string, step: number, stage: Stage, k: number, isFlurry: boolean?): Key
    local steps: { StepShape }? = shapes[move]
    if steps == nil or step < 1 or step > #steps then
        return READY
    end
    local shape = steps[step]
    if stage == "Strike" then
        return (if isFlurry then storm(shape, k) else blow(DuelFight.kindOf(move, step), shape, k)) :: Key
    end
    local since = math.max(k, 0) * secondsOf(move, step, stage)
    if stage == "Tell" then
        if step == 1 then
            return windUp(READY, shape.wind, k) :: Key
        end
        local before = steps[step - 1]
        local from = unwound(before.hit)
        if (from.pitch > 90) ~= (shape.wind.pitch > 90) then
            from = DuelMoves.said(from, shape.wind)
        end
        local made = windUp(from, shape.wind, k)
        carried(made, move, step - 1, before, since, k)
        return made :: Key
    end
    local made = DuelMoves.mix(unwound(shape.hit), READY, smooth((k - 0.1) / 0.9)) :: any
    carried(made, move, step, shape, since, k)
    return made :: Key
end

return table.freeze(DuelMoves)
