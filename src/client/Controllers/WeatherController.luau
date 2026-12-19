--!strict

--[[
    The valley's sky, on each screen: the day and night cycle, wind, swaying trees,
    passing rain, and at night stars and an aurora, with the lights on the ground
    brighter. All of it follows the server's clock (Shared/World/DayCycle), so every
    player sees the same sky, and nothing is sent over the network.

    This is the only code that sets the Lighting and Atmosphere colours: the daytime
    look is whatever the place starts with (WorldService), and everything else blends
    from it. Underground (AreaController.setUnderground -> setUnderground) it blends
    to the cave's dim teal light instead, and rain and the aurora are hidden.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DayCycle = require(Shared:WaitForChild("World"):WaitForChild("DayCycle"))
local EffectsArt = require(Shared:WaitForChild("Config"):WaitForChild("EffectsArt"))

local WeatherController = {}

local world = workspace

local hex = Color3.fromHex

-- Night: a cool moonlit blue, dark enough for the lights and the aurora to matter, light
-- enough to find your way.
local NIGHT = {
    brightness = 0.9,
    ambient = hex("#1E2638"),
    outdoor = hex("#4A5878"),
    atmosphereColor = hex("#1C2846"),
    decay = hex("#0C1226"),
    density = 0.3,
}
-- Dusk and dawn: a warm low sun.
local GOLDEN = {
    shift = hex("#FF9E5E"),
    atmosphereColor = hex("#F0A880"),
    decay = hex("#B0606E"),
}
-- Rain: grey and close.
local RAIN = {
    outdoor = hex("#7C8288"),
    atmosphereColor = hex("#9AA3AA"),
    decay = hex("#5E666E"),
    clouds = hex("#7E858C"),
}
-- Underground: dim, cool ambient and a thick teal haze.
local CAVE = {
    ambient = hex("#14303A"),
    outdoor = hex("#1B3B44"),
    brightness = 0.3,
    diffuse = 0.15,
    specular = 0.3,
    atmosphereColor = hex("#1D5A57"),
    decay = hex("#0A1C22"),
    density = 0.5,
    haze = 2.2,
}
local CAVE_FADE_SECONDS = 1.5

-- The aurora: columns of light along a wavy arc high over the valley, kept round the
-- camera like the sky, shimmering from teal-green at the foot to violet at the top.
local AURORA_COLUMNS = 44
local AURORA_DISTANCE = 650
local AURORA_ARC = math.rad(150)
local AURORA_BOTTOM = 330
local AURORA_TOP = 640
local AURORA_COLORS = ColorSequence.new({
    ColorSequenceKeypoint.new(0, hex("#3EF2A8")),
    ColorSequenceKeypoint.new(0.45, hex("#3EF2D0")),
    ColorSequenceKeypoint.new(1, hex("#8A5CFF")),
})

-- Trees sway within this distance of the camera, the nearest ones first.
local SWAY_DISTANCE = 220
local SWAY_MAX_TREES = 160

type Day = {
    brightness: number,
    ambient: Color3,
    outdoor: Color3,
    shift: Color3,
    diffuse: number,
    specular: number,
    atmosphereColor: Color3,
    decay: Color3,
    density: number,
    haze: number,
}

type Tree = { part: BasePart, origin: CFrame, base: Vector3, phase: number, speed: number }
type GroundLight = { light: Light, brightness: number }

local day: Day? = nil
local underground = false
local caveBlend = 0
local atmosphere: Atmosphere? = nil
local clouds: Clouds? = nil
local rainPart: BasePart? = nil
local rainEmitter: ParticleEmitter? = nil
local aurora: { Beam } = {}
local auroraBottoms: { Attachment } = {}
local auroraTops: { Attachment } = {}
local trees: { [BasePart]: Tree } = {}
local swaying: { Tree } = {}
local groundLights: { [Light]: GroundLight } = {}

local function lerp(a: number, b: number, t: number): number
    return a + (b - a) * t
end

local function bump(x: number, centre: number, width: number): number
    local d = math.abs(x - centre) / width
    return if d >= 1 then 0 else 0.5 + math.cos(d * math.pi) * 0.5
end

-- The time to use: the server's clock, shared by everyone.
local function now(): number
    return workspace:GetServerTimeNow()
end

local function captureDay(): Day
    local found = Lighting:FindFirstChildOfClass("Atmosphere")
    atmosphere = found
    return {
        brightness = Lighting.Brightness,
        ambient = Lighting.Ambient,
        outdoor = Lighting.OutdoorAmbient,
        shift = Lighting.ColorShift_Top,
        diffuse = Lighting.EnvironmentDiffuseScale,
        specular = Lighting.EnvironmentSpecularScale,
        atmosphereColor = if found ~= nil then found.Color else hex("#8FD3F0"),
        decay = if found ~= nil then found.Decay else hex("#FFE6A8"),
        density = if found ~= nil then found.Density else 0.28,
        haze = if found ~= nil then found.Haze else 1.2,
    }
end

local function setUpSky()
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky == nil then
        local made = Instance.new("Sky")
        made.Parent = Lighting
        sky = made
    end
    if sky ~= nil then
        sky.StarCount = 5000
        sky.CelestialBodiesShown = true
    end
    local terrain = workspace.Terrain
    local existing = terrain:FindFirstChildOfClass("Clouds")
    if existing == nil then
        local made = Instance.new("Clouds")
        made.Parent = terrain
        existing = made
    end
    clouds = existing
end

local function setUpRain()
    local part = Instance.new("Part")
    part.Name = "RainCloud"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Transparency = 1
    part.Size = Vector3.new(150, 1, 150)
    part.Parent = workspace.CurrentCamera
    local emitter = Instance.new("ParticleEmitter")
    emitter.Name = "Rain"
    if EffectsArt.RainStreakTexture ~= "" then
        emitter.Texture = EffectsArt.RainStreakTexture
        emitter.Size = NumberSequence.new(0.5)
        emitter.Squash = NumberSequence.new(1.5)
    else
        emitter.Size = NumberSequence.new(0.14)
        emitter.Squash = NumberSequence.new(3)
    end
    emitter.Color = ColorSequence.new(hex("#C8D4DE"))
    emitter.Transparency = NumberSequence.new(0.35)
    emitter.LightEmission = 0.1
    emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
    emitter.EmissionDirection = Enum.NormalId.Bottom
    emitter.Speed = NumberRange.new(95, 115)
    emitter.Lifetime = NumberRange.new(0.8, 1)
    emitter.Rate = 0
    emitter.Parent = part
    rainPart = part
    rainEmitter = emitter
end

local function setUpAurora()
    local folder = Instance.new("Folder")
    folder.Name = "Aurora"
    folder.Parent = workspace.CurrentCamera
    for i = 1, AURORA_COLUMNS do
        local bottom = Instance.new("Attachment")
        bottom.Parent = workspace.Terrain
        local top = Instance.new("Attachment")
        top.Parent = workspace.Terrain
        local beam = Instance.new("Beam")
        beam.Attachment0 = bottom
        beam.Attachment1 = top
        beam.Color = AURORA_COLORS
        beam.LightEmission = 1
        beam.LightInfluence = 0
        beam.FaceCamera = true
        beam.Segments = 8
        beam.Width0 = 46
        beam.Width1 = 70
        beam.Transparency = NumberSequence.new(1)
        beam.Enabled = false
        beam.Name = `Column{i}`
        beam.Parent = folder
        table.insert(aurora, beam)
        table.insert(auroraBottoms, bottom)
        table.insert(auroraTops, top)
    end
end

local function updateAurora(visible: number, t: number)
    local camera = workspace.CurrentCamera
    local on = visible > 0.01 and camera ~= nil
    for _, beam in aurora do
        if beam.Enabled ~= on then
            beam.Enabled = on
        end
    end
    if not on or camera == nil then
        return
    end
    -- The arc faces north (-Z), round the camera; it ripples slowly.
    local centre = camera.CFrame.Position
    for i, beam in aurora do
        local along = (i - 1) / (AURORA_COLUMNS - 1)
        local angle = -AURORA_ARC / 2 + along * AURORA_ARC
        local wave = math.sin(along * 7 + t * 0.05) * 70 + math.sin(along * 17 - t * 0.08) * 25
        local distance = AURORA_DISTANCE + wave
        local x = centre.X + math.sin(angle) * distance
        local z = centre.Z - math.cos(angle) * distance
        local lift = math.sin(along * 5 + t * 0.03) * 40
        auroraBottoms[i].WorldPosition = Vector3.new(x, AURORA_BOTTOM + lift, z)
        auroraTops[i].WorldPosition = Vector3.new(x + wave * 0.15, AURORA_TOP + lift * 1.6, z)
        -- Each column brightens and fades on its own slow beat, so the curtain shimmers.
        local shimmer = (0.55 + 0.45 * math.sin(t * 0.4 + i * 0.35)) * (0.65 + 0.35 * math.sin(t * 0.13 + i * 0.11))
        local strength = math.clamp(visible * shimmer, 0, 1)
        local edge = 1 - strength * 0.25
        local core = 1 - strength * 0.75
        beam.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.12, core),
            NumberSequenceKeypoint.new(0.45, lerp(core, edge, 0.4)),
            NumberSequenceKeypoint.new(1, 1),
        })
    end
end

-- Lights in the world (lanterns, braziers, crystals), not on characters, and not the
-- Caverns' own pulsing ones (AmbientController drives those).
local function trackLight(instance: Instance)
    if not instance:IsA("Light") or groundLights[instance] ~= nil or instance.Name == "ChargeGlow" then
        return
    end
    local holder = instance.Parent
    if holder == nil or not holder:IsA("BasePart") then
        return
    end
    if
        CollectionService:HasTag(holder, "HeartPulse")
        or CollectionService:HasTag(holder, "CorruptGlow")
        or holder.Position.Y < -6
    then
        return
    end
    for _, player in Players:GetPlayers() do
        local character = player.Character
        if character ~= nil and instance:IsDescendantOf(character) then
            return
        end
    end
    groundLights[instance] = { light = instance, brightness = instance.Brightness }
end

local function updateLights(night: number)
    -- A little softer in daylight, much stronger at night.
    local scale = lerp(0.75, 2.2, night)
    for light, entry in groundLights do
        if light.Parent == nil then
            groundLights[light] = nil
        else
            light.Brightness = entry.brightness * scale
        end
    end
end

local SWAY_EXCLUDE = { "Trunk", "Canopy", "Stump", "Log", "Fallen", "Dead" }

local function trackTree(instance: Instance)
    if not instance:IsA("BasePart") or not instance.Anchored or trees[instance] ~= nil then
        return
    end
    local name = instance.Name
    if not (string.find(name, "Tree") or string.find(name, "Ironwood") or string.find(name, "Pine")) then
        return
    end
    for _, word in SWAY_EXCLUDE do
        if string.find(name, word) then
            return
        end
    end
    if instance.Size.Y < 6 then
        return
    end
    local origin = instance.CFrame
    -- The foot of the tree: the pivot (Kit.place puts it at the bottom centre), else the
    -- bottom of the part.
    local pivot = instance.PivotOffset.Position
    local base = if pivot.Magnitude > 0.01
        then origin:PointToWorldSpace(pivot)
        else origin.Position - origin.UpVector * instance.Size.Y / 2
    local seed = (origin.Position.X * 0.137 + origin.Position.Z * 0.071) % (math.pi * 2)
    trees[instance] = {
        part = instance,
        origin = origin,
        base = base,
        phase = seed,
        -- Tall trees sway slower.
        speed = 1.1 / math.sqrt(math.max(instance.Size.Y, 6) / 20),
    }
end

-- Picks the trees near the camera to sway; the rest stand still where they were.
local function chooseSwaying()
    local camera = workspace.CurrentCamera
    if camera == nil then
        return
    end
    local eye = camera.CFrame.Position
    local near: { { tree: Tree, distance: number } } = {}
    for part, tree in trees do
        if part.Parent == nil then
            trees[part] = nil
        else
            local distance = (tree.base - eye).Magnitude
            if distance < SWAY_DISTANCE then
                table.insert(near, { tree = tree, distance = distance })
            end
        end
    end
    table.sort(near, function(a, b)
        return a.distance < b.distance
    end)
    local chosen: { [Tree]: boolean } = {}
    local list: { Tree } = {}
    for i = 1, math.min(#near, SWAY_MAX_TREES) do
        chosen[near[i].tree] = true
        table.insert(list, near[i].tree)
    end
    for _, tree in swaying do
        if not chosen[tree] and tree.part.Parent ~= nil then
            tree.part.CFrame = tree.origin
        end
    end
    swaying = list
end

local function updateTrees(t: number, wind: number, direction: Vector3)
    local axis = Vector3.new(0, 1, 0):Cross(direction)
    if axis.Magnitude < 0.01 then
        axis = Vector3.xAxis
    else
        axis = axis.Unit
    end
    -- About a degree in a breeze, more in a storm, leaning a little with the wind.
    local amplitude = math.rad(0.25 + wind * 0.06)
    for _, tree in swaying do
        local s = t * tree.speed + tree.phase
        local angle = amplitude * (0.35 + math.sin(s) * 0.5 + math.sin(s * 2.3 + 1.1) * 0.2)
        local turn = CFrame.new(tree.base) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-tree.base)
        tree.part.CFrame = turn * tree.origin
    end
end

local function apply(dt: number)
    local base = day
    if base == nil then
        return
    end
    local t = now()
    local clock = DayCycle.clockAt(t)
    local night = DayCycle.nightAt(clock)
    local golden = math.max(bump(clock, 18.8, 1.6), bump(clock, 6.2, 1.4))
    local rain = DayCycle.rainAt(t)
    local target = if underground then 1 else 0
    caveBlend = caveBlend + math.clamp(target - caveBlend, -dt / CAVE_FADE_SECONDS, dt / CAVE_FADE_SECONDS)
    local above = 1 - caveBlend

    Lighting.ClockTime = clock
    local brightness = lerp(base.brightness, NIGHT.brightness, night) * (1 - 0.35 * rain)
    local outdoor = base.outdoor:Lerp(NIGHT.outdoor, night):Lerp(RAIN.outdoor, rain * 0.5 * (1 - night))
    Lighting.Brightness = lerp(brightness, CAVE.brightness, caveBlend)
    Lighting.Ambient = base.ambient:Lerp(NIGHT.ambient, night):Lerp(CAVE.ambient, caveBlend)
    Lighting.OutdoorAmbient = outdoor:Lerp(CAVE.outdoor, caveBlend)
    Lighting.ColorShift_Top = base.shift:Lerp(GOLDEN.shift, golden * 0.7 * (1 - rain))
    Lighting.EnvironmentDiffuseScale = lerp(base.diffuse, CAVE.diffuse, caveBlend)
    Lighting.EnvironmentSpecularScale = lerp(base.specular, CAVE.specular, caveBlend)

    local air = atmosphere
    if air ~= nil and air.Parent ~= nil then
        local color = base.atmosphereColor
            :Lerp(GOLDEN.atmosphereColor, golden * 0.6)
            :Lerp(NIGHT.atmosphereColor, night)
            :Lerp(RAIN.atmosphereColor, rain * 0.6 * (1 - night))
        local decay = base.decay:Lerp(GOLDEN.decay, golden * 0.6):Lerp(NIGHT.decay, night):Lerp(RAIN.decay, rain * 0.5)
        local density = lerp(base.density, NIGHT.density, night) + rain * 0.12
        local haze = math.max(base.haze - night * 0.5 + rain * 1.0, 0)
        air.Color = color:Lerp(CAVE.atmosphereColor, caveBlend)
        air.Decay = decay:Lerp(CAVE.decay, caveBlend)
        air.Density = lerp(density, CAVE.density, caveBlend)
        air.Haze = lerp(haze, CAVE.haze, caveBlend)
    end

    local sky = clouds
    if sky ~= nil then
        sky.Cover = 0.45 + rain * 0.4
        sky.Density = 0.3 + rain * 0.45
        sky.Color = Color3.new(1, 1, 1):Lerp(RAIN.clouds, rain):Lerp(hex("#2A3248"), night * 0.8)
    end

    -- Wind from the west, wandering a little; it moves the grass and the clouds.
    local wind = DayCycle.windAt(t, rain)
    local heading = math.rad(80 + math.sin(t * 0.01) * 25)
    local direction = Vector3.new(math.sin(heading), 0, math.cos(heading))
    world.GlobalWind = direction * wind
    updateTrees(t, wind, direction)

    local emitter, cloudPart = rainEmitter, rainPart
    local camera = workspace.CurrentCamera
    if emitter ~= nil and cloudPart ~= nil and camera ~= nil then
        local falling = rain * above
        emitter.Rate = falling * 900
        emitter.Acceleration = direction * wind * 0.6
        if falling > 0 then
            cloudPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 45, 0))
        end
    end

    updateAurora(night * (1 - rain) * above, t)
end

-- Underground: blend to the cave's light (and back) over a moment.
function WeatherController.setUnderground(below: boolean)
    underground = below
end

function WeatherController.start()
    day = captureDay()
    setUpSky()
    setUpRain()
    setUpAurora()

    for _, descendant in workspace:GetDescendants() do
        trackTree(descendant)
        trackLight(descendant)
    end
    workspace.DescendantAdded:Connect(function(instance: Instance)
        -- Lights and trees are added once the world builds, before any sway or blend.
        trackTree(instance)
        trackLight(instance)
    end)

    RunService.RenderStepped:Connect(apply)
    task.spawn(function()
        while true do
            chooseSwaying()
            updateLights(DayCycle.nightAt(DayCycle.clockAt(now())))
            task.wait(1)
        end
    end)
    return nil
end

return WeatherController
