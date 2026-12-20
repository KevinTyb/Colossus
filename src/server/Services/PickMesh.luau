--!strict

--[[
    Builds the Restorer's Pick, the mining tool, in the right hand or on its holster on
    the back.

    Final art goes in ServerStorage.Art.MiningPick: MeshParts named MP_Handle, MP_Head
    and any others (MP_Vial glows teal). The art's origin is the grip, where the hand
    holds the handle; the handle runs from the grip towards MP_Head, and the whole pick
    is turned so that runs forward from the fist (the hand's -Z), whichever way it was
    exported. Without the art, a brass placeholder stands in.
]]

local ServerStorage = game:GetService("ServerStorage")

local SwordMesh = require(script.Parent.SwordMesh)

local PickMesh = {}

local BRASS = Color3.fromHex("#C8963E")
local DARK_BRASS = Color3.fromHex("#8C6A3A")
local WOOD = Color3.fromHex("#6B4A2B")
local TEAL = Color3.fromHex("#3EF2D0")
-- Grip to the middle of the head, in studs (the art is 3.47 studs long in all).
local HEAD_DISTANCE = 2.85

local function welded(part: BasePart, grip: BasePart, relative: CFrame, model: Model)
    part.Anchored = false
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.CFrame = grip.CFrame * relative
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = grip
    weld.Part1 = part
    weld.Parent = part
    part.Parent = model
end

local function block(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.Material = material
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    return part
end

-- The placeholder: a wooden handle with a brass pick-hammer head and a teal vial.
local function placeholder(grip: BasePart, model: Model)
    welded(
        block("Handle", Vector3.new(0.28, 0.28, 3.3), WOOD, Enum.Material.Wood),
        grip,
        CFrame.new(0, 0, -1.25),
        model
    )
    welded(
        block("Collar", Vector3.new(0.4, 0.4, 0.35), DARK_BRASS, Enum.Material.Metal),
        grip,
        CFrame.new(0, 0, -2.55),
        model
    )
    -- The head crosses the handle's end: a hammer face below, a pick spike above.
    welded(
        block("Head", Vector3.new(0.42, 0.7, 0.55), BRASS, Enum.Material.Metal),
        grip,
        CFrame.new(0, 0, -2.95),
        model
    )
    welded(
        block("Spike", Vector3.new(0.26, 1.25, 0.3), BRASS, Enum.Material.Metal),
        grip,
        CFrame.new(0, 0.9, -2.85) * CFrame.Angles(math.rad(-14), 0, 0),
        model
    )
    welded(
        block("Hammer", Vector3.new(0.5, 0.55, 0.62), DARK_BRASS, Enum.Material.Metal),
        grip,
        CFrame.new(0, -0.55, -2.95),
        model
    )
    local vial = block("Vial", Vector3.new(0.16, 0.42, 0.16), TEAL, Enum.Material.Neon)
    vial.CastShadow = false
    welded(vial, grip, CFrame.new(0.27, 0, -2.95), model)
end

local function fromArt(template: Model, grip: BasePart, model: Model): boolean
    local handle = template:FindFirstChild("MP_Handle", true)
    local head = template:FindFirstChild("MP_Head", true)
    if handle == nil or not handle:IsA("BasePart") or head == nil or not head:IsA("BasePart") then
        warn("[PickMesh] Art.MiningPick needs MP_Handle and MP_Head parts; using the placeholder")
        return false
    end
    local origin = handle:GetPivot().Position
    local toward = head.Position - origin
    local templateGrip = CFrame.new(origin) * SwordMesh.alignment(toward)
    -- The importer can bring art in at any scale (centimetres as studs, say), so the pick
    -- is sized so its head sits HEAD_DISTANCE from the grip, like the placeholder's.
    local scale = if toward.Magnitude > 0.01 then HEAD_DISTANCE / toward.Magnitude else 1
    for _, source in template:GetDescendants() do
        if source:IsA("BasePart") then
            local part = source:Clone()
            part.Size = part.Size * scale
            part.Name = string.gsub(source.Name, "^MP_", "")
            if part.Name == "Vial" then
                part.Material = Enum.Material.Neon
                part.Color = TEAL
                part.CastShadow = false
            end
            local relative = templateGrip:ToObjectSpace(source.CFrame)
            welded(part, grip, relative.Rotation + relative.Position * scale, model)
        end
    end
    return true
end

-- The pick, in the hand or (with `holster`) on the body. nil if the character lacks the part.
function PickMesh.build(character: Model, holster: SwordMesh.Holster?): Model?
    local grip = SwordMesh.gripFor(character, holster)
    if grip == nil then
        return nil
    end
    local model = Instance.new("Model")
    grip.Parent = model
    local art = ServerStorage:FindFirstChild("Art")
    local template = if art ~= nil then art:FindFirstChild("MiningPick") else nil
    local built = false
    if template ~= nil and template:IsA("Model") then
        local ok, result = pcall(fromArt, template, grip, model)
        built = ok and result == true
        if not ok then
            warn(`[PickMesh] The pick art failed to build, using the placeholder: {result}`)
        end
    end
    if not built then
        for _, child in model:GetChildren() do
            if child ~= grip then
                child:Destroy()
            end
        end
        placeholder(grip, model)
    end
    model:SetAttribute("Holstered", holster ~= nil)
    model:SetAttribute("ArtVersion", if built then "Mesh" else "Placeholder")
    return model
end

return PickMesh
