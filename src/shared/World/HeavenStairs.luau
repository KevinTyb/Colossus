--!strict

--[[
    The stairs of light (M4, docs 18-Echo.md): where they stand on the Warden's field, and
    how they grow. Pure: tested in Lune.

    Kevin's call (26 Dec 2026): once the Warden is beaten and there is light on the field,
    heavenly stairs appear, one step after another, and lead up into the sky. At the top the
    player is asked whether to visit the sanctuary (World/Sanctuary).

    They begin just behind where he stood, go up away from the Vault door, and bend round to
    the right in one great curve, all of it inside the field's unseen walls. Everything here
    is in the field's own frame (World/WardenArena): its middle on the ground, the door at +Z.
]]

local HeavenStairs = {}

HeavenStairs.Steps = 130
-- Each step is this much higher than the last.
HeavenStairs.Rise = 1
HeavenStairs.Width = 14
-- Steps to each straight piece of what you really walk on, under the ones you see.
HeavenStairs.PerRamp = 5
-- How long the flat part at the top is, and how far along it the gate stands. It is one step
-- higher than the last.
HeavenStairs.Landing = 18
HeavenStairs.GateAt = 12.6

-- The curve: part of a ring this wide, this far round, from here.
local RADIUS = 100
local TURN = 2.2
local FOOT_Z = -34

-- How much of the growing one step takes, the rest being how long it waits its turn.
local STEP_SHARE = 0.12

-- A place on the way up: where, how high, and which way it leads (the turn about Y that makes
-- -Z point up the stairs).
export type Place = { x: number, y: number, z: number, yaw: number }

local function along(k: number): Place
    local round = TURN * k
    return {
        x = RADIUS - RADIUS * math.cos(round),
        y = HeavenStairs.Steps * HeavenStairs.Rise * k,
        z = FOOT_Z - RADIUS * math.sin(round),
        yaw = -round,
    }
end

-- The middle of the way, this share of the way up (0 the foot, 1 the top).
function HeavenStairs.along(k: number): Place
    return along(math.clamp(k, 0, 1))
end

-- The top of one step, from 1.
function HeavenStairs.step(index: number): Place
    local place = along((index - 0.5) / HeavenStairs.Steps)
    place.y = index * HeavenStairs.Rise
    return place
end

-- How deep a step is, where they lie furthest apart.
function HeavenStairs.depth(): number
    return (RADIUS + HeavenStairs.Width / 2) * TURN / HeavenStairs.Steps
end

function HeavenStairs.ramps(): number
    return math.ceil(HeavenStairs.Steps / HeavenStairs.PerRamp)
end

-- The two ends of one straight piece, from 1.
function HeavenStairs.ramp(index: number): (Place, Place)
    local share = HeavenStairs.PerRamp / HeavenStairs.Steps
    return along((index - 1) * share), along(math.min(index * share, 1))
end

-- The middle of the flat part at the top, the gate of light further along it, and the edge of it
-- where the stairs arrive.
function HeavenStairs.landing(): (Place, Place, Place)
    local top = along(1)
    top.y += HeavenStairs.Rise
    -- Straight on from the last step.
    local ahead = -TURN
    local function on(studs: number): Place
        return { x = top.x - math.sin(ahead) * studs, y = top.y, z = top.z - math.cos(ahead) * studs, yaw = ahead }
    end
    return on(HeavenStairs.Landing / 2), on(HeavenStairs.GateAt), on(0)
end

local function smooth(from: number, to: number, x: number): number
    local k = math.clamp((x - from) / (to - from), 0, 1)
    return k * k * (3 - 2 * k)
end

-- How far they have grown (0 to 1), this share of the time in: gathering pace at first, and
-- slowing for the last of them.
function HeavenStairs.growth(share: number): number
    local x = math.clamp(share, 0, 1)
    return 0.45 * x + 0.55 * smooth(0, 1, x)
end

-- How far one step has come out of the light, when the whole has grown this far.
function HeavenStairs.shown(index: number, grown: number): number
    local starts = (index - 1) / (HeavenStairs.Steps - 1) * (1 - STEP_SHARE)
    return smooth(starts, starts + STEP_SHARE, grown)
end

return table.freeze(HeavenStairs)
