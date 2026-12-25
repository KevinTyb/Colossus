--!strict

--[[
    How the Warden fights with his scythe (M4, docs 16-Warden-Fight.md): the shape of his
    body at each moment of each attack. Pure numbers: the client (WardenBody) works out
    his arms from them, and the server (WardenFight) uses the same swing to know when the
    blade passes over somebody, so what you see is what hits you.

    A Key says where the scythe is, and his body follows it. Angles are in degrees, studs
    otherwise, in his own frame: yaw 0 is straight ahead and 90 is to his right; pitch 90
    is straight up. The scythe points from its foot to its blade.
]]

export type Key = {
    -- His hips: up or down from where they are when he stands, and forward.
    lift: number,
    ahead: number,
    -- His chest: bent forward, turned to his right, leaning to his right.
    lean: number,
    twist: number,
    sway: number,
    -- His head: bowed.
    bow: number,
    -- Where his hands hold the scythe (the middle of them): the way from him, how far
    -- out, and how high.
    gripYaw: number,
    gripOut: number,
    gripUp: number,
    -- Which way the scythe points, and how its blade is turned: 0 hangs down, 90 to his
    -- left, -90 to his right, 180 up.
    yaw: number,
    pitch: number,
    roll: number,
    -- How far up the haft each hand is.
    left: number,
    right: number,
}

export type Stage = "Tell" | "Strike" | "Recover"

export type StepShape = {
    -- Drawn back at the end of the tell, and where the blow ends.
    wind: Key,
    hit: Key,
}

local WardenMoves = {}

-- A key is his ready stance with some of it changed.
local READY: Key = table.freeze({
    lift = 0,
    ahead = 0,
    lean = 6,
    twist = 10,
    sway = 0,
    bow = 8,
    gripYaw = 12,
    gripOut = 3.6,
    gripUp = 12.4,
    yaw = 118,
    pitch = 28,
    roll = 0,
    left = 7,
    right = 12.5,
})
WardenMoves.Ready = READY

local function key(changes: { [string]: number }): Key
    local made = table.clone(READY :: any)
    for name, value in changes do
        if made[name] == nil then
            error(`no such part of a key: {name}`)
        end
        made[name] = value
    end
    return table.freeze(made) :: Key
end

local shapes: { [string]: { StepShape } } = {
    -- One wide sweep from his right, a held breath, and a second one back.
    ReapingCut = {
        {
            wind = key({
                lift = -0.9,
                lean = 16,
                twist = 48,
                sway = 6,
                gripYaw = 56,
                gripOut = 4.8,
                gripUp = 11.4,
                yaw = 142,
                pitch = -18,
                roll = 60,
                left = 1.2,
                right = 5.4,
            }),
            hit = key({
                lift = -0.8,
                ahead = 1.4,
                lean = 20,
                twist = -42,
                gripYaw = -50,
                gripOut = 5.6,
                gripUp = 11.4,
                yaw = -134,
                pitch = -12,
                roll = 90,
                left = 1.2,
                right = 5.4,
            }),
        },
        {
            wind = key({
                lift = -0.4,
                lean = 12,
                twist = -54,
                sway = -6,
                gripYaw = -54,
                gripOut = 5,
                gripUp = 12.6,
                yaw = -150,
                pitch = -4,
                roll = -80,
                left = 1.2,
                right = 5.4,
            }),
            hit = key({
                lift = -0.9,
                ahead = 1.4,
                lean = 20,
                twist = 44,
                gripYaw = 48,
                gripOut = 5.6,
                gripUp = 11.4,
                yaw = 134,
                pitch = -14,
                roll = -90,
                left = 1.2,
                right = 5.4,
            }),
        },
    },
    -- He leans and is gone across the stone, then cuts upwards as he arrives.
    Glide = {
        {
            wind = key({ lift = -0.8, lean = 24, twist = 26, gripYaw = 40, yaw = 158, pitch = -20, roll = 180 }),
            hit = key({
                lift = -1.2,
                lean = 32,
                twist = 34,
                gripYaw = 54,
                yaw = 164,
                pitch = -28,
                roll = 180,
                left = 5,
                right = 10,
            }),
        },
        {
            wind = key({
                lift = -1.2,
                lean = 30,
                twist = 40,
                gripYaw = 56,
                gripOut = 4,
                gripUp = 10.8,
                yaw = 150,
                pitch = -30,
                roll = 180,
                left = 3,
                right = 8,
            }),
            hit = key({
                lift = 0.5,
                ahead = 1,
                lean = -8,
                twist = -26,
                bow = 0,
                gripYaw = -16,
                gripOut = 5,
                gripUp = 17.5,
                yaw = -24,
                pitch = 60,
                roll = 180,
                left = 2.5,
                right = 7.5,
            }),
        },
    },
    -- The blade goes over your head and turns, and drags you in; then the haft.
    Hook = {
        {
            wind = key({
                lift = 0.3,
                ahead = 0.6,
                lean = 10,
                twist = -12,
                gripYaw = 34,
                gripOut = 6,
                gripUp = 15.6,
                yaw = -9,
                pitch = -8,
                left = 3,
                right = 9,
            }),
            hit = key({
                lift = -0.8,
                lean = 2,
                twist = 36,
                gripYaw = 76,
                gripOut = 3.8,
                gripUp = 10.4,
                yaw = -6,
                pitch = -12,
                left = 8,
                right = 12.5,
            }),
        },
        {
            wind = key({
                lean = 0,
                twist = 40,
                gripYaw = 72,
                gripOut = 3.6,
                gripUp = 12.8,
                yaw = 172,
                pitch = 8,
                left = 9,
                right = 13.5,
            }),
            hit = key({
                lift = -0.6,
                ahead = 1.6,
                lean = 20,
                twist = -14,
                gripYaw = 34,
                gripOut = 5,
                gripUp = 12,
                yaw = 169,
                pitch = 14,
                left = 9,
                right = 13.5,
            }),
        },
    },
    -- He plants the scythe, and the chains come up out of the floor.
    Chains = {
        {
            wind = key({
                lift = 0.6,
                lean = -8,
                twist = 0,
                bow = -4,
                gripYaw = 0,
                gripOut = 3.8,
                gripUp = 17,
                yaw = 0,
                pitch = 84,
                left = 9,
                right = 14,
            }),
            hit = key({
                lift = -1.4,
                lean = 22,
                twist = 0,
                bow = 22,
                gripYaw = 0,
                gripOut = 4.4,
                gripUp = 13,
                yaw = 0,
                pitch = 86,
                left = 9,
                right = 14,
            }),
        },
    },
    -- His lights go out, and he is behind you with the scythe already raised.
    LightsOut = {
        {
            wind = key({ lift = -0.4, lean = 14, bow = 30, gripUp = 11.4, yaw = 100, pitch = 10 }),
            hit = key({ lift = -0.4, lean = 14, bow = 30, gripUp = 11.4, yaw = 100, pitch = 10 }),
        },
        {
            wind = key({
                lift = 0.8,
                lean = -12,
                twist = 12,
                bow = 6,
                gripYaw = 30,
                gripOut = 3.8,
                gripUp = 20,
                yaw = 0,
                pitch = 128,
                left = 3,
                right = 8,
            }),
            hit = key({
                lift = -1.4,
                ahead = 1.4,
                lean = 30,
                twist = 0,
                bow = 10,
                gripYaw = 0,
                gripOut = 5.8,
                gripUp = 11,
                yaw = 0,
                pitch = -13,
                left = 2,
                right = 7,
            }),
        },
    },
}
WardenMoves.shapes = shapes

local function smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

function WardenMoves.mix(a: Key, b: Key, k: number): Key
    local made: any = {}
    local from, to = a :: any, b :: any
    for name, value in from do
        made[name] = value + (to[name] - value) * k
    end
    return made :: Key
end

-- How far through its swing the blade is, `k` (0 to 1) through the blow: it gathers
-- speed, and is past before it slows.
function WardenMoves.swing(k: number): number
    local x = math.clamp(k, 0, 1)
    return x ^ 1.35
end

-- Up the haft from its foot to the middle of the blade.
local BLADE_MIDDLE = 20.5

-- Which way the middle of his blade is from him (degrees: 0 straight ahead, 90 to his
-- right, up to 180 either way), and how far out along the ground.
function WardenMoves.blade(at: Key): (number, number)
    local yaw, gripYaw = math.rad(at.yaw), math.rad(at.gripYaw)
    local out = (BLADE_MIDDLE - (at.left + at.right) / 2) * math.cos(math.rad(at.pitch))
    local side = math.sin(gripYaw) * at.gripOut + math.sin(yaw) * out
    local ahead = math.cos(gripYaw) * at.gripOut + at.ahead + math.cos(yaw) * out
    return math.deg(math.atan2(side, ahead)), math.sqrt(side * side + ahead * ahead)
end

-- His shape `k` (0 to 1) of the way through a stage of a step.
function WardenMoves.at(move: string, step: number, stage: Stage, k: number): Key
    local steps: { StepShape }? = shapes[move]
    if steps == nil or step < 1 or step > #steps then
        return READY
    end
    local shape = steps[step]
    if stage == "Tell" then
        local from = if step > 1 then steps[step - 1].hit else READY
        -- Drawn back early in the tell, then held, still drawing a little: the breath
        -- before the blow.
        return WardenMoves.mix(from, shape.wind, 0.9 * smooth(k / 0.6) + 0.1 * k)
    elseif stage == "Strike" then
        return WardenMoves.mix(shape.wind, shape.hit, WardenMoves.swing(k))
    end
    return WardenMoves.mix(shape.hit, READY, smooth((k - 0.35) / 0.65))
end

return table.freeze(WardenMoves)
