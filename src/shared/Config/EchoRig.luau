--!strict

--[[
    Echo's skeleton and poses (M4, docs 18-Echo.md), from its Blender file: change them there.
    The client (EchoArt) moves ReplicatedStorage.Art.Echo with them.

    Studs and degrees, on Roblox's axes: +X is its own right, +Y up, and it faces -Z. Every
    piece has a joint of its own at its pivot. A joint sits at its place in its parent, and is
    then turned by CFrame.Angles(x, y, z). "Root" is the ground between its feet.

    Its left side is the broken one: the cracked eye, and more mended feathers. The iron leg
    and the tuft that has snapped off are on its right.
]]

local EchoMoves = require("../World/EchoMoves")

local EchoRig = {}

-- Every piece's name in the art starts with this.
EchoRig.Prefix = "VV_EC_"

export type Joint = {
    name: string,
    parent: string,
    at: { number },
    -- Eyes look a little to the side, always.
    yaw: number,
}

local function joint(name: string, parent: string, x: number, y: number, z: number, yaw: number?): Joint
    return table.freeze({ name = name, parent = parent, at = table.freeze({ x, y, z }), yaw = yaw or 0 })
end

-- Parents first.
local joints: { Joint } = {
    joint("Body", "Root", 0, 0.386, 0),
    joint("Head", "Body", 0, 0.315, 0),
    joint("EyeL", "Head", -0.172, 0.244, -0.298, 11.5),
    joint("EyeR", "Head", 0.172, 0.244, -0.298, -11.5),
    joint("EyeL_Glow", "EyeL", 0, 0, 0),
    joint("EyeR_Glow", "EyeR", 0, 0, 0),
    joint("LidL", "EyeL", 0, 0, 0),
    joint("LidR", "EyeR", 0, 0, 0),
    joint("Core_Glow", "Body", 0, 0, 0),
    joint("Tail", "Body", 0, -0.202, 0.168),
    joint("FootL", "Body", -0.109, -0.252, -0.017),
    joint("FootR", "Body", 0.109, -0.252, -0.017),
    joint("WingR_1", "Body", 0.244, 0.168, 0.025),
    joint("WingR_2", "WingR_1", 0.26, 0, -0.029),
    joint("WingR_3", "WingR_2", 0.302, 0, 0.029),
    joint("WingL_1", "Body", -0.244, 0.168, 0.025),
    joint("WingL_2", "WingL_1", -0.26, 0, -0.029),
    joint("WingL_3", "WingL_2", -0.302, 0, 0.029),
}
EchoRig.joints = table.freeze(joints)

-- The feather-shaped hole in its back, on its body.
EchoRig.keyhole = table.freeze({ y = 0.073, z = 0.259 })

type Angles = { number }

-- Each part of its right wing, from its shoulder out. (Its left one is the mirror image.)
local AWAKE: { Angles } = { { -46, -76, 0 }, { 0, 172, 0 }, { 0, -172, -22 } }
local ASLEEP: { Angles } = { { -46, -78, 0 }, { 0, 173, 0 }, { 0, -173, -22 } }
local OPEN: { Angles } = { { -8, -38, 26 }, { 0, 46, -4 }, { 0, -34, -2 } }
local FLYING: { Angles } = { { -22, 6, 20 }, { 0, 6, -7 }, { 0, 4, -8 } }
-- How much of a beat each part does, and how far behind the one before it is (beats), so
-- that a beat runs out along the wing.
local BEAT: { number } = { 0.72, 0.34, 0.3 }
local BEHIND = 0.09

local function between(a: number, b: number, k: number): number
    return a + (b - a) * k
end

--[[
    The turn of part 1, 2 or 3 of a wing. The angles go from one pose to the next, and not the
    turns themselves: folded, two of the joints are nearly half round, and would take the short
    way through its body.
]]
function EchoRig.wing(
    part: number,
    isLeft: boolean,
    open: number,
    sag: number,
    flight: number,
    beats: number,
    much: number
): (number, number, number)
    local at: { number } = { 0, 0, 0 }
    for i = 1, 3 do
        local folded = between(AWAKE[part][i], ASLEEP[part][i], sag)
        at[i] = between(between(folded, OPEN[part][i], open), FLYING[part][i], flight)
    end
    at[3] += EchoMoves.flap(beats - BEHIND * (part - 1)) * BEAT[part] * flight * much
    if isLeft then
        return at[1], -at[2], -at[3]
    end
    return at[1], at[2], at[3]
end

-- Degrees about X: its body, its tail and its feet, and how much of the body's lean its neck
-- takes back.
function EchoRig.lean(sag: number, flight: number): (number, number, number, number)
    local body = between(4 * sag, -30, flight)
    local tail = between(4 + 4 * sag, -30, flight)
    local feet = between(-4 * sag, 62, flight)
    return body, tail, feet, 26 * flight
end

-- Asleep: how far its body and its head have sunk (studs), and how far its head hangs
-- (degrees).
EchoRig.sinks = table.freeze({ body = 0.025, head = 0.063, nods = 19 })

return table.freeze(EchoRig)
