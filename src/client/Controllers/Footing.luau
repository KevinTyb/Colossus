--!strict

--[[
    How a big boss gets about on its feet (or, like the Scrap King, on its fists). One that rests
    on the floor stays where it is in the world while the body goes past it; when it is too far
    from where it belongs, it is lifted and set down further on, one after the other. In a blow a
    fist goes where the blow wants it instead.

    Places are in the world, in studs of a body of the usual size (the actor divides by its size).
]]

export type Gait = {
    -- Further than this from where it belongs it is lifted; further than that both may be.
    liftedAt: number,
    bothAt: number,
    -- How long it is in the air, standing and at full speed, what that speed is, and how high it
    -- goes.
    airSlow: number,
    airFast: number,
    fast: number,
    airHigh: number,
}

export type Limb = {
    at: Vector3,
    yaw: CFrame,
    -- 0 on the floor, 1 in a blow.
    free: number,
    isDown: boolean,
    -- In the air from one place to the next: since when, for how long, how high, and where from.
    airAt: number?,
    airFor: number,
    airHigh: number,
    from: Vector3,
    flattens: number,
}

local Footing = {}

-- It is set down this much further on, in seconds of the way.
local AHEAD = 0.16
-- How fast a fist in a blow follows it (a share a second), and how fast it turns.
-- (And how fast it lies flat once it is down, thrown down and set down.)
local FOLLOWS, TURNS, FLATTENS, SETTLES = 42, 16, 34, 9
-- What comes down hard lies where it came down. What is only set down is brought to where it
-- belongs, if that is further than this: for so long, and so high.
local SETS_DOWN, SET_FOR, SET_HIGH = 0.25, 0.22, 0.25
local SNAP = 30

function Footing.new(at: Vector3, yaw: CFrame): Limb
    return {
        at = at,
        yaw = yaw,
        free = 0,
        isDown = true,
        airAt = nil,
        airFor = 0,
        airHigh = 0,
        from = at,
        flattens = SETTLES,
    }
end

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

--[[
    One frame. `goal` is where it belongs now, `high` how far that is over the floor. Returns how
    hard it has just come down (0: it hasn't).
]]
function Footing.update(
    limb: Limb,
    other: Limb,
    gait: Gait,
    now: number,
    dt: number,
    goal: Vector3,
    high: number,
    velocity: Vector3,
    yaw: CFrame
): number
    if (goal - limb.at).Magnitude > SNAP then
        limb.at, limb.yaw, limb.airAt, limb.isDown = goal, yaw, nil, high <= 0.05
        return 0
    end
    if high > 0.05 then
        limb.isDown, limb.airAt = false, nil
        -- (It comes off the floor slowly.)
        limb.at = limb.at:Lerp(goal, 1 - math.exp(-dt * FOLLOWS * (0.15 + 0.85 * limb.free)))
        limb.free += (1 - limb.free) * (1 - math.exp(-dt * TURNS))
        limb.yaw = yaw
        return 0
    end
    limb.free *= math.exp(-dt * limb.flattens)
    if not limb.isDown then
        local off = goal - limb.at
        limb.isDown, limb.yaw = true, yaw
        local isThrown = off.Y < -1
        limb.flattens = if isThrown then FLATTENS else SETTLES
        if not isThrown and flat(off).Magnitude > SETS_DOWN then
            limb.airAt, limb.from, limb.airFor, limb.airHigh = now, limb.at, SET_FOR, SET_HIGH
            return 0
        end
        limb.airAt, limb.at = nil, goal
        return if isThrown then 1 else 0.4
    end
    local airAt = limb.airAt
    local speed = flat(velocity).Magnitude
    if airAt == nil then
        local off = flat(goal + velocity * AHEAD - limb.at).Magnitude
        if off > gait.liftedAt and (other.airAt == nil or off > gait.bothAt) then
            limb.airAt, limb.from, limb.airHigh = now, limb.at, gait.airHigh
            limb.airFor = gait.airSlow + (gait.airFast - gait.airSlow) * math.min(speed / gait.fast, 1)
        else
            limb.at = Vector3.new(limb.at.X, goal.Y, limb.at.Z)
        end
        return 0
    end
    local k = math.clamp((now - airAt) / limb.airFor, 0, 1)
    local along = k * k * (3 - 2 * k)
    local to = goal + flat(velocity) * AHEAD
    -- (Quick off the floor, and it is thrown down more than set down.)
    limb.at = limb.from:Lerp(to, along) + Vector3.yAxis * math.sin(math.pi * k ^ 0.8) * limb.airHigh
    limb.yaw = limb.yaw:Lerp(yaw, 1 - math.exp(-dt * 14))
    if k >= 1 then
        limb.airAt = nil
        limb.at = to
        return 0.3 + 0.3 * math.min(speed / gait.fast, 1)
    end
    return 0
end

return Footing
