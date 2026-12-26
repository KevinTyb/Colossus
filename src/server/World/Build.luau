--!strict

--[[
    Small helpers for building greybox geometry from code.
    Every part is anchored. Names follow the art bible: VV_<Family>_<Type>_<Size>_<Variant>.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiArt = require(ReplicatedStorage.Shared.Config.UiArt)
local SlabCut = require(ReplicatedStorage.Shared.World.SlabCut)

local Build = {}

-- A rectangular gap in a slab, in world X and Z.
export type Hole = { min: Vector2, max: Vector2 }

export type PartOptions = {
    shape: Enum.PartType?,
    material: Enum.Material?,
    transparency: number?,
    canCollide: boolean?,
    castShadow: boolean?,
}

function Build.part(
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    parent: Instance,
    options: PartOptions?
): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.Size = size
    part.CFrame = cframe
    part.Color = color
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Material = Enum.Material.SmoothPlastic
    if options ~= nil then
        if options.shape ~= nil then
            part.Shape = options.shape
        end
        if options.material ~= nil then
            part.Material = options.material
        end
        if options.transparency ~= nil then
            part.Transparency = options.transparency
        end
        if options.canCollide ~= nil then
            part.CanCollide = options.canCollide
        end
        if options.castShadow ~= nil then
            part.CastShadow = options.castShadow
        end
    end
    part.Parent = parent
    return part
end

-- A part whose bottom sits on y = baseY, centred on (x, z).
function Build.onGround(
    name: string,
    size: Vector3,
    x: number,
    baseY: number,
    z: number,
    color: Color3,
    parent: Instance,
    options: PartOptions?
): Part
    return Build.part(name, size, CFrame.new(x, baseY + size.Y / 2, z), color, parent, options)
end

-- A flat cylinder lying on the ground, like a clearing or a pool.
function Build.disc(
    name: string,
    diameter: number,
    thickness: number,
    centre: Vector3,
    color: Color3,
    parent: Instance,
    options: PartOptions?
): Part
    local opts: PartOptions = options or {}
    opts.shape = Enum.PartType.Cylinder
    local cframe = CFrame.new(centre) * CFrame.Angles(0, 0, math.rad(90))
    return Build.part(name, Vector3.new(thickness, diameter, diameter), cframe, color, parent, opts)
end

-- A flat strip between two points on the ground, used for paths. `from.Y` is its centre height.
function Build.strip(
    name: string,
    from: Vector3,
    to: Vector3,
    width: number,
    color: Color3,
    parent: Instance,
    thickness: number?
): Part
    local flatFrom = Vector3.new(from.X, from.Y, from.Z)
    local flatTo = Vector3.new(to.X, from.Y, to.Z)
    local length = (flatTo - flatFrom).Magnitude
    local middle = (flatFrom + flatTo) / 2
    local cframe = CFrame.lookAt(middle, flatTo)
    return Build.part(name, Vector3.new(width, thickness or 0.4, length), cframe, color, parent, { castShadow = false })
end

-- A flat slab from `min` to `max` (world X and Z) with its top at `topY`, leaving the
-- holes open (the Caverns shaft, the Camp stream). Returns the pieces.
function Build.slabWithHoles(
    name: string,
    min: Vector2,
    max: Vector2,
    holes: { Hole },
    topY: number,
    thickness: number,
    color: Color3,
    parent: Instance,
    options: PartOptions?
): { Part }
    local rects: { SlabCut.Rect } = {}
    for _, hole in holes do
        table.insert(rects, { x0 = hole.min.X, z0 = hole.min.Y, x1 = hole.max.X, z1 = hole.max.Y })
    end
    local parts: { Part } = {}
    local y = topY - thickness / 2
    for i, rect in SlabCut.cut({ x0 = min.X, z0 = min.Y, x1 = max.X, z1 = max.Y }, rects) do
        local size = Vector3.new(rect.x1 - rect.x0, thickness, rect.z1 - rect.z0)
        local cframe = CFrame.new((rect.x0 + rect.x1) / 2, y, (rect.z0 + rect.z1) / 2)
        table.insert(parts, Build.part(`{name}_{i}`, size, cframe, color, parent, options))
    end
    return parts
end

-- The same with a single hole.
function Build.slabWithHole(
    name: string,
    min: Vector2,
    max: Vector2,
    holeMin: Vector2,
    holeMax: Vector2,
    topY: number,
    thickness: number,
    color: Color3,
    parent: Instance,
    options: PartOptions?
): { Part }
    return Build.slabWithHoles(
        name,
        min,
        max,
        { { min = holeMin, max = holeMax } },
        topY,
        thickness,
        color,
        parent,
        options
    )
end

-- A flat-topped ramp `width` studs wide whose top surface runs from `from` to `to`.
function Build.ramp(
    name: string,
    from: Vector3,
    to: Vector3,
    width: number,
    thickness: number,
    color: Color3,
    parent: Instance,
    options: PartOptions?
): Part
    local length = (to - from).Magnitude
    local frame = CFrame.lookAt((from + to) / 2, to)
    local cframe = frame * CFrame.new(0, -thickness / 2, 0)
    return Build.part(name, Vector3.new(width, thickness, length), cframe, color, parent, options)
end

function Build.model(name: string, parent: Instance): Model
    local model = Instance.new("Model")
    model.Name = name
    model.Parent = parent
    return model
end

function Build.folder(name: string, parent: Instance): Folder
    local folder = Instance.new("Folder")
    folder.Name = name
    folder.Parent = parent
    return folder
end

-- A floating name label for a location.
function Build.label(text: string, subtitle: string, position: Vector3, parent: Instance, maxDistance: number?): Part
    local anchor = Build.part(
        "Label",
        Vector3.new(1, 1, 1),
        CFrame.new(position),
        Color3.new(1, 1, 1),
        parent,
        { transparency = 1, canCollide = false, castShadow = false }
    )
    anchor.CanQuery = false
    anchor.CanTouch = false

    local gui = Instance.new("BillboardGui")
    gui.Size = UDim2.fromOffset(320, 70)
    gui.LightInfluence = 0
    -- Short by default so far-off labels don't clutter the view.
    gui.MaxDistance = maxDistance or 220
    gui.AlwaysOnTop = false
    gui.Parent = anchor
    -- The client shrinks place names on phones and with distance, and hides them in cutscenes.
    gui:SetAttribute("BaseWidth", 320)
    gui:SetAttribute("BaseHeight", 70)
    CollectionService:AddTag(gui, "PlaceLabel")

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Size = UDim2.fromScale(1, 0.6)
    title.FontFace = Font.new(UiArt.TitleFont)
    title.TextScaled = true
    title.TextColor3 = Color3.fromHex("#F4EBD8")
    title.TextStrokeColor3 = Color3.fromHex("#2B2A33")
    title.TextStrokeTransparency = 0.2
    title.Text = text
    title.Parent = gui

    local sub = Instance.new("TextLabel")
    sub.BackgroundTransparency = 1
    sub.Position = UDim2.fromScale(0, 0.6)
    sub.Size = UDim2.fromScale(1, 0.4)
    sub.Font = Enum.Font.Garamond
    sub.TextScaled = true
    sub.TextColor3 = Color3.fromHex("#F4EBD8")
    sub.TextStrokeColor3 = Color3.fromHex("#2B2A33")
    sub.TextStrokeTransparency = 0.3
    sub.Text = subtitle
    sub.Name = "Subtitle"
    sub.Parent = gui

    return anchor
end

-- Marks a part with the look it takes on when its component is restored.
-- The client reads these attributes and applies them for players who restored it.
function Build.restoredLook(part: BasePart, color: Color3, material: Enum.Material?, transparency: number?)
    part:SetAttribute("RestoredColor", color)
    if material ~= nil then
        part:SetAttribute("RestoredMaterial", material.Name)
    end
    if transparency ~= nil then
        part:SetAttribute("RestoredTransparency", transparency)
    end
end

return Build
