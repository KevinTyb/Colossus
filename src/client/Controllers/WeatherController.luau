--!strict

--[[
    The valley's sky, on each screen: the day and night cycle, wind, swaying trees,
    passing rain, a coloured sunset and sunrise (a blue hour in the rain), and at night
    stars, a purple star cloud across the sky and northern lights, with the lights on
    the ground brighter. All of it follows the server's clock (Shared/World/DayCycle), so every
    player sees the same sky, and nothing is sent over the network.

    This is the only code that sets the Lighting and Atmosphere colours: the daytime
    look is whatever the place starts with (WorldService), and everything else blends
    from it. Underground (AreaController.setUnderground -> setUnderground) it blends
    to the cave's dim teal light instead, and rain and the aurora are hidden.

    A place with a sky of its own (the Warden's field) gives its look with setRealm: the
    valley's day, night, weather, stars and northern lights all stop on this screen
    until it is cleared.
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
-- Sunset and sunrise on a clear day: the light warms to orange as the sun drops, and the
-- afterglow (just after sunset, just before sunrise) runs to pink and violet.
local GOLDEN = {
    shift = hex("#FF8A3D"),
    atmosphereColor = hex("#FF9A5A"),
    decay = hex("#C8603E"),
}
local AFTERGLOW = {
    shift = hex("#FF6FA0"),
    atmosphereColor = hex("#E77FA8"),
    decay = hex("#8E4C8E"),
}
-- Dusk and dawn in the rain: the cold "blue hour" instead of a coloured sky.
local BLUE_HOUR = {
    shift = hex("#7FA0FF"),
    atmosphereColor = hex("#5A78B8"),
    decay = hex("#2A3A6A"),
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
local STAR_COUNT = 5000

-- The northern lights: ribbons of light columns along wavy arcs high over the valley,
-- kept round the camera like the sky. Each column's colour drifts between green and
-- blue, and waves of brightness flow along each ribbon, so the curtains seem to move.
type Ribbon = { heading: number, arc: number, distance: number, bottom: number, top: number, columns: number }
local RIBBONS: { Ribbon } = {
    { heading = 0, arc = math.rad(130), distance = 620, bottom = 320, top = 640, columns = 40 },
    { heading = math.rad(55), arc = math.rad(90), distance = 820, bottom = 420, top = 760, columns = 30 },
    { heading = math.rad(-60), arc = math.rad(100), distance = 740, bottom = 380, top = 700, columns = 32 },
}
local AURORA_GREEN = hex("#46F59A")
local AURORA_BLUE = hex("#3FA8FF")
local AURORA_TOP_TINT = hex("#7A6CFF")
-- The aurora redraws this often (seconds); it moves slowly, so this is plenty.
local AURORA_STEP = 1 / 20

-- The star cloud (Kevin, 23 Dec: "another layer" to the night sky, like Skyrim's; then
-- "more of them"): wide bands across the sky, each a great circle tilted off the
-- zenith, made of flat panels round the camera that show slices of the two NightSky
-- textures. The main band shows the whole picture; the fainter ones show part of it at
-- other headings and scales, so they don't read as copies. They turn slowly through
-- the night, as the real sky does.
local BAND_RADIUS = 420
local BAND_SLICE = 128 -- texture pixels per panel (8 panels per 1024-pixel image)
local BAND_SLICES = 16 -- across both images
local BAND_TURN = 0.0006 -- radians a second

type Band = {
    heading: number, -- where the circle meets the horizon
    tilt: number, -- off the zenith, so it never runs straight overhead
    from: number, -- along the circle from the horizon, where the band starts and ends
    to: number,
    height: number, -- the band's angular width across the sky
    firstSlice: number, -- the texture slice its first panel shows (0 to 15)
    panels: number,
    opacity: number,
    -- Panels at each end fade out over this many, for bands that show only part of the
    -- picture (the whole picture already fades at its ends).
    fadePanels: number,
}

-- Keep (to - from) / panels close to 8/30 of the height, so the pixels stay square.
local BANDS: { Band } = {
    {
        heading = math.rad(35),
        tilt = math.rad(28),
        from = math.rad(26),
        to = math.rad(154),
        height = math.rad(30),
        firstSlice = 0,
        panels = 16,
        opacity = 0.9,
        fadePanels = 0,
    },
    {
        heading = math.rad(125),
        tilt = math.rad(52),
        from = math.rad(22),
        to = math.rad(92),
        height = math.rad(22),
        firstSlice = 2,
        panels = 12,
        opacity = 0.7,
        fadePanels = 2,
    },
    {
        heading = math.rad(285),
        tilt = math.rad(60),
        from = math.rad(30),
        to = math.rad(88),
        height = math.rad(20),
        firstSlice = 5,
        panels = 11,
        opacity = 0.6,
        fadePanels = 2,
    },
    {
        heading = math.rad(200),
        tilt = math.rad(70),
        from = math.rad(100),
        to = math.rad(150),
        height = math.rad(18),
        firstSlice = 9,
        panels = 10,
        opacity = 0.55,
        fadePanels = 2,
    },
}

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

-- The light and air of a place with its own sky.
export type Look = {
    brightness: number,
    exposure: number,
    ambient: Color3,
    outdoor: Color3,
    atmosphereColor: Color3,
    decay: Color3,
    density: number,
    haze: number,
    -- The time of day (Lighting.ClockTime), with the sun in the sky (nil: midnight, and
    -- an empty sky).
    clock: number?,
}

type Tree = { part: BasePart, origin: CFrame, base: Vector3, phase: number, speed: number }
type GroundLight = { light: Light, brightness: number, lamp: BasePart? }

local day: Day? = nil
local underground = false
local caveBlend = 0
local realm: (() -> Look)? = nil
local dayExposure = 0
local atmosphere: Atmosphere? = nil
local clouds: Clouds? = nil
local rainPart: BasePart? = nil
local rainEmitter: ParticleEmitter? = nil
type Column = { beam: Beam, bottom: Attachment, top: Attachment, ribbon: number, along: number }
local columns: { Column } = {}
local auroraOn = false
local auroraClock = 0
type Panel = { part: Part, image: ImageLabel, angle: number, band: Band, opacity: number }
local panels: { Panel } = {}
local bandOn = false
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
        sky.StarCount = STAR_COUNT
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
        emitter.Size = NumberSequence.new(0.45)
        emitter.Squash = NumberSequence.new(2)
    else
        emitter.Size = NumberSequence.new(0.14)
        emitter.Squash = NumberSequence.new(3)
    end
    emitter.Color = ColorSequence.new(hex("#C8D4DE"))
    emitter.Transparency = NumberSequence.new(0.35)
    emitter.LightEmission = 0.1
    -- Upright on screen: the streak texture is drawn top to bottom.
    emitter.Orientation = Enum.ParticleOrientation.FacingCamera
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
    for r, ribbon in RIBBONS do
        for i = 1, ribbon.columns do
            local bottom = Instance.new("Attachment")
            bottom.Parent = workspace.Terrain
            local top = Instance.new("Attachment")
            top.Parent = workspace.Terrain
            local beam = Instance.new("Beam")
            beam.Name = `Ribbon{r}_{i}`
            beam.Attachment0 = bottom
            beam.Attachment1 = top
            beam.LightEmission = 1
            beam.LightInfluence = 0
            beam.FaceCamera = true
            beam.Segments = 6
            beam.Width0 = ribbon.distance * 0.075
            beam.Width1 = ribbon.distance * 0.11
            beam.Transparency = NumberSequence.new(1)
            beam.Enabled = false
            beam.Parent = folder
            table.insert(columns, {
                beam = beam,
                bottom = bottom,
                top = top,
                ribbon = r,
                along = (i - 1) / math.max(ribbon.columns - 1, 1),
            })
        end
    end
end

local function updateAurora(visible: number, t: number, dt: number)
    local camera = workspace.CurrentCamera
    local on = visible > 0.01 and camera ~= nil
    if on ~= auroraOn then
        auroraOn = on
        for _, column in columns do
            column.beam.Enabled = on
        end
    end
    auroraClock += dt
    if not on or camera == nil or auroraClock < AURORA_STEP then
        return
    end
    auroraClock = 0
    local centre = camera.CFrame.Position
    for _, column in columns do
        local ribbon = RIBBONS[column.ribbon]
        local r, along = column.ribbon, column.along
        -- The ribbon's path: an arc round the camera that ripples and drifts.
        local angle = ribbon.heading - ribbon.arc / 2 + along * ribbon.arc
        local wave = math.sin(along * 6 + t * 0.045 + r) * ribbon.distance * 0.1
            + math.sin(along * 15 - t * 0.07 + r * 2) * ribbon.distance * 0.035
        local distance = ribbon.distance + wave
        local x = centre.X + math.sin(angle) * distance
        local z = centre.Z - math.cos(angle) * distance
        local lift = math.sin(along * 4 + t * 0.03 + r) * 45
        local sway = math.sin(along * 3 - t * 0.05 + r) * ribbon.distance * 0.06
        column.bottom.WorldPosition = Vector3.new(x, ribbon.bottom + lift, z)
        column.top.WorldPosition =
            Vector3.new(x + math.cos(angle) * sway, ribbon.top + lift * 1.5, z + math.sin(angle) * sway)
        -- Colour drifts green to blue along the ribbon and over time.
        local hue = 0.5 + 0.5 * math.sin(along * 4.5 - t * 0.12 + r * 1.7)
        local foot = AURORA_GREEN:Lerp(AURORA_BLUE, hue)
        column.beam.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, foot),
            ColorSequenceKeypoint.new(0.55, foot:Lerp(AURORA_BLUE, 0.5)),
            ColorSequenceKeypoint.new(1, AURORA_TOP_TINT),
        })
        -- Waves of brightness flowing along the ribbon, over a slower swell.
        local flow = 0.5 + 0.5 * math.sin(along * 10 - t * 0.55 + r * 2.3)
        local swell = 0.6 + 0.4 * math.sin(t * 0.09 + r * 1.3 + along * 2)
        local strength = math.clamp(visible * (0.25 + 0.75 * flow) * swell, 0, 1)
        local core = 1 - strength * 0.8
        column.beam.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.1, core),
            NumberSequenceKeypoint.new(0.4, lerp(core, 1, 0.35)),
            NumberSequenceKeypoint.new(1, 1),
        })
    end
end

local function setUpStarCloud()
    local textures = { EffectsArt.NightSkyTextureA, EffectsArt.NightSkyTextureB }
    if textures[1] == "" or textures[2] == "" then
        return
    end
    local folder = Instance.new("Folder")
    folder.Name = "StarCloud"
    folder.Parent = workspace.CurrentCamera
    local perImage = 1024 // BAND_SLICE
    for b, band in BANDS do
        local step = (band.to - band.from) / band.panels
        -- A panel's width is its chord of the arc (a hair over, so no seam shows).
        local width = 2 * BAND_RADIUS * math.sin(step / 2) + 0.4
        local height = 2 * BAND_RADIUS * math.tan(band.height / 2)
        for i = 1, band.panels do
            local part = Instance.new("Part")
            part.Name = `StarCloud_{b}_{i}`
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.CastShadow = false
            part.Transparency = 1
            part.Size = Vector3.new(width, height, 0.05)
            part.Parent = folder
            local gui = Instance.new("SurfaceGui")
            gui.Face = Enum.NormalId.Front
            gui.LightInfluence = 0
            gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
            gui.CanvasSize = Vector2.new(BAND_SLICE, 512)
            gui.Enabled = false
            gui.Parent = part
            local image = Instance.new("ImageLabel")
            image.Size = UDim2.fromScale(1, 1)
            image.BackgroundTransparency = 1
            image.ImageTransparency = 1
            -- A front face shows its image mirrored along the arc, so the slices run the
            -- other way round to join up.
            local slice = (band.firstSlice + band.panels - i) % BAND_SLICES
            image.Image = textures[slice // perImage + 1]
            image.ImageRectOffset = Vector2.new((slice % perImage) * BAND_SLICE, 0)
            image.ImageRectSize = Vector2.new(BAND_SLICE, 512)
            image.Parent = gui
            local fromEnd = math.min(i - 1, band.panels - i)
            local fade = if fromEnd < band.fadePanels then (fromEnd + 0.5) / (band.fadePanels + 0.5) else 1
            table.insert(panels, {
                part = part,
                image = image,
                angle = band.from + (i - 0.5) * step,
                band = band,
                opacity = band.opacity * fade,
            })
        end
    end
end

local function updateStarCloud(visible: number, t: number)
    if #panels == 0 then
        return
    end
    local camera = workspace.CurrentCamera
    local on = visible > 0.01 and camera ~= nil
    if on ~= bandOn then
        bandOn = on
        for _, panel in panels do
            local gui = panel.image.Parent
            if gui ~= nil and gui:IsA("SurfaceGui") then
                gui.Enabled = on
            end
        end
    end
    if not on or camera == nil then
        return
    end
    -- Each band's plane: across the sky from heading h, tilted towards k.
    local centre = camera.CFrame.Position
    local planes: { [Band]: { h: Vector3, u: Vector3, normal: Vector3 } } = {}
    for _, band in BANDS do
        local heading = band.heading + t * BAND_TURN
        local h = Vector3.new(math.sin(heading), 0, math.cos(heading))
        local k = -h:Cross(Vector3.yAxis)
        local u = Vector3.yAxis * math.cos(band.tilt) + k * math.sin(band.tilt)
        planes[band] = { h = h, u = u, normal = h:Cross(u) }
    end
    for _, panel in panels do
        local plane = planes[panel.band]
        local h, u = plane.h, plane.u
        local direction = h * math.cos(panel.angle) + u * math.sin(panel.angle)
        local along = u * math.cos(panel.angle) - h * math.sin(panel.angle)
        -- Front face (-Z) towards the camera: back = along x normal = direction.
        panel.part.CFrame = CFrame.fromMatrix(centre + direction * BAND_RADIUS, along, plane.normal, direction)
        panel.image.ImageTransparency = 1 - panel.opacity * visible
    end
end

local ELSEWHERE = { "WardenNight", "SanctuaryAir", "Sanctuary" }

-- Lights in the world (lanterns, braziers, crystals), not on characters, and not the
-- Caverns' own pulsing ones (AmbientController drives those).
local function trackLight(instance: Instance)
    if not instance:IsA("Light") or groundLights[instance] ~= nil or instance.Name == "ChargeGlow" then
        return
    end
    -- The Warden's field and the sanctuary light themselves (WardenArenaController,
    -- SanctuaryController): the valley's day is nothing to them.
    for _, elsewhere in ELSEWHERE do
        if instance:FindFirstAncestor(elsewhere) ~= nil then
            return
        end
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
    -- Wayside lanterns (tag NightLamp on the glass) are out by day and lit at night.
    local lamp = if CollectionService:HasTag(holder, "NightLamp") then holder else nil
    groundLights[instance] = { light = instance, brightness = instance.Brightness, lamp = lamp }
end

local LAMP_UNLIT = hex("#5A4A36")
local LAMP_LIT = hex("#FFC46B")

local function updateLights(night: number, lamps: number)
    -- A little softer in daylight, much stronger at night.
    local scale = lerp(0.75, 2.2, night)
    for light, entry in groundLights do
        if light.Parent == nil then
            groundLights[light] = nil
        else
            local lamp = entry.lamp
            if lamp ~= nil then
                -- Lanterns light up as the sun goes down (DayCycle.lampsAt), or when a
                -- scene lights them (the ForceLit attribute, 0 to 1: the Guardian's waking).
                local forced = lamp:GetAttribute("ForceLit")
                local lit = if type(forced) == "number" then math.max(lamps, forced) else lamps
                light.Brightness = entry.brightness * lit * 1.6
                light.Enabled = lit > 0.01
                lamp.Material = if lit > 0.3 then Enum.Material.Neon else Enum.Material.Glass
                lamp.Color = LAMP_UNLIT:Lerp(LAMP_LIT, lit)
            else
                light.Brightness = entry.brightness * scale
            end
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

-- A place with its own sky: its light and air, always deep night, nothing of the valley's.
local function applyRealm(look: Look, t: number, dt: number)
    local clock = look.clock
    Lighting.ClockTime = clock or 0
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky ~= nil and sky.CelestialBodiesShown ~= (clock ~= nil) then
        sky.CelestialBodiesShown = clock ~= nil
    end
    Lighting.Brightness = look.brightness
    Lighting.ExposureCompensation = dayExposure + look.exposure
    Lighting.Ambient = look.ambient
    Lighting.OutdoorAmbient = look.outdoor
    Lighting.ColorShift_Top = Color3.new(0, 0, 0)
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0.2
    local air = atmosphere
    if air ~= nil and air.Parent ~= nil then
        air.Color = look.atmosphereColor
        air.Decay = look.decay
        air.Density = look.density
        air.Haze = look.haze
    end
    if clouds ~= nil then
        clouds.Cover = 0
        clouds.Density = 0
    end
    if rainEmitter ~= nil then
        rainEmitter.Rate = 0
    end
    updateAurora(0, t, dt)
    updateStarCloud(0, t)
end

local function apply(dt: number)
    local base = day
    if base == nil then
        return
    end
    local t = now()
    local ownSky = realm
    if ownSky ~= nil then
        applyRealm(ownSky(), t, dt)
        return
    end
    local clock = DayCycle.clockAt(t)
    local night = DayCycle.nightAt(clock)
    -- Sunset (around 18:30) and sunrise (around 06:30) glow orange; the afterglow just
    -- after sunset and just before sunrise runs pink. In rain both turn to the blue hour.
    local rain = DayCycle.rainAt(t)
    local clear = 1 - rain
    local sunGlow = math.max(bump(clock, 18.4, 1.7), bump(clock, 6.5, 1.5))
    local afterglow = math.max(bump(clock, 19.4, 1.2), bump(clock, 5.6, 1.1))
    local golden = sunGlow * clear
    local pink = afterglow * clear
    local blue = math.max(sunGlow, afterglow) * rain
    -- The afternoon light fades slowly from 16:00, long before night.
    local evening = if clock >= 12 then math.clamp((clock - 16) / 3, 0, 1) else 0
    local target = if underground then 1 else 0
    caveBlend = caveBlend + math.clamp(target - caveBlend, -dt / CAVE_FADE_SECONDS, dt / CAVE_FADE_SECONDS)
    local above = 1 - caveBlend

    Lighting.ClockTime = clock
    local brightness = lerp(base.brightness * (1 - 0.25 * evening), NIGHT.brightness, night) * (1 - 0.35 * rain)
    local outdoor = base.outdoor:Lerp(NIGHT.outdoor, night):Lerp(RAIN.outdoor, rain * 0.5 * (1 - night))
    Lighting.Brightness = lerp(brightness, CAVE.brightness, caveBlend)
    Lighting.Ambient = base.ambient:Lerp(NIGHT.ambient, night):Lerp(CAVE.ambient, caveBlend)
    Lighting.OutdoorAmbient = outdoor:Lerp(CAVE.outdoor, caveBlend)
    Lighting.ColorShift_Top =
        base.shift:Lerp(GOLDEN.shift, golden * 0.75):Lerp(AFTERGLOW.shift, pink * 0.6):Lerp(BLUE_HOUR.shift, blue * 0.5)
    Lighting.EnvironmentDiffuseScale = lerp(base.diffuse, CAVE.diffuse, caveBlend)
    Lighting.EnvironmentSpecularScale = lerp(base.specular, CAVE.specular, caveBlend)

    local air = atmosphere
    if air ~= nil and air.Parent ~= nil then
        -- The sky colours come through the atmosphere: orange, then pink, then night.
        local color = base.atmosphereColor
            :Lerp(RAIN.atmosphereColor, rain * 0.6 * (1 - night))
            :Lerp(GOLDEN.atmosphereColor, golden * 0.7)
            :Lerp(AFTERGLOW.atmosphereColor, pink * 0.65)
            :Lerp(BLUE_HOUR.atmosphereColor, blue * 0.6)
            :Lerp(NIGHT.atmosphereColor, night * (1 - pink * 0.4))
        local decay = base.decay
            :Lerp(RAIN.decay, rain * 0.5)
            :Lerp(GOLDEN.decay, golden * 0.7)
            :Lerp(AFTERGLOW.decay, pink * 0.7)
            :Lerp(BLUE_HOUR.decay, blue * 0.6)
            :Lerp(NIGHT.decay, night * (1 - pink * 0.4))
        local density = lerp(base.density, NIGHT.density, night) + rain * 0.12
        -- More haze in the low sun makes the whole sky glow.
        local haze = math.max(base.haze - night * 0.5 + rain * 1.0 + (golden + pink) * 0.9, 0)
        air.Color = color:Lerp(CAVE.atmosphereColor, caveBlend)
        air.Decay = decay:Lerp(CAVE.decay, caveBlend)
        air.Density = lerp(density, CAVE.density, caveBlend)
        air.Haze = lerp(haze, CAVE.haze, caveBlend)
    end

    local sky = clouds
    if sky ~= nil then
        sky.Cover = 0.45 + rain * 0.4
        sky.Density = 0.3 + rain * 0.45
        sky.Color = Color3.new(1, 1, 1)
            :Lerp(RAIN.clouds, rain)
            :Lerp(hex("#FFB27A"), golden * 0.7)
            :Lerp(hex("#F59AC0"), pink * 0.7)
            :Lerp(hex("#2A3248"), night * 0.8)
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

    updateAurora(night * (1 - rain) * above, t, dt)
    updateStarCloud(night * (1 - rain) * above, t)
end

-- Underground: blend to the cave's light (and back) over a moment.
function WeatherController.setUnderground(below: boolean)
    underground = below
end

-- Gives this screen a sky of its own (asked for its look every frame), or the valley's
-- back when nil. Change it while the screen is black: nothing blends.
function WeatherController.setRealm(look: (() -> Look)?)
    realm = look
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky ~= nil then
        sky.StarCount = if look ~= nil then 0 else STAR_COUNT
        sky.CelestialBodiesShown = look == nil
    end
    if look == nil then
        Lighting.ExposureCompensation = dayExposure
    end
end

-- Brings the world's lights up to date now, rather than at the next second's tick
-- (a scene that sets ForceLit on lanterns calls it as it goes).
function WeatherController.refreshLights()
    local clock = DayCycle.clockAt(now())
    updateLights(DayCycle.nightAt(clock), DayCycle.lampsAt(clock))
end

function WeatherController.start()
    day = captureDay()
    dayExposure = Lighting.ExposureCompensation
    setUpSky()
    setUpRain()
    setUpAurora()
    setUpStarCloud()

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
            WeatherController.refreshLights()
            task.wait(1)
        end
    end)
    return nil
end

return WeatherController
