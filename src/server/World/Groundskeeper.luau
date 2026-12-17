--!strict

--[[
    Placeholder Groundskeeper (art bible: 28 studs tall, 16 x 12 footprint, four short legs,
    pear-shaped body, rake-like arms, planter on its back, lantern core in its belly).

    Built in its dormant pose. Each of the four components is its own Model tagged
    "ColossusComponent". Parts carry "Restored..." attributes that the client applies
    for players who repaired that component, so the geometry stays the same for everyone.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local GroundskeeperMesh = require(script.Parent.GroundskeeperMesh)
local Palette = require(script.Parent.Palette)

local COLOSSUS_ID = "Groundskeeper"

local Groundskeeper = {}

local function component(parent: Model, componentId: string): Model
    local model = Build.model(componentId, parent)
    model:SetAttribute("ColossusId", COLOSSUS_ID)
    model:SetAttribute("ComponentId", componentId)
    return model
end

local function tagComponent(model: Model, primary: BasePart)
    model.PrimaryPart = primary
    CollectionService:AddTag(model, "ColossusComponent")
end

-- Builds the Groundskeeper with its front along origin's +Z. Uses the final art from
-- ServerStorage.Art.Groundskeeper when the place has it, otherwise this placeholder.
function Groundskeeper.build(origin: CFrame, parent: Instance): Model
    local template = GroundskeeperMesh.template()
    if template ~= nil then
        -- Art problems must never stop the server starting: fall back to the placeholder.
        local ok, built = pcall(GroundskeeperMesh.build, template, origin, parent)
        if ok and built ~= nil then
            return built
        elseif not ok then
            warn(`[Groundskeeper] The art failed to build, using the placeholder: {built}`)
            local partial = parent:FindFirstChild("VV_Groundskeeper")
            if partial ~= nil and partial:GetAttribute("ArtVersion") == "Mesh" then
                partial:Destroy()
            end
        end
    end
    return Groundskeeper.buildPlaceholder(origin, parent)
end

-- The M1 part-built placeholder, used until the art is in the place (and in CI builds).
function Groundskeeper.buildPlaceholder(origin: CFrame, parent: Instance): Model
    local root = Build.model("VV_Groundskeeper", parent)
    root:SetAttribute("ColossusId", COLOSSUS_ID)
    root.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

    local function at(x: number, y: number, z: number): CFrame
        return origin * CFrame.new(x, y, z)
    end

    -- Body: not a component. Mossy while dormant, the frame panels are what gets repaired.
    local body = Build.model("Body", root)
    for _, leg in { { 5.5, 4 }, { -5.5, 4 }, { 5.5, -4 }, { -5.5, -4 } } do
        Build.part(
            "VV_Groundskeeper_Leg",
            Vector3.new(3.5, 6, 3.5),
            at(leg[1], 3, leg[2]),
            Palette.StoneMid,
            body,
            { material = Enum.Material.Slate }
        )
    end
    local lower = Build.part("VV_Groundskeeper_BodyLower", Vector3.new(16, 8, 12), at(0, 10, 0), Palette.StoneMid, body)
    lower.Material = Enum.Material.Slate
    Build.part("VV_Groundskeeper_BodyUpper", Vector3.new(12, 8, 10), at(0, 18, -0.5), Palette.StoneMid, body, {
        material = Enum.Material.Slate,
    })
    Build.part("VV_Groundskeeper_Planter", Vector3.new(12, 3, 10), at(0, 23.5, -0.5), Palette.Timber, body)
    for i, bush in { { -3.5, -2.5 }, { 3, -3 }, { 0, 1.5 }, { -3.5, 2.5 }, { 3.5, 2 } } do
        Build.part(
            `VV_Groundskeeper_Overgrowth_{i}`,
            Vector3.new(4, 4, 4),
            at(bush[1], 26, bush[2] - 0.5),
            Palette.Moss,
            body,
            { shape = Enum.PartType.Ball, material = Enum.Material.Grass }
        )
    end

    -- Head: also the anchor for the Awaken prompt.
    local head = Build.part("VV_Groundskeeper_Head", Vector3.new(6, 5, 5), at(0, 17, 8), Palette.StoneMid, body, {
        material = Enum.Material.Slate,
    })
    head:SetAttribute("ColossusId", COLOSSUS_ID)
    CollectionService:AddTag(head, "ColossusAwaken")
    for side = -1, 1, 2 do
        local eye = Build.part(
            "VV_Groundskeeper_Eye",
            Vector3.new(1.4, 1.4, 1.4),
            at(side * 1.5, 17.6, 10.4),
            Palette.Ink,
            body,
            { shape = Enum.PartType.Ball }
        )
        eye:SetAttribute("AwakenedColor", Palette.CoreTeal)
        eye:SetAttribute("AwakenedMaterial", "Neon")
    end

    -- 1. Structural frame: side panels and leg plating. One panel and one plate are missing.
    local frame = component(root, "Frame")
    local panelLeft = Build.part(
        "VV_Groundskeeper_Frame_PanelL",
        Vector3.new(0.8, 6, 9),
        at(8.4, 10, 0),
        Palette.StoneShadow,
        frame,
        { material = Enum.Material.Slate }
    )
    Build.restoredLook(panelLeft, Palette.StoneLight, Enum.Material.SmoothPlastic)
    local panelRight = Build.part(
        "VV_Groundskeeper_Frame_PanelR",
        Vector3.new(0.8, 6, 9),
        at(-8.4, 10, 0),
        Palette.StoneLight,
        frame,
        { transparency = 1, canCollide = false }
    )
    Build.restoredLook(panelRight, Palette.StoneLight, Enum.Material.SmoothPlastic, 0)
    local plate = Build.part(
        "VV_Groundskeeper_Frame_LegPlate",
        Vector3.new(4, 3, 0.6),
        at(5.5, 3.5, 6),
        Palette.StoneLight,
        frame,
        { transparency = 1, canCollide = false }
    )
    Build.restoredLook(plate, Palette.Brass, Enum.Material.Metal, 0)
    tagComponent(frame, panelLeft)

    -- 2. Actuator: two arms, resting forward on the ground. Restored, they lift.
    local actuator = component(root, "Actuator")
    local firstArmPart: BasePart? = nil
    for side = -1, 1, 2 do
        local arm = Build.model(if side < 0 then "ArmR" else "ArmL", actuator)
        local shoulder = at(side * 8.6, 14, 4)
        local dormant = shoulder * CFrame.Angles(math.rad(-40), 0, 0)
        local upper = Build.part(
            "VV_Groundskeeper_Actuator_Arm",
            Vector3.new(2.5, 13, 2.5),
            dormant * CFrame.new(0, -6.5, 0),
            Palette.StoneShadow,
            arm,
            { material = Enum.Material.Slate }
        )
        Build.restoredLook(upper, Palette.Brass, Enum.Material.Metal)
        local hand = Build.part(
            "VV_Groundskeeper_Actuator_Rake",
            Vector3.new(4.5, 1.2, 3),
            dormant * CFrame.new(0, -13.5, 0.5),
            Palette.BrassShadow,
            arm,
            { material = Enum.Material.Metal }
        )
        Build.restoredLook(hand, Palette.Brass, Enum.Material.Metal)
        arm.WorldPivot = shoulder
        -- The client turns the arm by this many degrees around the shoulder when restored.
        arm:SetAttribute("RestoredRotationX", -55)
        if firstArmPart == nil then
            firstArmPart = upper
        end
    end
    tagComponent(actuator, firstArmPart :: BasePart)

    -- 3. Energy system: a housing on the back and a line of conduits down the spine.
    local energy = component(root, "EnergySystem")
    local housing = Build.part(
        "VV_Groundskeeper_Energy_Housing",
        Vector3.new(3.5, 3, 2),
        at(0, 19, -6.5),
        Palette.StoneShadow,
        energy,
        { material = Enum.Material.Slate }
    )
    Build.restoredLook(housing, Palette.StoneLight)
    for i = 1, 4 do
        local conduit = Build.part(
            `VV_Groundskeeper_Energy_Conduit_{i}`,
            Vector3.new(1, 1.6, 0.6),
            at(0, 16.5 - (i - 1) * 2.2, -6.3),
            Palette.StoneShadow,
            energy
        )
        Build.restoredLook(conduit, Palette.CoreTeal, Enum.Material.Neon)
    end
    tagComponent(energy, housing)

    -- 4. Central core: the lantern in the belly. Needs the quest item from the workshop.
    local core = component(root, "Core")
    local lantern = Build.part(
        "VV_Groundskeeper_Core_Lantern",
        Vector3.new(4, 4, 4),
        at(0, 9.5, 6.6),
        Palette.CaveMid,
        core,
        { shape = Enum.PartType.Ball, material = Enum.Material.Glass, transparency = 0.2 }
    )
    Build.restoredLook(lantern, Palette.CoreTeal, Enum.Material.Neon, 0)
    local light = Instance.new("PointLight")
    light.Color = Palette.CoreTeal
    light.Range = 18
    light.Brightness = 2
    light.Enabled = false
    light.Parent = lantern
    lantern:SetAttribute("LightWhenRestored", true)
    lantern:SetAttribute("CoreGlow", true)
    local bezel = Build.part(
        "VV_Groundskeeper_Core_Bezel",
        Vector3.new(0.6, 5.4, 5.4),
        at(0, 9.5, 6.2) * CFrame.Angles(0, math.rad(90), 0),
        Palette.BrassShadow,
        core,
        { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal }
    )
    Build.restoredLook(bezel, Palette.Brass, Enum.Material.Metal)
    tagComponent(core, lantern)

    root.PrimaryPart = lower
    return root
end

return Groundskeeper
