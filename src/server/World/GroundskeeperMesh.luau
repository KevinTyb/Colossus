--!strict

--[[
    Builds the Groundskeeper from the final art: the model imported from Blender
    into ServerStorage.Art.Groundskeeper (13 MeshParts named GK_*).

    It produces the same structure as the placeholder in Groundskeeper.luau, so the
    restoration code and the client don't need to know which one they got: a root
    Model with a ColossusId, four component Models tagged "ColossusComponent", the
    "Restored..." attributes the client applies per player, and the head anchor
    tagged "ColossusAwaken".

    The art is built in the restored pose. This turns it into the dormant pose:
    the missing panel and leg plate are hidden, the arms rest on the ground, and
    the glow pieces are dark until their component is repaired.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Palette = require(script.Parent.Palette)

local COLOSSUS_ID = "Groundskeeper"
-- How far the arms swing forward and down from the raised pose to rest on the ground while dormant.
local DORMANT_ARM_DEGREES = 60

local REQUIRED = {
    "GK_Body",
    "GK_Overgrowth",
    "GK_Frame",
    "GK_Frame_PanelR",
    "GK_Frame_LegPlateFL",
    "GK_Actuator_ArmL",
    "GK_Actuator_ArmR",
    "GK_Energy",
    "GK_Energy_Conduits",
    "GK_Core",
    "GK_Core_Glass",
    "GK_Core_Heart",
    "GK_Eyes",
}

local GroundskeeperMesh = {}

-- Finds every GK_ MeshPart in the template by name, or returns nil if any is missing.
local function collectParts(model: Model): { [string]: BasePart }?
    local parts: { [string]: BasePart } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            parts[descendant.Name] = descendant
        end
    end
    for _, name in REQUIRED do
        if (parts :: { [string]: BasePart? })[name] == nil then
            warn(`[GroundskeeperMesh] The art model is missing {name}; using the placeholder instead`)
            return nil
        end
    end
    return parts
end

-- How far in front of his feet the repair and awaken points stand (past the dais edge).
local PROMPT_POINT_FRONT = 12
-- Just above the plinth's sockets (KeeperPlinth), an easy reach.
local PROMPT_POINT_HEIGHT = 4.4

local function componentModel(parent: Model, componentId: string): Model
    local model = Build.model(componentId, parent)
    model:SetAttribute("ColossusId", COLOSSUS_ID)
    model:SetAttribute("ComponentId", componentId)
    return model
end

-- Tags last, once the primary part is inside, so services see a complete component.
local function tagComponent(model: Model, primary: BasePart)
    model.PrimaryPart = primary
    CollectionService:AddTag(model, "ColossusComponent")
end

local function component(parent: Model, componentId: string, primary: BasePart, members: { BasePart }): Model
    local model = componentModel(parent, componentId)
    for _, part in members do
        part.Parent = model
    end
    tagComponent(model, primary)
    return model
end

local function glow(part: BasePart, dormantColor: Color3, dormantMaterial: Enum.Material)
    part.Color = dormantColor
    part.Material = dormantMaterial
    part.CanCollide = false
    part.CastShadow = false
end

-- The template, if the art has been imported into this place.
function GroundskeeperMesh.template(): Model?
    local storage = game:GetService("ServerStorage")
    local art = storage:FindFirstChild("Art")
    local template = if art ~= nil then art:FindFirstChild("Groundskeeper") else nil
    if template ~= nil and template:IsA("Model") then
        return template
    end
    return nil
end

--[[
    Builds the Groundskeeper from the template, standing on `origin` with its front
    along origin's +Z (the same convention as the placeholder). Returns nil if the
    template is incomplete, so the caller can fall back to the placeholder.
]]
function GroundskeeperMesh.build(template: Model, origin: CFrame, parent: Instance): Model?
    local source = template:Clone()
    local parts = collectParts(source)
    if parts == nil then
        source:Destroy()
        return nil
    end

    for _, part in parts do
        part.Anchored = true
        -- The FBX importer can bake Blender's Z-up axis change into each part's pivot as a
        -- 90 degree tilt. Keep the pivot position but drop its rotation, so the pivots are
        -- upright and PivotTo/arm rotation work in world axes.
        part.PivotOffset = CFrame.new(part.PivotOffset.Position)
    end

    local root = Build.model("VV_Groundskeeper", parent)
    root:SetAttribute("ColossusId", COLOSSUS_ID)
    root:SetAttribute("ArtVersion", "Mesh")
    root.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

    -- Body: not a component. The eyes are the anchor for the Awaken prompt.
    local body = Build.model("Body", root)
    local bodyPart = parts.GK_Body
    for _, name in { "GK_Body", "GK_Overgrowth", "GK_Eyes" } do
        parts[name].Parent = body
    end
    -- The mossy cape is solid too, so you can climb his back without passing through it.
    parts.GK_Overgrowth.CanCollide = true
    local eyes = parts.GK_Eyes
    glow(eyes, Palette.Ink, Enum.Material.SmoothPlastic)
    eyes:SetAttribute("AwakenedColor", Palette.CoreTeal)
    eyes:SetAttribute("ColossusId", COLOSSUS_ID)
    CollectionService:AddTag(eyes, "ColossusAwaken")

    -- 1. Frame: the right panel and the front-left leg plate are missing while dormant.
    local frame = parts.GK_Frame
    for _, name in { "GK_Frame_PanelR", "GK_Frame_LegPlateFL" } do
        local missing = parts[name]
        missing.Transparency = 1
        missing.CanCollide = false
        Build.restoredLook(missing, missing.Color, nil, 0)
    end
    component(root, "Frame", frame, { frame, parts.GK_Frame_PanelR, parts.GK_Frame_LegPlateFL })

    -- 2. Actuator: each arm is its own Model pivoting at the shoulder, so the client can lift it.
    local actuator = componentModel(root, "Actuator")
    for _, name in { "GK_Actuator_ArmL", "GK_Actuator_ArmR" } do
        local armPart = parts[name]
        armPart.CanCollide = false
        local arm = Build.model(if name == "GK_Actuator_ArmL" then "ArmL" else "ArmR", actuator)
        local shoulder = armPart:GetPivot()
        armPart.Parent = arm
        arm.WorldPivot = shoulder
        arm:PivotTo(shoulder * CFrame.Angles(math.rad(DORMANT_ARM_DEGREES), 0, 0))
        arm:SetAttribute("RestoredRotationX", -DORMANT_ARM_DEGREES)
    end
    tagComponent(actuator, parts.GK_Actuator_ArmL)

    -- 3. Energy system: the conduits light teal along the spine when repaired.
    local conduits = parts.GK_Energy_Conduits
    glow(conduits, Palette.StoneShadow, Enum.Material.SmoothPlastic)
    Build.restoredLook(conduits, Palette.CoreTeal, Enum.Material.Neon)
    component(root, "EnergySystem", parts.GK_Energy, { parts.GK_Energy, conduits })

    -- 4. Core: the lantern's glass and heart glow when the core is installed.
    local glass = parts.GK_Core_Glass
    glow(glass, Palette.CaveMid, Enum.Material.Glass)
    glass.Transparency = 0.3
    Build.restoredLook(glass, Palette.TealPale, Enum.Material.Glass, 0.2)
    local heart = parts.GK_Core_Heart
    glow(heart, Palette.TealDeep, Enum.Material.SmoothPlastic)
    Build.restoredLook(heart, Palette.CoreTeal, Enum.Material.Neon)
    heart:SetAttribute("LightWhenRestored", true)
    heart:SetAttribute("CoreGlow", true)
    local light = Instance.new("PointLight")
    light.Color = Palette.CoreTeal
    light.Range = 18
    light.Brightness = 2
    light.Shadows = false
    light.Enabled = false
    light.Parent = heart
    component(root, "Core", parts.GK_Core, { parts.GK_Core, glass, heart })

    -- Stand it on the ground at `origin`: the pivot is the art's origin, between its feet
    -- (not the middle of the body's box, which the staff and the stoop pull off to one side).
    -- With a PrimaryPart the model's pivot is that part's pivot, so set it on the part.
    root.PrimaryPart = bodyPart
    local feet = bodyPart:GetPivot().Position
    bodyPart.PivotOffset = bodyPart.CFrame:ToObjectSpace(CFrame.new(feet))
    root:PivotTo(origin)

    -- Repair and awaken at his feet: an invisible point in front of him for each
    -- component (and one for Awaken), so nobody has to climb him or aim at his head.
    -- RestorationService puts each prompt on its point instead of on the part itself.
    local function promptPoint(owner: Instance, x: number): BasePart
        local point = Build.part(
            "PromptPoint",
            Vector3.new(1, 1, 1),
            origin * CFrame.new(x, PROMPT_POINT_HEIGHT, PROMPT_POINT_FRONT),
            Palette.Ink,
            owner,
            { canCollide = false }
        )
        point.Transparency = 1
        point.CanQuery = false
        point.CanTouch = false
        point.CastShadow = false
        return point
    end
    for i, componentId in { "Frame", "Actuator", "EnergySystem", "Core" } do
        local model = root:FindFirstChild(componentId)
        if model ~= nil then
            promptPoint(model, (i - 2.5) * 4.5)
        end
    end
    local awakenPoint = promptPoint(root, 0)
    awakenPoint.Name = "AwakenPoint"
    local link = Instance.new("ObjectValue")
    link.Name = "PromptPoint"
    link.Value = awakenPoint
    link.Parent = eyes
    -- Once awake, he talks to you from the same spot (DialogueController), looking at his eyes.
    awakenPoint:SetAttribute("DialogueId", "Groundskeeper")
    local face = Instance.new("ObjectValue")
    face.Name = "Face"
    face.Value = eyes
    face.Parent = awakenPoint
    CollectionService:AddTag(awakenPoint, "DialogueNpc")

    source:Destroy()
    return root
end

return GroundskeeperMesh
