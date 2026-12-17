--!strict

--[[
    Small helpers for building greybox geometry from code.
    Every part is anchored. Names follow the art bible: VV_<Family>_<Type>_<Size>_<Variant>.
]]

local Build = {}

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

--[[
    The 3D Importer makes one SurfaceAppearance per Blender material, but only one of
    them carries the baked maps. Roblox renders just one, so an empty one can win and
    the part shows plain grey. Keeps the first one with a ColorMap and removes the rest.
]]
function Build.keepTexturedSurface(part: BasePart)
    local kept = false
    for _, child in part:GetChildren() do
        if child:IsA("SurfaceAppearance") then
            if not kept and child.ColorMap ~= "" then
                kept = true
            else
                child:Destroy()
            end
        end
    end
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

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Size = UDim2.fromScale(1, 0.6)
    title.Font = Enum.Font.FredokaOne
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
    sub.Font = Enum.Font.GothamMedium
    sub.TextScaled = true
    sub.TextColor3 = Color3.fromHex("#F4EBD8")
    sub.TextStrokeColor3 = Color3.fromHex("#2B2A33")
    sub.TextStrokeTransparency = 0.3
    sub.Text = subtitle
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
