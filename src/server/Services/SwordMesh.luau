--!strict

--[[
    Builds the Restorer's Blade (the sword alternative to the gauntlet) from the art in
    ServerStorage.Art.Sword_T1 and Sword_T2: MeshParts named SWn_Blade, SWn_Guard,
    SWn_Seams, SWn_Gem1..3, SWn_Aura, SWn_AuraSpiral and the markers SWn_AuraBase and
    SWn_AuraTip.

    The art's origin is the grip centre, which is the R15 RightHand's centre, in the
    hand's own axes, with the blade pointing forward from the fist (-Z). So every piece
    is placed relative to the hand and welded to it.

    The gems show the tier: the first `tier` gems glow teal, the rest stay dark. The
    aura shell and the spiral glow brighter with the player's level; the spiral is
    joined with a Motor6D named "AuraSpin" so each client can spin it round the blade
    (SwordAuraController). Returns nil if the tier has no art or the character no hand.
]]

local ServerStorage = game:GetService("ServerStorage")

local SwordMesh = {}

local TEAL = Color3.fromHex("#3EF2D0")
local DARK_GEM = Color3.fromHex("#2B3A3E")

local REQUIRED = { "Blade", "Guard", "Seams", "Gem1", "Gem2", "Gem3" }
local OPTIONAL = { "Aura", "AuraSpiral" }

-- The template for a tier, if its art has been imported into this place.
function SwordMesh.template(tier: number): Model?
    local art = ServerStorage:FindFirstChild("Art")
    local template = if art ~= nil then art:FindFirstChild(`Sword_T{tier}`) else nil
    if template ~= nil and template:IsA("Model") then
        return template
    end
    return nil
end

local function findPart(template: Model, name: string): BasePart?
    local found = template:FindFirstChild(name, true)
    if found ~= nil and found:IsA("BasePart") then
        return found
    end
    return nil
end

--[[
    Clones the tier's sword into the character's right hand. `level` sets how strong the
    aura starts (clients keep it up to date for their own player). Returns the Model
    (not yet parented) or nil.
]]
function SwordMesh.build(tier: number, level: number, character: Model): Model?
    local template = SwordMesh.template(tier)
    if template == nil then
        return nil
    end
    local hand = character:FindFirstChild("RightHand")
    if hand == nil or not hand:IsA("BasePart") then
        return nil
    end
    local blade = findPart(template, `SW{tier}_Blade`)
    if blade == nil then
        warn(`[SwordMesh] Sword_T{tier} is missing SW{tier}_Blade`)
        return nil
    end
    local templateGrip = CFrame.new(blade:GetPivot().Position)
    local model = Instance.new("Model")
    model:SetAttribute("AuraLevel", level)

    local placed: { [string]: BasePart } = {}
    local function place(suffix: string, required: boolean): BasePart?
        local source = findPart(template, `SW{tier}_{suffix}`)
        if source == nil then
            if required then
                warn(`[SwordMesh] Sword_T{tier} is missing SW{tier}_{suffix}`)
            end
            return nil
        end
        local part = source:Clone()
        part.Name = suffix
        part.Anchored = false
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.CFrame = hand.CFrame * templateGrip:ToObjectSpace(source.CFrame)
        part.Parent = model
        placed[suffix] = part
        return part
    end

    for _, suffix in REQUIRED do
        if place(suffix, true) == nil then
            model:Destroy()
            return nil
        end
    end
    for _, suffix in OPTIONAL do
        place(suffix, false)
    end
    -- The blade's two ends, so clients know its axis; invisible.
    for _, suffix in { "AuraBase", "AuraTip" } do
        local marker = place(suffix, false)
        if marker ~= nil then
            marker.Transparency = 1
            marker.CastShadow = false
        end
    end

    -- Everything but the spiral is welded straight to the hand.
    for suffix, part in placed do
        if suffix ~= "AuraSpiral" then
            local weld = Instance.new("WeldConstraint")
            weld.Part0 = hand
            weld.Part1 = part
            weld.Parent = part
        end
    end

    local seams = placed.Seams
    seams.Material = Enum.Material.Neon
    seams.Color = TEAL
    seams.CastShadow = false
    for i = 1, 3 do
        local gem = placed[`Gem{i}`]
        local lit = i <= tier
        gem.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
        gem.Color = if lit then TEAL else DARK_GEM
        gem.CastShadow = false
    end
    local aura: BasePart? = placed.Aura
    if aura ~= nil then
        aura.Material = Enum.Material.Neon
        aura.Color = TEAL
        aura.CastShadow = false
        aura.Transparency = SwordMesh.auraTransparency(level, false)
    end
    local spiral: BasePart? = placed.AuraSpiral
    if spiral ~= nil then
        spiral.Material = Enum.Material.Neon
        spiral.Color = TEAL
        spiral.CastShadow = false
        spiral.Transparency = SwordMesh.auraTransparency(level, true)
        -- Spun round the grip's Z axis (the blade's axis) by each client.
        local motor = Instance.new("Motor6D")
        motor.Name = "AuraSpin"
        motor.Part0 = hand
        motor.Part1 = spiral
        motor.C0 = CFrame.identity
        motor.C1 = spiral.CFrame:ToObjectSpace(hand.CFrame)
        motor.Parent = spiral
    end
    return model
end

-- How see-through the aura is at a level: faint at level 1, strong by level 10.
function SwordMesh.auraTransparency(level: number, spiral: boolean): number
    local strength = math.clamp((level - 1) / 9, 0, 1)
    if spiral then
        return 0.75 - strength * 0.55
    end
    return 0.92 - strength * 0.4
end

return SwordMesh
