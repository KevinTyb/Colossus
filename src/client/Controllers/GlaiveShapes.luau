--!strict

--[[
    How the Sentinel with the glaive looks at each moment of each attack (Config/PairFight). Pure
    numbers (what they mean: SentinelPose, which works out its arms and legs from them). Its
    arm is straight whenever the blade goes past you.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BruteFight = require(Shared:WaitForChild("Combat"):WaitForChild("BruteFight"))
local PairFight = require(Shared:WaitForChild("Config"):WaitForChild("PairFight"))

local BruteShapes = require(script.Parent.BruteShapes)

type Key = BruteShapes.Key

local mix, smooth = BruteShapes.mix, BruteShapes.smooth

local GlaiveShapes = {}

-- Side on, its left foot in front, the glaive low across it with the blade towards you.
local READY: Key = table.freeze({
    lift = -0.35,
    ahead = 0,
    lean = 8,
    twist = 34,
    sway = 0,
    bow = 0,
    spin = 0,
    hx = 1.9,
    hy = 5,
    hz = -0.4,
    yaw = -16,
    pitch = 14,
    roll = 0,
    slide = 0,
    two = 1,
    hold = 2.7,
    ox = -2.4,
    oy = 4.1,
    oz = 0.8,
    rx = 1.25,
    ry = 0,
    rz = -1.35,
    lx = -0.95,
    ly = 0,
    lz = 1.5,
})
GlaiveShapes.Ready = READY

local function key(changes: Key, from: Key?): Key
    return BruteShapes.key(from or READY, changes)
end

-- Upright with its glaive at its side, its head on its chest: a statue. And awake.
GlaiveShapes.Asleep = key({
    lift = 0,
    lean = 0,
    twist = 0,
    bow = 24,
    hx = 2.41,
    hy = 5.27,
    hz = 1.72,
    yaw = 0,
    pitch = 90,
    two = 0,
    ox = -2.51,
    oy = 3.79,
    oz = 0.74,
    rx = 0.84,
    rz = -0.15,
    lx = -0.84,
    lz = 0.25,
})
GlaiveShapes.Wakes = key({ bow = -10, lean = -4, hy = 6.2 }, GlaiveShapes.Asleep)
-- Beaten: down behind its glaive, both hands on it.
GlaiveShapes.Beaten = key({
    lift = -2.5,
    lean = 30,
    twist = 0,
    bow = 34,
    hx = 0.5,
    hy = 5.4,
    hz = 2.6,
    yaw = 0,
    pitch = 84,
    slide = 0.4,
    two = 1,
    hold = -1.3,
    rx = 1.2,
    rz = -1.9,
    lx = -1.1,
    lz = 1.5,
})

-- The glaive all the way back on its right, and round on its left.
local CUT_RIGHT = key({
    lift = -0.6,
    lean = 14,
    twist = 66,
    sway = 6,
    roll = 90,
    pitch = 4,
    hold = 2,
    rz = -1.8,
    lz = 1.7,
})
local CUT_LEFT = key({
    lift = -0.7,
    ahead = 0.5,
    lean = 18,
    twist = -58,
    sway = -8,
    bow = -4,
    roll = -90,
    pitch = 4,
    hold = 1.6,
    rx = 1.3,
    rz = 1.9,
    lx = -1.2,
    lz = -1.2,
})
-- How high it holds it then, how far out its hand is, and how far round that goes with the glaive.
local CUT_HIGH, CUT_OUT, CUT_ROUND = 4.9, 3.1, 0.62

-- Drawn back past its hip, and all of it straight ahead behind one arm.
local THRUST_BACK = key({
    lift = -0.8,
    ahead = -0.7,
    lean = 6,
    twist = 68,
    hx = 1.9,
    hy = 5.4,
    hz = -2.2,
    yaw = -3,
    pitch = 1,
    slide = -0.6,
    hold = 3.2,
    rz = -1.9,
    lz = 1.4,
})
local THRUST_OUT = key({
    lift = -1.2,
    ahead = 1.4,
    lean = 26,
    twist = -52,
    bow = -12,
    hx = 0.6,
    hy = 5.9,
    hz = 6.5,
    yaw = 0,
    pitch = -5,
    slide = -1.4,
    two = 0,
    ox = -2.8,
    oy = 6.1,
    oz = -2.4,
    rx = 1,
    rz = 3.5,
    lx = -1.1,
    lz = -2.2,
})

-- Low on both feet; in the air with the glaive over its head; and down with it.
local CROUCH =
    key({ lift = -1.6, ahead = -0.2, lean = 30, bow = -18, hy = 4.4, hz = -0.9, pitch = 6, rz = -1.2, lz = 1.1 })
local AIR = key({
    lift = 0,
    lean = -14,
    twist = 14,
    bow = 16,
    hx = 0.9,
    hy = 10.1,
    hz = 0.4,
    yaw = 0,
    pitch = 118,
    slide = -0.6,
    hold = 1.7,
    rx = 1,
    ry = 0.5,
    rz = -1.7,
    lx = -0.9,
    ly = 1.7,
    lz = 1.3,
})
local PLUNGED = key({
    lift = -1.7,
    ahead = 0.7,
    lean = 44,
    twist = 10,
    bow = -16,
    hx = 0.7,
    hy = 3.9,
    hz = 3.2,
    yaw = -4,
    pitch = -30,
    slide = -0.4,
    hold = 1.9,
    rx = 1.3,
    rz = -2,
    lx = -1.1,
    lz = 1.9,
})

-- Round with all of it, the glaive at the end of its arm.
local WHEEL_ARM = 96
local WHEEL = key({
    lift = -0.9,
    lean = 10,
    twist = 34,
    sway = 8,
    hx = 6,
    hy = 4.4,
    hz = -0.2,
    yaw = WHEEL_ARM,
    pitch = -3,
    roll = 90,
    slide = -0.8,
    two = 0,
    ox = -5,
    oy = 5.9,
    oz = 0.6,
    rx = 1.4,
    ry = 0.12,
    rz = -0.7,
    lx = -0.8,
    ly = 0.06,
    lz = 0.7,
})

-- The glaive at `angle` of a cut, with its hand out there.
local function cutTo(from: Key, angle: number): Key
    local shape = table.clone(from)
    local round = math.rad(angle * CUT_ROUND)
    shape.yaw = angle
    shape.hx, shape.hy, shape.hz = math.sin(round) * CUT_OUT, CUT_HIGH, math.cos(round) * CUT_OUT
    return shape
end

-- It begins on this side, with its edge the way it goes.
local function cutBack(step: BruteFight.Step): Key
    local from = step.from or 0
    local isRight = from > 0
    local shape = cutTo(if isRight then CUT_RIGHT else CUT_LEFT, from)
    shape.roll = if isRight then 90 else -90
    return shape
end

local function cutAt(step: BruteFight.Step, k: number): Key
    local isRight = (step.from or 0) > 0
    local over = BruteFight.swung(k)
    local shape = mix(if isRight then CUT_RIGHT else CUT_LEFT, if isRight then CUT_LEFT else CUT_RIGHT, over)
    local made = cutTo(shape, BruteFight.sweepAt(step, k))
    made.roll = if isRight then 90 else -90
    -- (Lowest, and one arm straight, as it passes in front.)
    local middle = math.sin(math.pi * over)
    made.hy -= middle * 0.7
    made.two = 1 - smooth(middle * 1.6)
    return made
end

local function wheelAt(step: BruteFight.Step, k: number): Key
    local shape = table.clone(WHEEL)
    shape.spin = BruteFight.sweepAt(step, k) - WHEEL_ARM
    return shape
end

local function wind(id: string, _index: number, step: BruteFight.Step): Key
    if id == "Wheel" then
        return wheelAt(step, 0)
    elseif step.kind == "Sweep" then
        return cutBack(step)
    elseif step.kind == "Leap" then
        return CROUCH
    end
    return THRUST_BACK
end

local function strike(id: string, _index: number, step: BruteFight.Step, k: number): Key
    if id == "Wheel" then
        return wheelAt(step, k)
    elseif step.kind == "Sweep" then
        return cutAt(step, k)
    elseif step.kind == "Leap" then
        local x = math.clamp(k / BruteFight.LeapLands, 0, 1)
        if x < 0.6 then
            return mix(CROUCH, AIR, smooth(x / 0.4))
        end
        return mix(AIR, PLUNGED, ((x - 0.6) / 0.4) ^ 2)
    end
    -- Out at once, and it stays there.
    local out = math.clamp(k / 0.45, 0, 1)
    return mix(THRUST_BACK, THRUST_OUT, 1 - (1 - out) ^ 3)
end

local MOVES: BruteShapes.Moves = {
    fight = PairFight.Glaive,
    ready = READY,
    wind = wind,
    strike = strike,
    winds = 0.75,
    lies = 0.3,
}

function GlaiveShapes.at(id: string, index: number, stage: string, k: number): Key
    return BruteShapes.at(MOVES, id, index, stage, k)
end

return GlaiveShapes
