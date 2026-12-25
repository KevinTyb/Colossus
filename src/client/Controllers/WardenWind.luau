--!strict

--[[
    The tornado round the Warden's field (Kevin's idea, 25 Dec 2026): the field is the
    still eye of it. Drawn on this screen only, all of it circling the same way:
    - a wall of dark cloud, wider the higher it goes,
    - long pale streaks of wind racing round in front of it,
    - broken stone carried along.

    It turns slowly at first and faster as the fight goes on (`fury`, 0 to 1). A phone
    draws half as much, and a player whose device asks for reduced motion gets a slow,
    thin one.
]]

local SkyParts = require(script.Parent.SkyParts)

local hex = Color3.fromHex

-- How fast it all turns at the start of the fight, as a share of its full speed.
local PACE_LEAST = 0.45
local PACE_REDUCED = 0.35
-- The funnel opens out by this much for each stud up.
local FLARE = 0.32

-- The cloud wall: rings of emitters whose puffs are thrown along the ring and pulled
-- back in, so they follow it round. (`turn`: radians a second at full speed.)
local WALL_TURN = 0.34
local WALL_SECONDS = 2.8
local WALL_RINGS = {
    { radius = 430, height = 15, from = 70, to = 125 },
    { radius = 505, height = 170, from = 90, to = 155 },
    { radius = 610, height = 370, from = 120, to = 195 },
}
local WALL_EMITTERS = 7

local STREAKS = 36
local RUBBLE = 28

type Rider = {
    -- Where on the ring it is at the start, how far out and how high, and how fast it
    -- goes round (radians a second at full speed).
    angle: number,
    radius: number,
    height: number,
    turn: number,
    -- It rises and sinks by this much as it goes.
    sway: number,
    -- Rubble tumbles about these (radians a second); streaks don't.
    tumble: Vector3,
}

export type Wind = {
    centre: CFrame,
    parts: { BasePart },
    riders: { Rider },
    trails: { Trail },
    emitters: { ParticleEmitter },
    clock: number,
    -- The strength the trails were last drawn at.
    drawnAt: number,
    -- Whether the cloud wall is being fed.
    blowing: boolean,
}

local WardenWind = {}

local function lerp(a: number, b: number, k: number): number
    return a + (b - a) * k
end

-- Out from the middle, and along the way it turns, at an angle round the ring.
local function outward(angle: number): Vector3
    return Vector3.new(math.sin(angle), 0, math.cos(angle))
end

local function onward(angle: number): Vector3
    return Vector3.new(math.cos(angle), 0, -math.sin(angle))
end

-- Which way the wind blows at a point (world), for what drifts on the field.
function WardenWind.directionAt(wind: Wind, position: Vector3): Vector3
    local from = wind.centre:PointToObjectSpace(position)
    return wind.centre:VectorToWorldSpace(onward(math.atan2(from.X, from.Z)))
end

local function buildWall(centre: CFrame, folder: Instance): { ParticleEmitter }
    local emitters: { ParticleEmitter } = {}
    for r, ring in WALL_RINGS do
        local speed = ring.radius * WALL_TURN
        for i = 1, WALL_EMITTERS do
            -- Each ring starts part way round from the one below.
            local angle = (i + r / #WALL_RINGS) / WALL_EMITTERS * math.pi * 2
            local at = outward(angle) * ring.radius + Vector3.new(0, ring.height, 0)
            local place = centre * CFrame.lookAt(at, at + onward(angle))
            local part = SkyParts.quiet("WardenFunnel", Vector3.new(70, 90, 1), place, folder)
            local emitter = Instance.new("ParticleEmitter")
            emitter.Texture = SkyParts.Smoke
            emitter.Color = ColorSequence.new(hex("#454056"), hex("#282433"))
            emitter.LightEmission = 0
            emitter.LightInfluence = 0.65
            emitter.Size = NumberSequence.new(ring.from, ring.to)
            emitter.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.3, 0.45),
                NumberSequenceKeypoint.new(0.7, 0.5),
                NumberSequenceKeypoint.new(1, 1),
            })
            emitter.EmissionDirection = Enum.NormalId.Front
            emitter.Speed = NumberRange.new(speed * 0.92, speed * 1.08)
            emitter.SpreadAngle = Vector2.new(3, 3)
            -- What holds something moving at this speed on a ring this wide.
            emitter.Acceleration = centre:VectorToWorldSpace(outward(angle)) * -(speed * speed / ring.radius)
            emitter.Lifetime = NumberRange.new(WALL_SECONDS * 0.85, WALL_SECONDS * 1.1)
            emitter.Rotation = NumberRange.new(0, 360)
            emitter.RotSpeed = NumberRange.new(-14, 14)
            emitter.Rate = 1.3 * SkyParts.share()
            emitter.Parent = part
            table.insert(emitters, emitter)
        end
    end
    return emitters
end

-- A streak is a soft ribbon left behind an unseen part as it races round. It stands
-- upright, so it faces whoever is inside the ring.
local function buildStreak(height: number, rng: Random, folder: Instance): (Part, Trail)
    local part = SkyParts.quiet("WardenStreak", Vector3.one, CFrame.identity, folder)
    local half = rng:NextNumber(3, 9) + height * 0.03
    local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
    top.Position = Vector3.new(0, half, 0)
    bottom.Position = Vector3.new(0, -half, 0)
    top.Parent, bottom.Parent = part, part
    local trail = Instance.new("Trail")
    trail.Attachment0 = top
    trail.Attachment1 = bottom
    trail.Texture = SkyParts.Smoke
    trail.TextureMode = Enum.TextureMode.Stretch
    trail.Color = ColorSequence.new(hex("#A6A0C0"), hex("#6A647E"))
    trail.LightEmission = 0.25
    trail.LightInfluence = 0.5
    trail.Lifetime = rng:NextNumber(1.4, 2.6)
    trail.MinLength = 6
    trail.WidthScale = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.2),
        NumberSequenceKeypoint.new(0.25, 1),
        NumberSequenceKeypoint.new(1, 0.5),
    })
    trail.Parent = part
    return part, trail
end

-- A broken slab, long gone from whatever it was.
local function buildRubble(rng: Random, folder: Instance): BasePart
    local part: BasePart = if rng:NextNumber() < 0.6 then Instance.new("WedgePart") else Instance.new("Part")
    local size = rng:NextNumber(4, 15)
    part.Name = "WardenRubble"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Slate
    part.Color = if rng:NextNumber() < 0.5 then hex("#3A3640") else hex("#292530")
    part.Size = Vector3.new(size * rng:NextNumber(0.3, 0.5), size, size * rng:NextNumber(0.6, 1.3))
    part.Parent = folder
    return part
end

-- Builds it round `centre`, the middle of the field on the ground.
function WardenWind.build(centre: CFrame, folder: Instance): Wind
    local rng = Random.new(1225)
    local share = SkyParts.share()
    local wind: Wind = {
        centre = centre,
        parts = {},
        riders = {},
        trails = {},
        emitters = buildWall(centre, folder),
        clock = 0,
        drawnAt = -1,
        blowing = true,
    }
    local streaks = math.round(STREAKS * share)
    for i = 1, streaks do
        -- Most of them low, where they pass behind him.
        local height = 8 + 400 * ((i - 1) / streaks) ^ 1.7
        local part, trail = buildStreak(height, rng, folder)
        table.insert(wind.parts, part)
        table.insert(wind.trails, trail)
        table.insert(wind.riders, {
            angle = rng:NextNumber(0, math.pi * 2),
            radius = rng:NextNumber(352, 400) + height * FLARE,
            height = height,
            turn = rng:NextNumber(0.75, 1.15),
            sway = rng:NextNumber(4, 10) + height * 0.06,
            tumble = Vector3.zero,
        })
    end
    for _ = 1, math.round(RUBBLE * share) do
        local height = 14 + 300 * rng:NextNumber() ^ 1.6
        table.insert(wind.parts, buildRubble(rng, folder))
        table.insert(wind.riders, {
            angle = rng:NextNumber(0, math.pi * 2),
            radius = rng:NextNumber(355, 430) + height * FLARE,
            height = height,
            turn = rng:NextNumber(0.42, 0.7),
            sway = rng:NextNumber(6, 22),
            tumble = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3)),
        })
    end
    return wind
end

-- Moves it on by `dt`. `fury` (0 to 1) is how hard it blows; `reduced` slows and thins it.
-- `calm` (0 to 1) is how far it has died down: at 1 there is none of it.
function WardenWind.update(wind: Wind, dt: number, fury: number, reduced: boolean, calm: number)
    if calm >= 1 and wind.drawnAt == 0 then
        return
    end
    local pace = lerp(PACE_LEAST, 1, fury) * (if reduced then PACE_REDUCED else 1)
    wind.clock += dt * pace
    local t = wind.clock
    local frames: { CFrame } = table.create(#wind.parts)
    for i, rider in wind.riders do
        local angle = rider.angle + rider.turn * t
        local up = rider.height + rider.sway * math.sin(t * 0.6 + rider.angle * 3)
        local at = outward(angle) * rider.radius + Vector3.new(0, up, 0)
        local turn = rider.tumble * t
        frames[i] = wind.centre * CFrame.lookAt(at, at + onward(angle)) * CFrame.Angles(turn.X, turn.Y, turn.Z)
    end
    workspace:BulkMoveTo(wind.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

    -- The cloud wall stops feeding itself as soon as the wind drops.
    if wind.blowing ~= (calm == 0) then
        wind.blowing = calm == 0
        for _, emitter in wind.emitters do
            emitter.Enabled = wind.blowing
        end
    end
    local strength = lerp(0.35, 0.65, fury) * (if reduced then 0.5 else 1) * (1 - calm)
    if math.abs(strength - wind.drawnAt) > 0.02 or (strength == 0 and wind.drawnAt ~= 0) then
        wind.drawnAt = strength
        local seen = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.2, 1 - strength),
            NumberSequenceKeypoint.new(1, 1),
        })
        for _, trail in wind.trails do
            trail.Transparency = seen
        end
        for _, emitter in wind.emitters do
            emitter.TimeScale = pace
        end
        for _, part in wind.parts do
            if part.Name == "WardenRubble" then
                part.Transparency = calm
            end
        end
    end
end

return WardenWind
