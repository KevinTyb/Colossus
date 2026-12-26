--!strict

--[[
    The crystal in the middle of the sanctuary, on this screen (M4, docs 18-Echo.md): five
    blades like the strings of a harp, each with its note, its colour and its sign
    (Config/SanctuarySongs). A blade that is struck sounds, lights up and dies away. Playing
    songs on it is CrystalSong.

    Plain blocks for now: the cut one is being made in Blender.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sanctuary = require(Shared:WaitForChild("World"):WaitForChild("Sanctuary"))
local SanctuarySongs = require(Shared:WaitForChild("Config"):WaitForChild("SanctuarySongs"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

-- How long a struck blade takes to go dark again.
local RINGS_SECONDS = 1.1
-- How much light is in it when nobody plays, and how much is left when it has been dimmed.
local IDLE, DIMMED = 0.22, 0.02
local DIM_SECONDS = 1.6
-- Half as big as a blade's sign.
local SIGN = 0.95
local PALE = Color3.fromHex("#FBF3E6")

type Blade = {
    -- What of it can be touched, and what of it lights up.
    body: { BasePart },
    core: BasePart,
    sign: { BasePart },
    lamp: PointLight,
    color: Color3,
    lit: number,
}

export type Crystal = {
    folder: Folder,
    blades: { Blade },
    -- Since when it has been dimmed by a wrong note (os.clock).
    dimmedAt: number,
}

local SanctuaryCrystal = {}

local function part(name: string, size: Vector3, at: CFrame, color: Color3, parent: Instance): Part
    local made = Instance.new("Part")
    made.Name = name
    made.Anchored = true
    made.CanCollide = false
    made.CanTouch = false
    made.CanQuery = false
    made.CastShadow = false
    made.Size = size
    made.CFrame = at
    made.Color = color
    made.Material = Enum.Material.SmoothPlastic
    made.Parent = parent
    return made
end

local function neon(name: string, size: Vector3, at: CFrame, color: Color3, parent: Instance): Part
    local made = part(name, size, at, color, parent)
    made.Material = Enum.Material.Neon
    return made
end

-- `floor` is its place on the floor.
function SanctuaryCrystal.build(floor: CFrame, parent: Instance): Crystal
    local folder = Instance.new("Folder")
    folder.Name = "SanctuaryCrystal"
    folder.Parent = parent
    local top = floor * CFrame.new(0, Sanctuary.DaisY, 0)
    local blades: { Blade } = {}
    local middle = (#SanctuarySongs.blades + 1) / 2
    for i, blade in SanctuarySongs.blades do
        local color = Color3.fromHex(blade.color)
        local tint = PALE:Lerp(color, 0.45)
        -- Rooted in the dais, leaning out from the middle one.
        local root = top * CFrame.new((i - middle) * 1.25, -0.6, 0) * CFrame.Angles(0, 0, -math.rad(blade.lean))
        local edgeOn = CFrame.Angles(0, math.pi / 4, 0)
        local high = blade.height + 0.6
        local lower, upper = high * 0.76, high * 0.24
        local body: { BasePart } = {
            part("Blade", Vector3.new(1.35, lower, 1.35), root * CFrame.new(0, lower / 2, 0) * edgeOn, tint, folder),
            part(
                "BladeTip",
                Vector3.new(0.8, upper, 0.8),
                root * CFrame.new(0, lower + upper / 2, 0) * edgeOn,
                tint,
                folder
            ),
        }
        for _, piece in body do
            piece.Transparency = 0.42
            piece.Reflectance = 0.08
            piece.CanQuery = true
        end
        local core = neon(
            "BladeCore",
            Vector3.new(0.5, high * 0.86, 0.5),
            root * CFrame.new(0, high * 0.45, 0) * edgeOn,
            color,
            folder
        )
        local lamp = Instance.new("PointLight")
        lamp.Color = color
        lamp.Range = 22
        lamp.Brightness = 0
        lamp.Shadows = false
        lamp.Parent = core
        -- Its sign, in light, on the side you see from the walk.
        local sign: { BasePart } = {}
        local face = root * CFrame.new(0, high * 0.42, 1.15)
        for _, stroke in blade.sign do
            local a = Vector3.new(stroke[1], stroke[2], 0) * SIGN
            local b = Vector3.new(stroke[3], stroke[4], 0) * SIGN
            local way = b - a
            local lies = CFrame.new(a:Lerp(b, 0.5)) * CFrame.Angles(0, 0, math.atan2(way.Y, way.X))
            table.insert(
                sign,
                neon("BladeSign", Vector3.new(way.Magnitude + 0.14, 0.16, 0.1), face * lies, color, folder)
            )
        end
        local made: Blade = { body = body, core = core, sign = sign, lamp = lamp, color = color, lit = 0 }
        table.insert(blades, made)
    end
    local solid = part("CrystalSolid", Vector3.new(8, 11, 2.4), top * CFrame.new(0, 5.5, 0), PALE, folder)
    solid.Transparency = 1
    solid.CanCollide = true
    return { folder = folder, blades = blades, dimmedAt = -math.huge }
end

-- One blade sounds, and lights up.
function SanctuaryCrystal.strike(crystal: Crystal, note: number, loud: number?)
    local blade = crystal.blades[note]
    blade.lit = 1
    SoundPlayer.play(Sfx.sanctuary.note, blade.core, loud or 1, SanctuarySongs.blades[note].pitch)
end

-- The wrong one: it chokes, and the light goes out of all of them for a moment.
function SanctuaryCrystal.choke(crystal: Crystal, note: number)
    for _, blade in crystal.blades do
        blade.lit = 0
    end
    crystal.dimmedAt = os.clock()
    SoundPlayer.play(Sfx.sanctuary.wrong, crystal.blades[note].core)
end

-- Which blade is under a point on the screen, if any.
function SanctuaryCrystal.under(crystal: Crystal, camera: Camera, x: number, y: number): number?
    local ray = camera:ViewportPointToRay(x, y)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { crystal.folder }
    local hit = workspace:Raycast(ray.Origin, ray.Direction * 120, params)
    if hit ~= nil then
        for i, blade in crystal.blades do
            if table.find(blade.body, hit.Instance :: BasePart) ~= nil then
                return i
            end
        end
    end
    return nil
end

function SanctuaryCrystal.update(crystal: Crystal, dt: number)
    local clock = os.clock()
    local dimmed = 1 - math.clamp((clock - crystal.dimmedAt) / DIM_SECONDS, 0, 1)
    local soft = if GuiService.ReducedMotionEnabled then 0.6 else 1
    for i, blade in crystal.blades do
        blade.lit = math.max(blade.lit - dt / RINGS_SECONDS, 0)
        local breath = 0.05 * math.sin(clock * 0.9 + i * 1.3)
        local idle = IDLE + breath + (DIMMED - IDLE - breath) * dimmed
        local k = math.max(idle, blade.lit * blade.lit * (3 - 2 * blade.lit) * soft)
        local shade = blade.color:Lerp(Color3.new(1, 1, 1), 0.35 * blade.lit)
        blade.core.Color = Color3.new(0.12, 0.11, 0.13):Lerp(shade, 0.12 + 0.88 * k)
        for _, stroke in blade.sign do
            stroke.Color = blade.color:Lerp(Color3.new(1, 1, 1), 0.6 * blade.lit)
        end
        for _, piece in blade.body do
            piece.Color = PALE:Lerp(blade.color, 0.3 + 0.6 * k)
        end
        blade.lamp.Brightness = 3.2 * k
    end
end

return SanctuaryCrystal
