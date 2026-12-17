--!strict

--[[
    Builds the Engineering Gauntlet from the final art: the models imported from Blender
    into ServerStorage.Art.Gauntlet_T1 and Gauntlet_T2 (five MeshParts named GTn_*).

    The art's origin is the wrist centre, with the fingers along -Y, the elbow along +Y,
    the back of the hand along +X and the thumb along -Z. That is the rest pose of an
    R15 right arm, so each piece only needs to be placed at the wrist:
      - the sleeve and the gauge follow the lower arm,
      - the hand cover and the vial follow the hand,
    so the gauntlet bends at the wrist with the avatar's animations.

    Returns nil if the tier has no art or the character has no R15 wrist attachments,
    so the caller can fall back to the placeholder.
]]

local ServerStorage = game:GetService("ServerStorage")

local Build = require(script.Parent.Parent.World.Build)

local GauntletMesh = {}

type Piece = { suffix: string, onHand: boolean }

local PIECES: { Piece } = {
    { suffix = "Sleeve", onHand = false },
    { suffix = "Gauge", onHand = false },
    { suffix = "Hand", onHand = true },
    { suffix = "VialGlass", onHand = true },
    { suffix = "VialHeart", onHand = true },
}

local VIAL_COLORS: { [number]: Color3 } = {
    [1] = Color3.fromHex("#5FD3C2"),
    [2] = Color3.fromHex("#3EF2D0"),
}

-- The template for a tier, if its art has been imported into this place.
function GauntletMesh.template(tier: number): Model?
    local art = ServerStorage:FindFirstChild("Art")
    local template = if art ~= nil then art:FindFirstChild(`Gauntlet_T{tier}`) else nil
    if template ~= nil and template:IsA("Model") then
        return template
    end
    return nil
end

-- The world CFrame of the wrist on a limb, upright in the limb's own axes.
local function wristOn(limb: BasePart): CFrame?
    local attachment = limb:FindFirstChild("RightWristRigAttachment")
    if attachment == nil or not attachment:IsA("Attachment") then
        return nil
    end
    return limb.CFrame * CFrame.new(attachment.Position)
end

local function findPart(template: Model, name: string): BasePart?
    local found = template:FindFirstChild(name, true)
    if found ~= nil and found:IsA("BasePart") then
        return found
    end
    return nil
end

--[[
    Clones the tier's art onto the character's right arm, welded and massless.
    Returns the gauntlet Model (not yet parented) or nil.
]]
function GauntletMesh.build(tier: number, character: Model): Model?
    local template = GauntletMesh.template(tier)
    if template == nil then
        return nil
    end
    local hand = character:FindFirstChild("RightHand")
    local lowerArm = character:FindFirstChild("RightLowerArm")
    if hand == nil or lowerArm == nil or not hand:IsA("BasePart") or not lowerArm:IsA("BasePart") then
        return nil
    end
    local handWrist = wristOn(hand)
    local armWrist = wristOn(lowerArm)
    if handWrist == nil or armWrist == nil then
        return nil
    end

    -- Every object's Blender origin is the wrist, and the importer keeps it as each
    -- part's pivot. Take its position from the sleeve, upright in world axes (the
    -- template is imported unrotated), and place every part relative to it.
    local sleeve = findPart(template, `GT{tier}_Sleeve`)
    if sleeve == nil then
        warn(`[GauntletMesh] Gauntlet_T{tier} is missing GT{tier}_Sleeve; using the placeholder`)
        return nil
    end
    local templateWrist = CFrame.new(sleeve:GetPivot().Position)
    local model = Instance.new("Model")
    for _, piece in PIECES do
        local source = findPart(template, `GT{tier}_{piece.suffix}`)
        if source == nil then
            warn(`[GauntletMesh] Gauntlet_T{tier} is missing GT{tier}_{piece.suffix}; using the placeholder`)
            model:Destroy()
            return nil
        end
        local part = source:Clone()
        Build.keepTexturedSurface(part)
        part.Name = piece.suffix
        part.Anchored = false
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.CastShadow = piece.suffix ~= "VialHeart"
        if piece.suffix == "VialGlass" then
            part.Material = Enum.Material.Glass
            part.Transparency = 0.35
        elseif piece.suffix == "VialHeart" then
            part.Material = Enum.Material.Neon
            part.Color = VIAL_COLORS[tier] or part.Color
        end
        local limb: BasePart = if piece.onHand then hand else lowerArm
        local wrist: CFrame = if piece.onHand then handWrist else armWrist
        part.CFrame = wrist * templateWrist:ToObjectSpace(source.CFrame)
        local weld = Instance.new("WeldConstraint")
        weld.Part0 = limb
        weld.Part1 = part
        weld.Parent = part
        part.Parent = model
    end
    return model
end

return GauntletMesh
