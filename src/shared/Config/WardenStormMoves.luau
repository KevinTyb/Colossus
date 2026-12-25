--!strict

--[[
    How the Warden fights in phase 2 (M4, docs 16-Warden-Fight.md): the shape of his body,
    his two greatswords and his wings at each moment of each attack. Pure numbers, like
    Config/WardenMoves for his scythe and in the same frame and units: angles in degrees,
    yaw 0 straight ahead and 90 to his right, pitch 90 straight up.

    The client (WardenFightPose) works out his arms from them, and the server
    (Boss/WardenStormBlows) uses the same swing to know when a blade passes over somebody.
]]

local WardenStormRig = require("./WardenStormRig")

export type Key = {
    -- His hips up or down from where they are when he stands, and forward; his chest bent
    -- forward, turned to his right, leaning to his right; his head bowed.
    lift: number,
    ahead: number,
    lean: number,
    twist: number,
    sway: number,
    bow: number,
    -- Each fist: the way from him, how far out, and how high. Then which way its sword
    -- points, and how the edge is turned: 0 hangs down, 90 to the left of where it
    -- points, -90 to the right.
    rYaw: number,
    rOut: number,
    rUp: number,
    rWay: number,
    rPitch: number,
    rRoll: number,
    lYaw: number,
    lOut: number,
    lUp: number,
    lWay: number,
    lPitch: number,
    lRoll: number,
    -- How far his feet have left the stone (0 stands, 1 hangs), and how far he has gone
    -- over to diving, head first (his swords go with it).
    fly: number,
    dive: number,
    -- His wings: how much of each of the poses they have.
    wFold: number,
    wHalf: number,
    wHover: number,
    wGust: number,
    wDive: number,
    wSpread: number,
}

export type Stage = "Tell" | "Strike" | "Recover"

export type StepShape = {
    -- Drawn back at the end of the tell, and where the blow ends.
    wind: Key,
    hit: Key,
}

local WardenStormMoves = {}

-- The wing poses each weight stands for.
WardenStormMoves.Wings = table.freeze({
    { weight = "wFold", pose = "Folded" :: WardenStormRig.PoseName },
    { weight = "wHalf", pose = "Half" :: WardenStormRig.PoseName },
    { weight = "wHover", pose = "Hover" :: WardenStormRig.PoseName },
    { weight = "wGust", pose = "Gust" :: WardenStormRig.PoseName },
    { weight = "wDive", pose = "Dive" :: WardenStormRig.PoseName },
    { weight = "wSpread", pose = "Behold" :: WardenStormRig.PoseName },
}) :: { { weight: string, pose: WardenStormRig.PoseName } }

-- Between attacks he hangs just off the stone, his swords trailing behind him.
local READY: Key = table.freeze({
    lift = 0,
    ahead = 0,
    lean = 5,
    twist = 0,
    sway = 0,
    bow = 8,
    rYaw = 66,
    rOut = 6.4,
    rUp = 11.6,
    rWay = 132,
    rPitch = -16,
    rRoll = 0,
    lYaw = -66,
    lOut = 6.4,
    lUp = 11.6,
    lWay = -132,
    lPitch = -16,
    lRoll = 0,
    fly = 0.55,
    dive = 0,
    wFold = 0,
    wHalf = 0.25,
    wHover = 0.75,
    wGust = 0,
    wDive = 0,
    wSpread = 0,
})
WardenStormMoves.Ready = READY

local WEIGHTS = { "wFold", "wHalf", "wHover", "wGust", "wDive", "wSpread" }

-- A key is another with some of it changed. Naming any wing pose leaves out the rest.
local function key(changes: { [string]: number }, from: Key?): Key
    local made = table.clone((from or READY) :: any)
    for _, weight in WEIGHTS do
        if changes[weight] ~= nil then
            for _, other in WEIGHTS do
                made[other] = 0
            end
            break
        end
    end
    for name, value in changes do
        if made[name] == nil then
            error(`no such part of a key: {name}`)
        end
        made[name] = value
    end
    return table.freeze(made) :: Key
end

-- The same the other way round: his left for his right.
local function mirror(of: Key): Key
    local from = of :: any
    local made = table.clone(from)
    made.twist, made.sway = -from.twist, -from.sway
    for _, name in { "Yaw", "Out", "Up", "Way", "Pitch", "Roll" } do
        local sign = if name == "Yaw" or name == "Way" or name == "Roll" then -1 else 1
        made[`r{name}`] = from[`l{name}`] * sign
        made[`l{name}`] = from[`r{name}`] * sign
    end
    return table.freeze(made) :: Key
end

-- His right sword, from behind him on his right all the way across.
local REAP_WIND = key({
    lift = -0.6,
    lean = 12,
    twist = 42,
    sway = 5,
    rYaw = 80,
    rOut = 7.6,
    rUp = 13,
    rWay = 134,
    rPitch = -14,
    rRoll = 90,
    lYaw = -46,
    lOut = 5.6,
    lUp = 12.6,
    lWay = -146,
    lPitch = -10,
    fly = 0.3,
    wGust = 0.6,
    wHover = 0.4,
})
local REAP_HIT = key({
    lift = -0.9,
    ahead = 1.8,
    lean = 20,
    twist = -36,
    sway = -4,
    rYaw = -36,
    rOut = 6.8,
    rUp = 11.4,
    rWay = -116,
    rPitch = -18,
    rRoll = 90,
    lYaw = -84,
    lOut = 7,
    lUp = 12.6,
    lWay = -150,
    lPitch = -14,
    fly = 0.3,
    wHover = 0.6,
    wSpread = 0.4,
})

-- Both raised over his head, then down in front of him, crossing.
local CROSS_WIND = key({
    lift = 1.6,
    lean = -12,
    bow = 4,
    rYaw = 34,
    rOut = 3.6,
    rUp = 22,
    rWay = -14,
    rPitch = 124,
    lYaw = -34,
    lOut = 3.6,
    lUp = 22,
    lWay = 14,
    lPitch = 124,
    fly = 0.7,
    wGust = 1,
})
local CROSS_HIT = key({
    lift = -2,
    ahead = 2,
    lean = 34,
    bow = 12,
    rYaw = 14,
    rOut = 7,
    rUp = 10.6,
    rWay = -20,
    rPitch = -18,
    lYaw = -14,
    lOut = 7,
    lUp = 10.6,
    lWay = 20,
    lPitch = -18,
    fly = 0,
    wSpread = 0.7,
    wHalf = 0.3,
})

-- Arms and wings flung wide.
local WIDE = key({
    lift = 0.6,
    lean = -12,
    bow = -16,
    rYaw = 88,
    rOut = 8.2,
    rUp = 17,
    rWay = 86,
    rPitch = 22,
    lYaw = -88,
    lOut = 8.2,
    lUp = 17,
    lWay = -86,
    lPitch = 22,
    fly = 1,
    wSpread = 1,
})

-- His swords held back out of the way of his other hands.
local HANDS_UP = key({
    lift = 1,
    lean = -10,
    bow = -4,
    rYaw = 104,
    rOut = 7,
    rUp = 14.6,
    rWay = 142,
    rPitch = 6,
    lYaw = -104,
    lOut = 7,
    lUp = 14.6,
    lWay = -142,
    lPitch = 6,
    fly = 0.7,
    wGust = 0.8,
    wHover = 0.2,
})
local HANDS_DOWN =
    key({ lift = -4.8, ahead = 1.4, lean = 42, bow = -8, fly = 0, wSpread = 0.6, wHover = 0.4 }, HANDS_UP)

local DIVE = key({ lean = 0, bow = 0, fly = 1, dive = 1, wDive = 1 })

local shapes: { [string]: { StepShape } } = {
    TwinReaping = {
        { wind = REAP_WIND, hit = REAP_HIT },
        -- His left goes the other way, while his right waits where it ended.
        {
            wind = key({
                lean = 14,
                twist = -46,
                sway = -5,
                lYaw = -80,
                lOut = 7.6,
                lUp = 13.4,
                lWay = -134,
                lPitch = -12,
                lRoll = -90,
                rYaw = -26,
                rOut = 5.8,
                rUp = 10.6,
                rWay = -128,
            }, REAP_HIT),
            hit = key({
                lean = 20,
                twist = 34,
                sway = 4,
                lYaw = 34,
                lOut = 6.8,
                lUp = 12.4,
                lWay = 116,
                lPitch = -18,
                lRoll = -90,
                rYaw = -22,
                rOut = 5.6,
                rUp = 10,
                rWay = -124,
            }, REAP_HIT),
        },
        -- Crossed in front of him, and both flung open.
        {
            wind = key({
                lift = -1.6,
                lean = 26,
                bow = 18,
                rYaw = -26,
                rOut = 5.4,
                rUp = 11,
                rWay = -122,
                rPitch = -8,
                rRoll = -90,
                lYaw = 26,
                lOut = 6.4,
                lUp = 12.8,
                lWay = 122,
                lPitch = -8,
                lRoll = 90,
                fly = 0.2,
                wFold = 0.5,
                wHalf = 0.5,
            }),
            hit = key({
                lift = 0.2,
                ahead = 1.4,
                lean = -2,
                bow = 0,
                rYaw = 76,
                rOut = 8,
                rUp = 12.4,
                rWay = 120,
                rPitch = -17,
                rRoll = -90,
                lYaw = -76,
                lOut = 8,
                lUp = 12.4,
                lWay = -120,
                lPitch = -17,
                lRoll = 90,
                fly = 0.2,
                wSpread = 1,
            }),
        },
        { wind = CROSS_WIND, hit = CROSS_HIT },
    },
    -- Down on the stone, then up like a shot; and head first out of the clouds.
    FallingStar = {
        {
            wind = key({
                lift = -3,
                lean = 26,
                bow = 24,
                rYaw = 74,
                rOut = 6.4,
                rUp = 9.4,
                rWay = 150,
                rPitch = -6,
                lYaw = -74,
                lOut = 6.4,
                lUp = 9.4,
                lWay = -150,
                lPitch = -6,
                fly = 0,
                wGust = 1,
            }),
            hit = key({
                lift = 0.8,
                lean = -8,
                bow = -24,
                rYaw = 70,
                rOut = 5,
                rUp = 10,
                rWay = 140,
                rPitch = -62,
                lYaw = -70,
                lOut = 5,
                lUp = 10,
                lWay = -140,
                lPitch = -62,
                fly = 1,
                wHalf = 1,
            }),
        },
        { wind = DIVE, hit = DIVE },
    },
    -- Up and back as his wings lift, then one beat of them.
    WingGale = {
        {
            wind = key({
                lift = 0.8,
                lean = -14,
                bow = 0,
                rYaw = 92,
                rOut = 7.4,
                rUp = 11,
                rWay = 112,
                rPitch = -34,
                lYaw = -92,
                lOut = 7.4,
                lUp = 11,
                lWay = -112,
                lPitch = -34,
                fly = 1,
                wGust = 1,
            }),
            hit = key({
                lift = -0.4,
                ahead = 1.4,
                lean = 24,
                bow = 10,
                rYaw = 62,
                rOut = 7.6,
                rUp = 13,
                rWay = 74,
                rPitch = -22,
                lYaw = -62,
                lOut = 7.6,
                lUp = 13,
                lWay = -74,
                lPitch = -22,
                fly = 1,
                wSpread = 1,
            }),
        },
    },
    Lightning = {
        { wind = REAP_WIND, hit = REAP_HIT },
        { wind = mirror(REAP_WIND), hit = mirror(REAP_HIT) },
        { wind = CROSS_WIND, hit = CROSS_HIT },
    },
    Judgement = {
        { wind = WIDE, hit = key({ lean = -16, bow = -22, rPitch = 34, lPitch = 34 }, WIDE) },
    },
    Hands = {
        { wind = HANDS_UP, hit = HANDS_DOWN },
        { wind = key({ twist = 10 }, HANDS_UP), hit = key({ twist = 6 }, HANDS_DOWN) },
        { wind = key({ twist = -10 }, HANDS_UP), hit = key({ twist = -6 }, HANDS_DOWN) },
    },
    -- His free hands lifted over you, and brought down; then the swords.
    Kneel = {
        {
            wind = key({ lift = 1, lean = -8, bow = 4, fly = 0.7, wGust = 0.7, wHover = 0.3 }),
            hit = key({ lift = -0.6, lean = 18, bow = 20, fly = 0.4, wSpread = 1 }),
        },
        { wind = CROSS_WIND, hit = CROSS_HIT },
    },
}
WardenStormMoves.shapes = shapes

-- Open, after an attack: down on the stone, leaning on his swords, his wings low.
local SPENT = key({
    lift = -1.8,
    ahead = 0.6,
    lean = 22,
    bow = 24,
    rYaw = 40,
    rOut = 6.4,
    rUp = 10.4,
    rWay = 36,
    rPitch = -26,
    lYaw = -40,
    lOut = 6.4,
    lUp = 10.4,
    lWay = -36,
    lPitch = -26,
    fly = 0,
    wHalf = 0.8,
    wFold = 0.2,
})
-- And after his fall: both swords deep in the stone.
local STUCK = key({
    lift = -4.2,
    ahead = 1,
    lean = 36,
    bow = 26,
    rYaw = 26,
    rOut = 6.6,
    rUp = 10,
    rWay = 14,
    rPitch = -38,
    lYaw = -26,
    lOut = 6.6,
    lUp = 10,
    lWay = -14,
    lPitch = -38,
    fly = 0,
    wSpread = 0.4,
    wHalf = 0.6,
})
-- Beaten.
WardenStormMoves.Fallen = key({
    lift = -5.4,
    lean = 34,
    bow = 40,
    rYaw = 30,
    rOut = 5.6,
    rUp = 9.6,
    rWay = 24,
    rPitch = -36,
    lYaw = -58,
    lOut = 4.6,
    lUp = 8.4,
    lWay = -76,
    lPitch = -18,
    fly = 0,
    wFold = 0.6,
    wHalf = 0.4,
})

local function smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

function WardenStormMoves.mix(a: Key, b: Key, k: number): Key
    local made: any = {}
    local from, to = a :: any, b :: any
    for name, value in from do
        made[name] = value + (to[name] - value) * k
    end
    return made :: Key
end

-- How far through its swing a blade is, `k` (0 to 1) through the blow.
function WardenStormMoves.swing(k: number): number
    return math.clamp(k, 0, 1) ^ 1.35
end

-- From the grip to the middle of the blade.
local BLADE_MIDDLE = 15

-- Which way the middle of the blade in that hand is from him (degrees: 0 straight ahead,
-- 90 to his right, up to 180 either way), and how far out along the ground.
function WardenStormMoves.blade(at: Key, arm: "R" | "L"): (number, number)
    local yaw = math.rad(if arm == "R" then at.rYaw else at.lYaw)
    local fist = if arm == "R" then at.rOut else at.lOut
    local way = math.rad(if arm == "R" then at.rWay else at.lWay)
    local out = BLADE_MIDDLE * math.cos(math.rad(if arm == "R" then at.rPitch else at.lPitch))
    local side = math.sin(yaw) * fist + math.sin(way) * out
    local ahead = math.cos(yaw) * fist + at.ahead + math.cos(way) * out
    return math.deg(math.atan2(side, ahead)), math.sqrt(side * side + ahead * ahead)
end

-- His shape `k` (0 to 1) of the way through a stage of a step.
function WardenStormMoves.at(move: string, step: number, stage: Stage, k: number): Key
    local steps: { StepShape }? = shapes[move]
    if steps == nil or step < 1 or step > #steps then
        return READY
    end
    local shape = steps[step]
    if stage == "Tell" then
        local from = if step > 1 then steps[step - 1].hit else READY
        -- Drawn back early in the tell, then held, still drawing a little.
        return WardenStormMoves.mix(from, shape.wind, 0.92 * smooth(k / 0.6) + 0.08 * math.clamp(k, 0, 1))
    elseif stage == "Strike" then
        return WardenStormMoves.mix(shape.wind, shape.hit, WardenStormMoves.swing(k))
    end
    -- Spent: he sinks on his swords, stays there, and gathers himself at the end.
    local down = if move == "FallingStar" then STUCK else SPENT
    local sunk = WardenStormMoves.mix(shape.hit, down, smooth(k / (if move == "FallingStar" then 0.05 else 0.3)))
    return WardenStormMoves.mix(sunk, READY, smooth((k - 0.74) / 0.26))
end

return table.freeze(WardenStormMoves)
