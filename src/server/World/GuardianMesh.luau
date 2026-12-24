--!strict

--[[
    Builds the dormant Guardian from the final art: the model imported from Blender
    into ServerStorage.Art.Guardian (17 MeshParts named GD_*).

    The art's origin is the centre between its feet, front along +Z (the core faces
    the Camp), and it is already in the dormant pose: head bowed 35 degrees, core dark.
    Restoring the Guardian (M4) raises the head by rotating GD_Head and GD_Eyes
    -35 degrees about X at the neck pivot.

    Returns false if the template is incomplete, so the caller can build the greybox.
]]

local ServerStorage = game:GetService("ServerStorage")

local Palette = require(script.Parent.Palette)

local GuardianMesh = {}

local REQUIRED = {
    "GD_Torso",
    "GD_Pelvis",
    "GD_Head",
    "GD_Eyes",
    "GD_ArmL",
    "GD_LegL",
    "GD_LegR",
    "GD_Core_Bezel",
    "GD_Core_Glass",
    "GD_Core_Heart",
    "GD_Conduits",
    "GD_Overgrowth",
    "GD_Rubble",
    "GD_PauldronChunk",
}

-- Parts players can walk through: foliage, water and the small glow pieces.
local NO_COLLIDE: { [string]: boolean } = {
    GD_Overgrowth = true,
    GD_Eyes = true,
    GD_Core_Glass = true,
    GD_Core_Heart = true,
    GD_Conduits = true,
    GD_ArmR_ForeConduit = true,
    GD_ArmR_ForeMoss = true,
    GD_HeadMoss = true,
    GD_ArmR_ForePoint = true,
    GD_ArmR_ForePointMoss = true,
    GD_ArmR_ForePointConduit = true,
    GD_Waterfall = true,
    GD_WaterfallSplash = true,
}

-- How far the head is bowed in the art; the restored pose rotates it back by this much.
GuardianMesh.HeadBowDegrees = 35
-- The neck, in the art's space (feet centre, +Z front): the head lifts about this
-- point (GD_Head's own origin in the 24 Dec 2026 export).
GuardianMesh.Neck = Vector3.new(0, 90, 1.5)

--[[
    His right arm: one piece (GD_ArmR), or since 24 Dec 2026 split so the awakening can
    raise it to point at the World Gate. The split art has GD_ArmR_Shoulder (stays
    still: a tree, moss and the waterfall sit on it), GD_ArmR_Upper (origin at the
    shoulder, (-25.5, 84.5, 0.5)), and GD_ArmR_Fore with GD_ArmR_ForeConduit and
    GD_ArmR_ForeMoss (origin at the elbow, (-29, 62, 3)). GD_HeadMoss moves with the head.
]]
local ARM_PIECES = { "GD_ArmR_Upper", "GD_ArmR_Fore" }
-- The pointing hand (Kevin: a closed fist, one finger out), an alternative forearm with
-- the same elbow origin. Hidden: only the awakening scene shows it, as the arm rises.
local POINT_PIECES = { "GD_ArmR_ForePoint", "GD_ArmR_ForePointMoss", "GD_ArmR_ForePointConduit" }

-- The template, if the art has been imported into this place.
function GuardianMesh.template(): Model?
    local art = ServerStorage:FindFirstChild("Art")
    local template = if art ~= nil then art:FindFirstChild("Guardian") else nil
    if template ~= nil and template:IsA("Model") then
        return template
    end
    return nil
end

local function collectParts(model: Model): { [string]: BasePart }?
    local parts: { [string]: BasePart } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            parts[descendant.Name] = descendant
        end
    end
    local found = parts :: { [string]: BasePart? }
    for _, name in REQUIRED do
        if found[name] == nil then
            warn(`[GuardianMesh] The art model is missing {name}; using the greybox Guardian instead`)
            return nil
        end
    end
    if found.GD_ArmR == nil and (found[ARM_PIECES[1]] == nil or found[ARM_PIECES[2]] == nil) then
        warn("[GuardianMesh] The art model is missing GD_ArmR; using the greybox Guardian instead")
        return nil
    end
    return parts
end

local function look(part: BasePart, color: Color3, material: Enum.Material, transparency: number?)
    part.Color = color
    part.Material = material
    part.Transparency = transparency or 0
    part.CastShadow = false
end

--[[
    Fills `into` with the Guardian's parts, standing at `origin` (feet centre, front
    along origin's +Z). Returns true on success; on false `into` is left empty.
]]
function GuardianMesh.build(template: Model, origin: CFrame, into: Model): boolean
    local source = template:Clone()
    local parts = collectParts(source)
    if parts == nil then
        source:Destroy()
        return false
    end

    -- GD_Overgrowth's pivot is the art origin (feet centre). Every other part is placed
    -- relative to it, upright in world axes (the template is imported unrotated).
    local artOrigin = CFrame.new(parts.GD_Overgrowth:GetPivot().Position)
    for name, part in parts do
        local offset = artOrigin:ToObjectSpace(part.CFrame)
        -- The importer can bake a tilt into pivots; keep the position, drop the rotation.
        part.PivotOffset = CFrame.new(part.PivotOffset.Position)
        part.Anchored = true
        part.CanCollide = not NO_COLLIDE[name]
        part.CanQuery = part.CanCollide
        part.CanTouch = false
        part.CFrame = origin * offset
        part.Parent = into
    end

    -- Dormant looks for the flat-colour pieces.
    look(parts.GD_Eyes, Palette.Ink, Enum.Material.SmoothPlastic)
    look(parts.GD_Core_Glass, Palette.CaveMid, Enum.Material.Glass, 0.3)
    look(parts.GD_Core_Heart, Palette.CaveMid, Enum.Material.SmoothPlastic)
    look(parts.GD_Conduits, Palette.StoneShadow, Enum.Material.SmoothPlastic)
    for _, name in POINT_PIECES do
        local piece = (parts :: { [string]: BasePart? })[name]
        if piece ~= nil then
            piece:SetAttribute("PointShownTransparency", piece.Transparency)
            piece.Transparency = 1
        end
    end
    local foreConduit = (parts :: { [string]: BasePart? }).GD_ArmR_ForeConduit
    if foreConduit ~= nil then
        look(foreConduit, Palette.StoneShadow, Enum.Material.SmoothPlastic)
        foreConduit:SetAttribute("AwakenedColor", Palette.CoreTeal)
    end
    -- The waterfall off his shoulder is left out (Kevin, 24 Dec 2026: it looked odd in
    -- the scenes), so the art's GD_Waterfall and GD_WaterfallSplash are dropped if present.
    for _, name in { "GD_Waterfall", "GD_WaterfallSplash" } do
        local piece = (parts :: { [string]: BasePart? })[name]
        if piece ~= nil then
            piece:Destroy()
        end
    end

    -- What the client changes once he is awake (ColossusController): lit eyes, core and
    -- conduits, the overgrowth gone, the head lifted. Collision never changes.
    for _, name in { "GD_Eyes", "GD_Core_Heart", "GD_Conduits" } do
        parts[name]:SetAttribute("AwakenedColor", Palette.CoreTeal)
    end
    local optional = parts :: { [string]: BasePart? }
    for _, name in { "GD_Overgrowth", "GD_ArmR_ForeMoss", "GD_HeadMoss" } do
        local part = optional[name]
        if part ~= nil then
            part:SetAttribute("AwakenedHidden", true)
        end
    end
    local neck = (origin * CFrame.new(GuardianMesh.Neck)).Position
    for _, name in { "GD_Head", "GD_Eyes", "GD_HeadMoss" } do
        local part = optional[name]
        if part ~= nil then
            part:SetAttribute("AwakenedTurnX", -GuardianMesh.HeadBowDegrees)
            part:SetAttribute("AwakenedPivot", neck)
        end
    end

    into.PrimaryPart = parts.GD_Pelvis
    into:SetAttribute("ArtVersion", "Mesh")
    source:Destroy()
    return true
end

return GuardianMesh
