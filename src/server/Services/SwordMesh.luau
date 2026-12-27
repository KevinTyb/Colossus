--!strict

--[[
    Builds the Restorer's Blade (the sword alternative to the gauntlet) from the art in
    ServerStorage.Art.Sword_T1 and Sword_T2: MeshParts named SWn_Blade, SWn_Guard,
    SWn_Seams, SWn_Gem1..3, SWn_Aura, SWn_AuraSpiral and the markers SWn_AuraBase and
    SWn_AuraTip.

    The art's origin is the grip centre, which goes on the R15 RightHand's centre. The
    blade must point forward from the fist (the hand's -Z), whichever way the art was
    exported: the direction from the grip to the tip (SWn_AuraTip, or the blade's middle)
    is measured and the whole sword turned to match. Every piece is placed relative to
    the hand and welded to it.

    The gems show the tier: the first `tier` gems glow teal, the rest stay dark. The
    aura (AuraColor attribute, ember red to start; SwordConfig) is a faint shell and a
    spiral that glow brighter with the player's level; the spiral is
    joined with a Motor6D named "AuraSpin" so each client can spin it round the blade
    (SwordAuraController). Returns nil if the tier has no art or the character no hand.

    Two swords replace the tier's own: the awakened blade (level 10, Sword_T3, pieces SW3_*) and
    any look the player has chosen to wear (Config/SwordLooks, such as Sword_Echo, pieces
    SWE_*). Both are sized to the tier's sword, whatever scale they were imported at.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SwordConfig = require(ReplicatedStorage.Shared.Config.SwordConfig)
local BladeColours = require(ReplicatedStorage.Shared.Config.BladeColours)
local SwordLooks = require(ReplicatedStorage.Shared.Config.SwordLooks)

local SwordMesh = {}

local TEAL = Color3.fromHex("#3EF2D0")
local DARK_GEM = Color3.fromHex("#2B3A3E")

local REQUIRED = { "Blade", "Guard", "Seams", "Gem1", "Gem2", "Gem3" }
local OPTIONAL = { "Aura", "AuraSpiral" }

-- A sword as imported: its model, and what the names of its pieces start with.
export type Art = { model: Model, prefix: string }

local function artNamed(name: string, prefix: string): Art?
    local folder = ServerStorage:FindFirstChild("Art")
    local model = if folder ~= nil then folder:FindFirstChild(name) else nil
    return if model ~= nil and model:IsA("Model") then { model = model, prefix = prefix } else nil
end

-- The art for a sword tier, if it has been imported into this place (a lower tier's art
-- stands in until the higher one is imported).
function SwordMesh.template(tier: number): Art?
    for candidate = tier, 1, -1 do
        local art = artNamed(`Sword_T{candidate}`, `SW{candidate}`)
        if art ~= nil then
            return art
        end
    end
    return nil
end

local function findPart(art: Art, piece: string): BasePart?
    local found = art.model:FindFirstChild(`{art.prefix}_{piece}`, true)
    if found ~= nil and found:IsA("BasePart") then
        return found
    end
    return nil
end

-- The awakened blade is a touch longer than the tier's own.
local AWAKENED_LENGTH = 1.12

-- What a sword is built with, besides its tier and its owner's level.
export type Options = {
    -- Whether the blade has awakened (level 10, after the cutscene).
    fused: boolean?,
    -- Where it hangs, if it isn't in the hand.
    holster: Holster?,
    -- The look its owner wears; their own blade if left out.
    look: SwordLooks.Look?,
    -- The colour of its light, if not the look's own.
    colour: BladeColours.Colour?,
}

type Light = { aura: Color3, glow: Color3, second: Color3 }

-- The colours of a sword's aura, its seams and gems, and the second strand of the aura: those of
-- the colour its owner bought, or of its look, or the usual ones.
local function lightOf(look: SwordLooks.Look?, colour: BladeColours.Colour?, fused: boolean): Light
    if colour ~= nil then
        return {
            aura = Color3.fromHex(colour.aura),
            glow = Color3.fromHex(colour.glow),
            second = Color3.fromHex(colour.second),
        }
    end
    local aura = Color3.fromHex(if look ~= nil and look.aura ~= nil then look.aura else SwordConfig.AuraColorHex)
    return {
        aura = aura,
        glow = if look ~= nil and look.glow ~= nil then Color3.fromHex(look.glow) elseif fused then aura else TEAL,
        second = Color3.fromHex(if look ~= nil and look.second ~= nil then look.second else SwordConfig.DarkColorHex),
    }
end

--[[
    Clones the tier's sword into the character's right hand. `level` sets how strong the
    aura starts (clients keep it up to date for their own player). Returns the Model
    (not yet parented) or nil.
]]
function SwordMesh.build(swordTier: number, level: number, character: Model, options: Options): Model?
    local fused, holster = options.fused == true, options.holster
    local tierArt = SwordMesh.template(swordTier)
    local referenceLength = if tierArt ~= nil then SwordMesh.lengthOf(tierArt) else nil
    local look: SwordLooks.Look? = options.look
    local lookArt = if look ~= nil and look.art ~= nil then artNamed(look.art.model, look.art.prefix) else nil
    if lookArt == nil then
        -- (Or its art hasn't been imported yet: their own blade it is.)
        look = nil
    end
    local instead = lookArt or (if fused then artNamed("Sword_T3", "SW3") else nil)
    local template = instead or tierArt
    if template == nil then
        return nil
    end
    local light = lightOf(look, options.colour, fused)
    local auraColor, second = light.aura, light.second
    local gripHolder = SwordMesh.gripFor(character, holster)
    if gripHolder == nil then
        return nil
    end
    local hand: BasePart = gripHolder
    local blade = findPart(template, "Blade")
    if blade == nil then
        warn(`[SwordMesh] {template.model.Name} is missing {template.prefix}_Blade`)
        return nil
    end
    local grip = blade:GetPivot().Position
    local tipMarker = findPart(template, "AuraTip")
    local toward = (if tipMarker ~= nil then tipMarker.Position else blade.Position) - grip
    local templateGrip = CFrame.new(grip) * SwordMesh.alignment(toward)
    local guard = findPart(template, "Guard")
    if holster ~= nil and holster.flat and guard ~= nil then
        local across = SwordMesh.across(templateGrip, guard)
        if across.X < across.Y then
            templateGrip *= CFrame.Angles(0, 0, math.pi / 2)
        end
    end
    -- Art can come in at any import scale, so a replacement blade is sized to the
    -- regular sword's length (and once awakened, a touch longer and more menacing).
    local scale = 1
    local ownLength = if instead ~= nil then SwordMesh.lengthOf(instead) else nil
    if referenceLength ~= nil and ownLength ~= nil and ownLength > 0.01 then
        scale = referenceLength * (if fused then AWAKENED_LENGTH else 1) / ownLength
    end
    local model = Instance.new("Model")
    hand.Parent = model
    model:SetAttribute("Holstered", holster ~= nil)
    model:SetAttribute("AuraLevel", level)
    model:SetAttribute("AuraColor", auraColor)
    model:SetAttribute("SecondColor", second)

    local placed: { [string]: BasePart } = {}
    local function place(suffix: string, required: boolean): BasePart?
        local source = findPart(template, suffix)
        if source == nil then
            if required then
                warn(`[SwordMesh] {template.model.Name} is missing {template.prefix}_{suffix}`)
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
        local relative = templateGrip:ToObjectSpace(source.CFrame)
        if scale ~= 1 then
            part.Size = part.Size * scale
            relative = relative.Rotation + relative.Position * scale
        end
        part.CFrame = hand.CFrame * relative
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

    -- The awakened blade turns menacing: its seams and gems burn ember red, a red glow
    -- hugs the blade, it lights its surroundings and sheds dark embers. (Another look keeps
    -- its own light, and sheds that.)
    local glow = light.glow
    local seams = placed.Seams
    seams.Material = Enum.Material.Neon
    seams.Color = glow
    seams.CastShadow = false
    for i = 1, 3 do
        local gem = placed[`Gem{i}`]
        local lit = fused or i <= swordTier
        gem.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
        gem.Color = if lit then glow else DARK_GEM
        gem.CastShadow = false
    end
    if fused then
        SwordMesh.dressAwakened(placed.Blade, hand, model, auraColor, second)
    end
    local stage = SwordConfig.stage(level)
    local aura: BasePart? = placed.Aura
    if aura ~= nil then
        aura.Material = Enum.Material.Neon
        aura.Color = auraColor
        aura.CastShadow = false
        aura.Transparency = stage.shell
    end
    local spiral: BasePart? = placed.AuraSpiral
    if spiral ~= nil then
        spiral.Material = Enum.Material.Neon
        spiral.Color = auraColor
        spiral.CastShadow = false
        spiral.Transparency = stage.spiral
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

--[[
    Where a weapon sits when it isn't in use: a part of the body and an offset from it,
    in that part's space. The weapon's grip goes there instead of in the right hand. `flat`
    turns a sword so that its thin side faces the grip's +Y, however its art is made.
]]
export type Holster = { part: string, offset: CFrame, flat: boolean? }

--[[
    An invisible "Grip" part at the weapon's grip, welded to the right hand or to its
    holster on the body. Every piece welds to it, so the weapon moves as one wherever it
    hangs. nil if the character lacks the body part.
]]
function SwordMesh.gripFor(character: Model, holster: Holster?): BasePart?
    local mountName = if holster ~= nil then holster.part else "RightHand"
    local mount = character:FindFirstChild(mountName)
    if mount == nil or not mount:IsA("BasePart") then
        return nil
    end
    local grip = Instance.new("Part")
    grip.Name = "Grip"
    grip.Size = Vector3.one * 0.2
    grip.Transparency = 1
    grip.CanCollide = false
    grip.CanQuery = false
    grip.CanTouch = false
    grip.Massless = true
    grip.CastShadow = false
    grip.CFrame = mount.CFrame * (if holster ~= nil then holster.offset else CFrame.identity)
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = mount
    weld.Part1 = grip
    weld.Parent = grip
    return grip
end

-- How big a piece of the art is along the axes of its grip.
function SwordMesh.across(grip: CFrame, piece: BasePart): Vector3
    local turned, size = grip:ToObjectSpace(piece.CFrame), piece.Size
    local x, y, z = turned.XVector * size.X, turned.YVector * size.Y, turned.ZVector * size.Z
    return Vector3.new(
        math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
        math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
        math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
    )
end

-- Grip-to-tip length of a sword template (AuraTip marker, else the blade's middle x2).
function SwordMesh.lengthOf(art: Art): number?
    local blade = findPart(art, "Blade")
    if blade == nil then
        return nil
    end
    local grip = blade:GetPivot().Position
    local tip = findPart(art, "AuraTip")
    if tip ~= nil then
        return (tip.Position - grip).Magnitude
    end
    return (blade.Position - grip).Magnitude * 2
end

-- The awakened blade's extras: a glow shell just round the blade, a light, and embers drifting
-- off it that go from the first colour to the second (red to dark, on their own blade).
function SwordMesh.dressAwakened(blade: BasePart, hand: BasePart, model: Model, color: Color3, second: Color3)
    local edge = blade:Clone()
    for _, child in edge:GetChildren() do
        child:Destroy()
    end
    edge.Name = "AwakenedEdge"
    edge.Size = blade.Size * 1.05
    edge.CFrame = blade.CFrame
    edge.Material = Enum.Material.Neon
    edge.Color = color
    edge.Transparency = 0.8
    edge.CastShadow = false
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = hand
    weld.Part1 = edge
    weld.Parent = edge
    edge.Parent = model

    local light = Instance.new("PointLight")
    light.Name = "AwakenedGlow"
    light.Color = color
    light.Range = 9
    light.Brightness = 1.3
    light.Shadows = false
    light.Parent = blade

    local embers = Instance.new("ParticleEmitter")
    embers.Name = "AwakenedEmbers"
    embers.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, color),
        ColorSequenceKeypoint.new(1, second),
    })
    embers.LightEmission = 0.6
    embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
    embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
    embers.Lifetime = NumberRange.new(0.8, 1.4)
    embers.Rate = 7
    embers.Speed = NumberRange.new(0.5, 1.5)
    embers.SpreadAngle = Vector2.new(180, 180)
    embers.Acceleration = Vector3.new(0, 2.5, 0)
    embers.LockedToPart = false
    embers.Parent = edge
end

--[[
    The turn that makes art whose blade runs along `toward` (from the grip to the tip)
    point down -Z instead, keeping the art's up as up. Exports with the front on +Z
    otherwise come out pointing backwards.
]]
function SwordMesh.alignment(toward: Vector3): CFrame
    if toward.Magnitude < 1e-3 then
        return CFrame.identity
    end
    local direction = toward.Unit
    local up = if math.abs(direction.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
    return CFrame.lookAt(Vector3.zero, direction, up).Rotation
end

return SwordMesh
