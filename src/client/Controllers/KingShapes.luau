--!strict

--[[
    How the Scrap King looks at each moment of each attack (Config/KingFight). Pure numbers;
    client KingPose works out his arms and his back from them.

    Angles are in degrees, everything else in studs, in his own frame and for a body 10.5 studs
    tall. He is heavy: he takes his time to lift something, it falls fast, and then it lies there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BruteFight = require(Shared:WaitForChild("Combat"):WaitForChild("BruteFight"))
local KingFight = require(Shared:WaitForChild("Config"):WaitForChild("KingFight"))

--[[
    A shape:
      lift, ahead      his body, up or down from where it is when he rests, and forward
      lean, twist, sway, bow   his back bent forward, turned to his right, leaning to his right,
                       and his head bowed
      jaw              how far the plate under his eyes is open, 0 to 1
      rx, ry, rz       his right fist: to the right, how high over the floor (0: resting on it),
                       and forward; lx, ly, lz his left
]]
export type Key = { [string]: number }

local KingShapes = {}

local READY: Key = table.freeze({
    lift = 0,
    ahead = 0,
    lean = 22,
    twist = 0,
    sway = 0,
    bow = 0,
    jaw = 0,
    rx = 3.95,
    ry = 0,
    rz = 3.5,
    lx = -3.95,
    ly = 0,
    lz = 3.4,
})
KingShapes.Ready = READY

local function key(changes: { [string]: number }, from: Key?): Key
    local made = table.clone(from or READY)
    for name, value in changes do
        assert(made[name] ~= nil, name)
        made[name] = value
    end
    return table.freeze(made)
end

-- The same the other way round.
local function mirrored(k: Key): Key
    return key({
        twist = -k.twist,
        sway = -k.sway,
        rx = -k.lx,
        ry = k.ly,
        rz = k.lz,
        lx = -k.rx,
        ly = k.ry,
        lz = k.rz,
    }, k)
end

-- Before he wakes: slumped over his fists, his crown on his chest. And when he has been beaten.
KingShapes.Asleep = key({ lift = -0.7, lean = 44, bow = 34, rz = 3.8, lz = 3.8 })
KingShapes.Beaten = key({
    lift = -1.4,
    ahead = 0.8,
    lean = 78,
    sway = 7,
    bow = 26,
    rx = 5,
    rz = 5.6,
    lx = -4.6,
    lz = 6.6,
})
-- As he wakes: up on his fists, his head thrown back.
KingShapes.Roar = key({ lift = 0.5, lean = 2, bow = -20, jaw = 1, rx = 4.7, rz = 2.4, lx = -4.7, lz = 2.4 })

-- His right fist drawn back and out, his weight on the left; and across to the other side.
local SWEEP_BACK = key({
    lift = -0.3,
    lean = 26,
    twist = 48,
    sway = 10,
    bow = -4,
    rx = 7.2,
    ry = 1.8,
    rz = -2.8,
    lx = -3,
    lz = 4.4,
})
local SWEEP_OVER = key({
    lift = -0.7,
    ahead = 0.6,
    lean = 36,
    twist = -48,
    sway = -8,
    bow = -10,
    jaw = 0.6,
    ry = 0.35,
    lx = -4.5,
    lz = 2,
})
-- How far out the fist is on its way round.
local SWEEP_OUT = 8.2

-- Both up over his head, and both down.
local HIGH = key({
    lift = 0.8,
    ahead = -0.6,
    lean = -10,
    bow = -6,
    jaw = 0.8,
    rx = 2.3,
    ry = 10.4,
    rz = -0.6,
    lx = -2.3,
    ly = 10.4,
    lz = -0.6,
})
local DOWN = key({ lift = -0.9, ahead = 0.9, lean = 52, bow = -20, rx = 1.8, rz = 8, lx = -1.8, lz = 8 })
-- One up and the other one still on the floor; and that one down.
local ONE_HIGH = key({
    lift = 0.4,
    lean = 14,
    twist = 32,
    sway = -8,
    bow = -4,
    rx = 3.4,
    ry = 9.6,
    rz = -1,
    lx = -3.2,
    lz = 5.6,
})
local ONE_DOWN = key({
    lift = -0.7,
    ahead = 0.7,
    lean = 46,
    twist = -28,
    sway = 6,
    bow = -16,
    rx = 2.4,
    rz = 7.8,
    lx = -4,
    lz = 3,
})

-- His fists dug in far in front of him and his body drawn back; and flat over the floor.
local DUG_IN = key({ lift = -1, ahead = -2.2, lean = 52, bow = -26, rx = 3.6, rz = 4.8, lx = -3.6, lz = 4.8 })
local FLAT = key({
    lift = -1.4,
    ahead = 1.8,
    lean = 80,
    bow = -48,
    jaw = 1,
    rx = 5,
    ry = 0.9,
    rz = -1.4,
    lx = -5,
    ly = 0.9,
    lz = -1.4,
})
-- (He digs in again to stop.)
local STOPS = key({ lift = -0.8, ahead = 0.4, lean = 42, bow = -14, rx = 4.4, rz = 5.4, lx = -4.4, lz = 5.4 })

-- Low, all his weight on his fists; off the floor; and down on both of them.
local CROUCH = key({ lift = -1.2, ahead = -0.4, lean = 52, bow = -26, rx = 4.4, rz = 2.4, lx = -4.4, lz = 2.4 })
local FLYING = key({
    lean = 24,
    bow = -14,
    jaw = 1,
    rx = 4.8,
    ry = 2.4,
    rz = -3.4,
    lx = -4.8,
    ly = 2.4,
    lz = -3.4,
})

-- He beats on the floor with one fist and then the other.
local BEATS_HIGH = 5

local function smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

function KingShapes.mix(a: Key, b: Key, k: number): Key
    local made: Key = {}
    for name, value in a do
        made[name] = value + (b[name] - value) * k
    end
    return made
end

local function sweepAt(step: BruteFight.Step, k: number, isLeft: boolean): Key
    local over = BruteFight.swung(k)
    local shape = table.clone(
        KingShapes.mix(
            if isLeft then mirrored(SWEEP_BACK) else SWEEP_BACK,
            if isLeft then mirrored(SWEEP_OVER) else SWEEP_OVER,
            over
        )
    )
    local at = math.rad(BruteFight.sweepAt(step, k))
    local side = if isLeft then "l" else "r"
    -- (The fist goes round where the server has it, low over the floor.)
    local begins = math.min(1, k / 0.15)
    shape[`{side}x`] += (math.sin(at) * SWEEP_OUT - shape[`{side}x`]) * begins
    shape[`{side}z`] += (math.cos(at) * SWEEP_OUT - shape[`{side}z`]) * begins
    return shape
end

-- What he falls from and what he lands in, for a slam of this step.
local function slamOf(step: BruteFight.Step): (Key, Key)
    local side = step.side or 0
    if side == 0 then
        return HIGH, DOWN
    elseif side > 0 then
        return ONE_HIGH, ONE_DOWN
    end
    return mirrored(ONE_HIGH), mirrored(ONE_DOWN)
end

local function callAt(k: number): Key
    local beat = k * 4
    local right, left = math.abs(math.sin(beat * math.pi / 2)), math.abs(math.cos(beat * math.pi / 2))
    return key({
        lean = 28,
        twist = (right - left) * 12,
        bow = -20,
        jaw = 1,
        ry = right * BEATS_HIGH,
        ly = left * BEATS_HIGH,
        rz = 4,
        lz = 4,
    })
end

local function windOf(step: BruteFight.Step): Key
    if step.kind == "Sweep" then
        return if (step.from or 0) < 0 then mirrored(SWEEP_BACK) else SWEEP_BACK
    elseif step.kind == "Slam" then
        return (slamOf(step))
    elseif step.kind == "Slide" then
        return DUG_IN
    elseif step.kind == "Leap" then
        return CROUCH
    end
    return KingShapes.Roar
end

local function strikeAt(step: BruteFight.Step, k: number): Key
    if step.kind == "Sweep" then
        return sweepAt(step, k, (step.from or 0) < 0)
    elseif step.kind == "Slam" then
        local high, down = slamOf(step)
        local falls = math.clamp(k / BruteFight.SlamLands, 0, 1)
        return KingShapes.mix(high, down, falls * falls)
    elseif step.kind == "Slide" then
        return if k < 0.82
            then KingShapes.mix(DUG_IN, FLAT, smooth(k / 0.16))
            else KingShapes.mix(FLAT, STOPS, smooth((k - 0.82) / 0.18))
    elseif step.kind == "Leap" then
        -- Up with his fists behind him, over the top with both of them raised, and down.
        local x = math.clamp(k / BruteFight.LeapLands, 0, 1)
        if x < 0.55 then
            return KingShapes.mix(
                if x < 0.12 then CROUCH else FLYING,
                if x < 0.12 then FLYING else HIGH,
                smooth(if x < 0.12 then x / 0.12 else (x - 0.12) / 0.43)
            )
        end
        return KingShapes.mix(HIGH, DOWN, ((x - 0.55) / 0.45) ^ 3)
    end
    return callAt(k)
end

-- His shape `k` (0 to 1) of the way through a stage of a step.
function KingShapes.at(id: string, index: number, stage: string, k: number): Key
    local step = BruteFight.stepOf(KingFight, id, index)
    if step == nil then
        return READY
    end
    if stage == "Tell" then
        -- (From where the last blow left him.)
        local before = BruteFight.stepOf(KingFight, id, index - 1)
        local from = if before ~= nil then strikeAt(before, 1) else READY
        return KingShapes.mix(from, windOf(step), smooth(k / 0.7))
    elseif stage == "Strike" then
        return strikeAt(step, k)
    end
    -- It takes him a while to pick himself up.
    return KingShapes.mix(strikeAt(step, 1), READY, smooth((k - 0.4) / 0.6))
end

return KingShapes
