--!strict

--[[
    The crystal in the middle of the sanctuary, on this screen (M4, docs 18-Echo.md): five
    blades like the strings of a harp, each with its note, its colour and its sign
    (Config/SanctuarySongs). A blade that is struck sounds, lights up and dies away. Playing
    songs on it is CrystalSong.

    The cut crystal is in SanctuaryKit; without it, it is made of blocks.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SanctuarySongs = require(Shared:WaitForChild("Config"):WaitForChild("SanctuarySongs"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local ArtKit = require(script.Parent.ArtKit)
local SanctuaryKit = require(script.Parent.SanctuaryKit)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- How long a struck blade takes to go dark again.
local RINGS_SECONDS = 1.1
-- How much light is in it when nobody plays, and how much is left when it has been dimmed.
local IDLE, DIMMED = 0.22, 0.02
local DIM_SECONDS = 1.6
local PALE, SIGN_STONE = Color3.fromHex("#FBF3E6"), Color3.fromHex("#4A434E")
-- The art's pieces: a blade's outside, the light in it, its sign, and the stone it stands in.
local BLADE, CORE, SIGN, FOOT = "Blade_", "Core_", "Sign_", "CrystalFoot"
-- What you bump into, and how clear a blade is.
local SOLID = Vector3.new(15, 12, 2.2)
local CLEAR = 0.38

type Blade = {
    -- What of it can be touched, and what of it lights up.
    body: { BasePart },
    core: BasePart,
    sign: { BasePart },
    lamp: PointLight,
    color: Color3,
    rest: Color3,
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

-- What one blade is made of, before it can sound.
type Made = { body: { BasePart }, core: BasePart, sign: { BasePart } }

local function fromBlocks(blade: SanctuarySongs.Blade, floor: CFrame, folder: Folder): Made
    local color, rest = Color3.fromHex(blade.color), Color3.fromHex(blade.rest)
    -- Rooted in the steps, leaning out from the middle one.
    local root = floor
        * CFrame.new(blade.x, SanctuarySongs.BladeFoot, 0.1)
        * CFrame.Angles(0, 0, math.rad(blade.lean))
        * CFrame.Angles(0, math.rad(blade.turn) + math.pi / 4, 0)
    local high = blade.height
    -- (On its edge: a square this wide is as wide as the blade from corner to corner.)
    local wide = blade.width / 1.42
    local body: { BasePart } = {}
    local from = 0
    for i, share in { 0.66, 0.2, 0.14 } do
        local across = wide * (1 - 0.3 * (i - 1))
        local size = Vector3.new(across, high * share, across)
        table.insert(body, part("Blade", size, root * CFrame.new(0, from + size.Y / 2, 0), rest, folder))
        from += size.Y
    end
    local core = neon(
        "BladeCore",
        Vector3.new(wide * 0.32, high * 0.84, wide * 0.32),
        root * CFrame.new(0, high * 0.44, 0),
        color,
        folder
    )
    -- Its sign, in light, on a stone in front of it.
    local where, half = SanctuarySongs.Sign, SanctuarySongs.Sign.half
    local face = floor * CFrame.new(blade.signX, where.y, where.z) * CFrame.Angles(math.rad(where.tilt), 0, 0)
    part("SignStone", Vector3.new(half * 2.8, half * 2.8, 0.4), face * CFrame.new(0, 0, -0.24), SIGN_STONE, folder)
    local sign: { BasePart } = {}
    for _, stroke in blade.sign do
        local a = Vector3.new(stroke[1], stroke[2], 0) * half
        local b = Vector3.new(stroke[3], stroke[4], 0) * half
        local way = b - a
        local lies = CFrame.new(a:Lerp(b, 0.5)) * CFrame.Angles(0, 0, math.atan2(way.Y, way.X))
        table.insert(sign, neon("BladeSign", Vector3.new(way.Magnitude + 0.1, 0.13, 0.1), face * lies, color, folder))
    end
    return { body = body, core = core, sign = sign }
end

local function fromArt(kit: ArtKit.Kit, index: number, floor: CFrame, folder: Folder): Made
    local function place(name: string): BasePart
        local piece, rest = ArtKit.copy(kit, name, folder)
        piece.CFrame = floor * rest
        return piece
    end
    local core, sign = place(`{CORE}{index}{SanctuaryKit.Glow}`), place(`{SIGN}{index}{SanctuaryKit.Glow}`)
    local color = Color3.fromHex(SanctuarySongs.blades[index].color)
    SanctuaryKit.glowing(core, color)
    SanctuaryKit.glowing(sign, color)
    local body = place(`{BLADE}{index}`)
    body.Material = Enum.Material.SmoothPlastic
    body.CastShadow = false
    return { body = { body }, core = core, sign = { sign } }
end

local function read(): ArtKit.Kit?
    local wanted: { string } = { FOOT }
    for i in SanctuarySongs.blades do
        table.insert(wanted, `{BLADE}{i}`)
        table.insert(wanted, `{CORE}{i}{SanctuaryKit.Glow}`)
        table.insert(wanted, `{SIGN}{i}{SanctuaryKit.Glow}`)
    end
    return SanctuaryKit.read(wanted)
end

-- `floor` is its place on the floor.
function SanctuaryCrystal.build(floor: CFrame, parent: Instance): Crystal
    local folder = Instance.new("Folder")
    folder.Name = "SanctuaryCrystal"
    folder.Parent = parent
    local kit = read()
    if kit ~= nil then
        local foot, rest = ArtKit.copy(kit, FOOT, folder)
        foot.CFrame = floor * rest
    end
    local blades: { Blade } = {}
    for i, blade in SanctuarySongs.blades do
        local made = if kit ~= nil then fromArt(kit, i, floor, folder) else fromBlocks(blade, floor, folder)
        for _, piece in made.body do
            piece.Transparency = CLEAR
            piece.Reflectance = 0.08
            piece.CanQuery = true
        end
        local color = Color3.fromHex(blade.color)
        local lamp = Instance.new("PointLight")
        lamp.Color = color
        lamp.Range = 22
        lamp.Brightness = 0
        lamp.Shadows = false
        lamp.Parent = made.core
        local done: Blade = {
            body = made.body,
            core = made.core,
            sign = made.sign,
            lamp = lamp,
            color = color,
            rest = Color3.fromHex(blade.rest),
            lit = 0,
        }
        table.insert(blades, done)
    end
    local solid = part("CrystalSolid", SOLID, floor * CFrame.new(0, SOLID.Y / 2, 0), PALE, folder)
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
            piece.Color = blade.rest:Lerp(blade.color, k):Lerp(Color3.new(1, 1, 1), 0.25 * blade.lit)
        end
        blade.lamp.Brightness = 3.2 * k
    end
end

return SanctuaryCrystal
