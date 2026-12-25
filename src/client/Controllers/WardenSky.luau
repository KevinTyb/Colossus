--!strict

--[[
    The weather on the Warden's field, drawn on this screen only (WardenArenaController
    decides when): banks of fog round its edges, a low mist over the stone, storm cloud
    turning far overhead round an open eye, ash drifting up, and the lightning itself.
    The tornado round it all is WardenWind.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WardenArena = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("WardenArena"))

local SkyParts = require(script.Parent.SkyParts)

local hex = Color3.fromHex
local BOLT = hex("#E4E9FF")
-- How high the clouds hang over the field.
local CLOUD_HEIGHT = 780
-- How fast they turn round its eye (radians a second).
local CLOUD_TURN = 0.045

export type Sky = {
    -- WeatherController leaves the lights in a folder of this name alone.
    folder: Folder,
    centre: CFrame,
    -- The light thrown inside the clouds.
    glow: ParticleEmitter,
    glowPart: BasePart,
    -- What drifts round the camera, and how far over the stone.
    drifting: { { part: BasePart, height: number } },
    -- What goes when the storm does: the cloud, the fog and the ash.
    storm: { ParticleEmitter },
    bolt: { BasePart },
}

local WardenSky = {}

type Puffs = {
    color: Color3,
    colorEnd: Color3,
    from: number,
    to: number,
    -- How see-through at its thickest: 0 solid, 1 nothing.
    thin: number,
    lifetime: NumberRange,
    speed: NumberRange,
    spread: number,
    rate: number,
    influence: number,
}

-- Slow, soft banks of smoke or fog off a part. Lit by the night, so a flash lights them.
local function puffs(part: BasePart, look: Puffs): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(look.color, look.colorEnd)
    emitter.LightEmission = 0
    emitter.LightInfluence = look.influence
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, look.from),
        NumberSequenceKeypoint.new(1, look.to),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.25, look.thin),
        NumberSequenceKeypoint.new(0.7, look.thin + (1 - look.thin) * 0.15),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = look.lifetime
    emitter.Speed = look.speed
    emitter.SpreadAngle = Vector2.new(look.spread, look.spread)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-5, 5)
    emitter.EmissionDirection = Enum.NormalId.Top
    emitter.Rate = look.rate * SkyParts.share()
    emitter.Parent = part
    -- Already there when you arrive.
    emitter:Emit(math.ceil(emitter.Rate * look.lifetime.Max * 0.7))
    return emitter
end

-- Banks of pale fog all round the field, rolling in over its edges.
local function buildFog(centre: CFrame, folder: Folder, storm: { ParticleEmitter })
    local edge = WardenArena.HalfSize
    for side = 0, 3 do
        local along = centre * CFrame.Angles(0, side * math.pi / 2, 0)
        for i = -2, 2 do
            local at = along * CFrame.new(i * 100, -2, edge + 26)
            local bank = puffs(SkyParts.quiet("WardenFog", Vector3.new(100, 1, 40), at, folder), {
                color = hex("#4A4458"),
                colorEnd = hex("#2C2838"),
                from = 36,
                to = 74,
                thin = 0.5,
                lifetime = NumberRange.new(11, 16),
                speed = NumberRange.new(1.5, 4),
                spread = 55,
                rate = 0.5,
                influence = 0.7,
            })
            table.insert(storm, bank)
        end
    end
end

-- Storm cloud far overhead, black until a flash inside it, turning slowly round the
-- open eye over the field.
local function buildClouds(centre: CFrame, folder: Folder, storm: { ParticleEmitter })
    for i = 0, 11 do
        local angle = i * 2.4
        local out = 250 + (i % 3) * 190
        local away = Vector3.new(math.sin(angle), 0, math.cos(angle))
        local at = away * out + Vector3.new(0, CLOUD_HEIGHT + (i % 3) * 60, 0)
        local along = Vector3.new(away.Z, 0, -away.X)
        local place = centre * CFrame.lookAt(at, at + along)
        local speed = out * CLOUD_TURN
        local emitter = puffs(SkyParts.quiet("WardenCloud", Vector3.new(240, 1, 240), place, folder), {
            color = hex("#2A2638"),
            colorEnd = hex("#191624"),
            from = 130,
            to = 190,
            thin = 0.35,
            lifetime = NumberRange.new(16, 22),
            speed = NumberRange.new(speed * 0.8, speed * 1.2),
            spread = 6,
            rate = 0.25,
            influence = 1,
        })
        table.insert(storm, emitter)
        emitter.EmissionDirection = Enum.NormalId.Front
        -- Pulled in just enough to follow the turn.
        emitter.Acceleration = centre:VectorToWorldSpace(away) * -(speed * speed / out)
    end
end

local function buildGlow(centre: CFrame, folder: Folder): (ParticleEmitter, BasePart)
    local holder = SkyParts.quiet("WardenCloudGlow", Vector3.new(150, 30, 150), centre * CFrame.new(0, 760, 0), folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(hex("#C6CEFF"), hex("#6B70B8"))
    emitter.LightEmission = 1
    emitter.LightInfluence = 0
    emitter.Size = NumberSequence.new(150, 190)
    emitter.Lifetime = NumberRange.new(0.9, 1.5)
    emitter.Speed = NumberRange.new(0, 2)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.Rate = 0
    emitter.Parent = holder
    return emitter, holder
end

-- Ash drifting up out of the stone, wherever you stand.
local function buildAsh(folder: Folder, storm: { ParticleEmitter }): BasePart
    local part = SkyParts.quiet("WardenAsh", Vector3.new(110, 1, 110), CFrame.identity, folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(hex("#8A8294"), hex("#4A4452"))
    emitter.LightEmission = 0.15
    emitter.LightInfluence = 0.3
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.12, 0.05),
        NumberSequenceKeypoint.new(1, 0.28, 0.1),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.15, 0.2),
        NumberSequenceKeypoint.new(0.8, 0.35),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(7, 11)
    emitter.Speed = NumberRange.new(1.4, 3.4)
    emitter.SpreadAngle = Vector2.new(14, 14)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-40, 40)
    emitter.EmissionDirection = Enum.NormalId.Top
    emitter.Rate = 34 * SkyParts.share()
    emitter.Parent = part
    table.insert(storm, emitter)
    return part
end

-- A low mist lying on the stone, wherever you stand.
local function buildMist(folder: Folder): BasePart
    local part = SkyParts.quiet("WardenMist", Vector3.new(170, 1, 170), CFrame.identity, folder)
    puffs(part, {
        color = hex("#5A5468"),
        colorEnd = hex("#3A3546"),
        from = 13,
        to = 24,
        thin = 0.84,
        lifetime = NumberRange.new(7, 11),
        speed = NumberRange.new(0.2, 0.8),
        spread = 80,
        rate = 6,
        influence = 0.8,
    })
    return part
end

-- Builds it all round `centre`, the middle of the field on the ground.
function WardenSky.build(centre: CFrame): Sky
    local folder = Instance.new("Folder")
    folder.Name = "WardenNight"
    folder.Parent = workspace
    local storm: { ParticleEmitter } = {}
    buildFog(centre, folder, storm)
    buildClouds(centre, folder, storm)
    local glow, glowPart = buildGlow(centre, folder)
    return {
        folder = folder,
        centre = centre,
        glow = glow,
        glowPart = glowPart,
        drifting = {
            { part = buildAsh(folder, storm), height = 0.6 },
            { part = buildMist(folder), height = 1.5 },
        },
        storm = storm,
        bolt = {},
    }
end

-- The storm thins out and is gone (or already is, `atOnce`), or gathers again.
function WardenSky.still(sky: Sky, quiet: boolean, atOnce: boolean?)
    for _, emitter in sky.storm do
        emitter.Enabled = not quiet
        if quiet and atOnce then
            emitter:Clear()
        end
    end
end

function WardenSky.destroy(sky: Sky)
    sky.folder:Destroy()
    table.clear(sky.bolt)
end

-- Keeps the ash and the mist round the camera, drawn along by `gust`.
function WardenSky.follow(sky: Sky, eye: Vector3, gust: Vector3)
    for _, drift in sky.drifting do
        drift.part.Position = Vector3.new(eye.X, sky.centre.Position.Y + drift.height, eye.Z)
        local emitter = drift.part:FindFirstChildOfClass("ParticleEmitter")
        if emitter ~= nil then
            emitter.Acceleration = gust
        end
    end
end

local function clearBolt(sky: Sky)
    for _, part in sky.bolt do
        part:Destroy()
    end
    table.clear(sky.bolt)
end

-- The bolt dies away with its flash.
function WardenSky.fadeBolt(sky: Sky, bright: number)
    if #sky.bolt == 0 then
        return
    end
    if bright <= 0 then
        clearBolt(sky)
        return
    end
    for _, part in sky.bolt do
        part.Transparency = math.clamp(1 - bright * 1.6, 0, 1)
    end
end

-- One jagged line of light from `from` to `to` (field frame), in `count` pieces.
local function line(sky: Sky, from: Vector3, to: Vector3, count: number, width: number, stray: number, rng: Random)
    local last = from
    for i = 1, count do
        local at = from:Lerp(to, i / count)
        if i < count then
            at += Vector3.new(
                rng:NextNumber(-stray, stray),
                rng:NextNumber(-stray, stray) * 0.6,
                rng:NextNumber(-stray, stray)
            )
        end
        local a, b = sky.centre:PointToWorldSpace(last), sky.centre:PointToWorldSpace(at)
        local size = Vector3.new(width, width, (b - a).Magnitude + width)
        local part = SkyParts.quiet("WardenBolt", size, CFrame.lookAt((a + b) / 2, b), sky.folder)
        part.Material = Enum.Material.Neon
        part.Color = BOLT
        table.insert(sky.bolt, part)
        last = at
    end
end

local function glowAt(sky: Sky, at: Vector3, power: number)
    sky.glowPart.CFrame = sky.centre * CFrame.new(at)
    sky.glow.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.08, 1 - 0.75 * power),
        NumberSequenceKeypoint.new(1, 1),
    })
    sky.glow:Emit(3)
end

-- Lights the clouds from inside at `at` (field frame), with no bolt.
function WardenSky.kindle(sky: Sky, at: Vector3, power: number)
    glowAt(sky, at, power)
end

-- Which way each side of the field lies from its middle.
local TOWARD: { [number]: Vector3 } = {
    [WardenArena.Sides.All] = Vector3.new(0, 0, -1),
    [WardenArena.Sides.Hand] = Vector3.new(0, 0, -1),
    [WardenArena.Sides.Thumb] = Vector3.new(1, 0, -0.25),
    [WardenArena.Sides.Door] = Vector3.new(0.2, 0, 1),
    [WardenArena.Sides.Giant] = Vector3.new(-1, 0, -0.15),
}

-- A strike: a jagged bolt coming down behind whatever it shows.
local function strike(sky: Sky, flash: WardenArena.Flash, power: number)
    local rng = Random.new(flash.index * 31)
    local toward = TOWARD[flash.side].Unit
    local across = Vector3.new(-toward.Z, 0, toward.X)
    local foot = toward * rng:NextNumber(620, 720) + across * rng:NextNumber(-140, 140)
    local top = foot + Vector3.new(rng:NextNumber(-110, 110), 800, rng:NextNumber(-110, 110))
    line(sky, top, foot + Vector3.new(0, -120, 0), 12, 5, 40, rng)
    local fork = top:Lerp(foot, 0.4)
    local aside = Vector3.new(rng:NextNumber(-170, 170), -300, rng:NextNumber(-170, 170))
    line(sky, fork, fork + aside, 6, 2.6, 30, rng)
    glowAt(sky, top, power)
end

-- A flash in the clouds: light inside them, and, once they're strong enough, a bolt
-- running from cloud to cloud right across the sky.
local function sheet(sky: Sky, flash: WardenArena.Flash, power: number)
    local rng = Random.new(flash.index * 47 + 5)
    local angle = flash.heading * math.pi * 2
    local toward = Vector3.new(math.sin(angle), 0, math.cos(angle))
    local middle = toward * rng:NextNumber(260, 620) + Vector3.new(0, rng:NextNumber(640, 740), 0)
    glowAt(sky, middle, power)
    if flash.power < 0.35 then
        return
    end
    local across = Vector3.new(-toward.Z, 0, toward.X)
    local from = middle - across * rng:NextNumber(260, 420)
    local to = middle + across * rng:NextNumber(260, 420)
    line(sky, from, to, 11, 3.4, 46, rng)
    for _ = 1, 2 do
        local fork = from:Lerp(to, rng:NextNumber(0.25, 0.75))
        local aside = Vector3.new(rng:NextNumber(-180, 180), rng:NextNumber(-130, -40), rng:NextNumber(-180, 180))
        line(sky, fork, fork + aside, 5, 1.8, 26, rng)
    end
end

-- Throws a flash's bolt and light. `softness` (0 to 1) dims it for reduced motion.
function WardenSky.throw(sky: Sky, flash: WardenArena.Flash, softness: number)
    clearBolt(sky)
    local power = flash.power * softness
    if flash.kind == "Sky" then
        sheet(sky, flash, power)
    else
        strike(sky, flash, power)
    end
end

return WardenSky
