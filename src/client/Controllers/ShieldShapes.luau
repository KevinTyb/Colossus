--!strict

--[[
    How the Sentinel with the shield looks at each moment of each attack (Config/PairFight). Pure
    numbers (what they mean: SentinelPose, which works out its arms and legs from them). It has
    no other weapon: everything it does, it does with the shield.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BruteFight = require(Shared:WaitForChild("Combat"):WaitForChild("BruteFight"))
local PairFight = require(Shared:WaitForChild("Config"):WaitForChild("PairFight"))

local BruteShapes = require(script.Parent.BruteShapes)

type Key = BruteShapes.Key

local mix, smooth = BruteShapes.mix, BruteShapes.smooth

local ShieldShapes = {}

-- Behind its shield, its left foot in front, a fist ready at its side.
local READY: Key = table.freeze({
    lift = -0.5,
    ahead = 0,
    lean = 14,
    twist = 22,
    sway = 0,
    bow = 0,
    spin = 0,
    hx = -1.1,
    hy = 4,
    hz = 3.5,
    yaw = 4,
    pitch = -4,
    roll = 0,
    slide = 0,
    two = 0,
    hold = 0,
    ox = 3.6,
    oy = 4,
    oz = 1,
    rx = 1.6,
    ry = 0,
    rz = -1.2,
    lx = -1.3,
    ly = 0,
    lz = 1.3,
})
ShieldShapes.Ready = READY

local function key(changes: Key, from: Key?): Key
    return BruteShapes.key(from or READY, changes)
end

-- A statue with its shield before it, and awake.
ShieldShapes.Asleep = key({
    lift = 0,
    lean = 0,
    twist = 0,
    bow = 24,
    hx = -2.75,
    hy = 4,
    hz = 2.3,
    yaw = 0,
    pitch = 0,
    ox = 3.75,
    oy = 3.75,
    oz = 1,
    rx = 1.35,
    rz = -0.25,
    lx = -1.35,
    lz = 0.45,
})
ShieldShapes.Wakes = key({ lean = -6, bow = -12, hx = -3.4, hy = 4.8, yaw = -24 }, ShieldShapes.Asleep)
-- A charged blow has knocked the shield aside.
ShieldShapes.Open = key({
    lift = -0.2,
    lean = -4,
    twist = -34,
    sway = -8,
    bow = 8,
    hx = -4.4,
    hy = 3.2,
    hz = -0.9,
    yaw = -82,
    pitch = 8,
    roll = -14,
    ox = 3.4,
    oy = 4.6,
    oz = 1.8,
})
-- Beaten: down behind its shield, its head against it.
ShieldShapes.Beaten = key({
    lift = -2.1,
    ahead = 0.4,
    lean = 34,
    twist = 0,
    bow = 30,
    hx = -0.7,
    hy = 3.6,
    hz = 3.2,
    yaw = 0,
    pitch = -12,
    ox = 2.8,
    oy = 2,
    oz = 1.8,
    rx = 1.5,
    rz = -1.7,
    lx = -1.3,
    lz = 1.3,
})

-- The shield across to its right; and out on its left at the end of its arm.
local ACROSS =
    key({ lift = -0.8, lean = 16, twist = 62, sway = 5, hy = 4.2, ox = 3, oy = 4, oz = -1.4, rz = -1.7, lz = 1.6 })
local AWAY = key({
    lift = -0.6,
    ahead = 0.4,
    lean = 14,
    twist = -58,
    sway = -7,
    bow = -4,
    hy = 4.4,
    ox = 3.2,
    oy = 4.4,
    oz = 1.6,
    rx = 1.6,
    rz = 1.4,
    lx = -1.5,
    lz = -1,
})
local BASH_OUT, BASH_ROUND = 3.9, 0.66

-- Drawn back behind it, and all its weight straight into it.
local PUNCH_BACK = key({
    lift = -1,
    ahead = -0.8,
    lean = 20,
    twist = -40,
    hx = -1.7,
    hy = 4.1,
    hz = 1,
    yaw = 0,
    ox = 3.2,
    oy = 4.4,
    oz = 1.4,
    rz = 1.1,
    lx = -1.5,
    lz = -1.4,
})
local PUNCH_OUT = key({
    lift = -1.1,
    ahead = 1.4,
    lean = 28,
    twist = 42,
    bow = -12,
    hx = -0.5,
    hy = 4.8,
    hz = 6,
    yaw = 0,
    pitch = 4,
    ox = 2.9,
    oy = 4,
    oz = -1.8,
    rz = -2.3,
    lz = 3,
})

-- Low behind the shield, its lower rim on the floor.
local RUSH_BACK = key({
    lift = -1.4,
    ahead = -0.9,
    lean = 26,
    twist = 28,
    bow = -12,
    hx = -0.8,
    hy = 4.2,
    hz = 2,
    yaw = 2,
    pitch = 10,
    rz = -2,
    lz = 1.1,
})
local RUSHES = key({
    lift = -1.1,
    ahead = 1.2,
    lean = 42,
    twist = 24,
    bow = -28,
    hx = -0.4,
    hy = 3.7,
    hz = 4.6,
    yaw = 0,
    pitch = 16,
    ox = 3,
    oy = 4.4,
    oz = -1.6,
    rx = 1.3,
    rz = -0.6,
    lx = -1.2,
    lz = 1.4,
})

-- The shield up over its head on both arms; and its rim in the floor.
local HIGH = key({
    lift = 0,
    ahead = -0.5,
    lean = -16,
    twist = 0,
    bow = 6,
    hx = -1.1,
    hy = 10,
    hz = 0.6,
    yaw = 0,
    pitch = -34,
    ox = 1.3,
    oy = 9.6,
    oz = 0.4,
    rz = -1,
    lz = 1,
})
local DOWN = key({
    lift = -1.5,
    ahead = 0.8,
    lean = 40,
    twist = 0,
    bow = -18,
    hx = -0.8,
    hy = 3.1,
    hz = 4.4,
    yaw = 0,
    pitch = 14,
    ox = 1.1,
    oy = 4.4,
    oz = 3.9,
    rx = 1.5,
    rz = -1.5,
    lz = 1.9,
})

-- The shield at `angle` round it, its face the way it goes.
local function bashAt(step: BruteFight.Step, k: number): Key
    local angle = BruteFight.sweepAt(step, k)
    local shape = mix(ACROSS, AWAY, BruteFight.swung(k))
    local round = math.rad(angle * BASH_ROUND)
    shape.yaw = angle * 0.8 - 62
    shape.hx, shape.hz = math.sin(round) * BASH_OUT, math.cos(round) * BASH_OUT
    return shape
end

local function wind(_id: string, _index: number, step: BruteFight.Step): Key
    if step.kind == "Sweep" then
        return bashAt(step, 0)
    elseif step.kind == "Slide" then
        return RUSH_BACK
    elseif step.kind == "Slam" then
        return HIGH
    end
    return PUNCH_BACK
end

local function strike(_id: string, _index: number, step: BruteFight.Step, k: number): Key
    if step.kind == "Sweep" then
        return bashAt(step, k)
    elseif step.kind == "Slide" then
        return mix(RUSH_BACK, RUSHES, smooth(k / 0.2))
    elseif step.kind == "Slam" then
        local falls = math.clamp(k / BruteFight.SlamLands, 0, 1)
        return mix(HIGH, DOWN, falls * falls)
    end
    local out = math.clamp(k / 0.5, 0, 1)
    return mix(PUNCH_BACK, PUNCH_OUT, 1 - (1 - out) ^ 3)
end

local MOVES: BruteShapes.Moves = {
    fight = PairFight.Shield,
    ready = READY,
    wind = wind,
    strike = strike,
    winds = 0.75,
    lies = 0.35,
}

function ShieldShapes.at(id: string, index: number, stage: string, k: number): Key
    return BruteShapes.at(MOVES, id, index, stage, k)
end

return ShieldShapes
