--!strict

--[[
    The swordswoman's body on this screen: one part for each joint of Config/DuelRig from her art
    (ReplicatedStorage.Art.Swordswoman, pieces VV_SW_<joint>), or DuelistBlocks until it is
    in the place. DuelistActor says where the joints are.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local DuelRig = require(Config:WaitForChild("DuelRig"))

local DuelistBlocks = require(script.Parent.DuelistBlocks)

local ART_NAME, PREFIX = "Swordswoman", "VV_SW_"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local EDGE_LIGHT, EDGE_GOLD = Color3.fromHex("#FFF6DC"), Color3.fromHex("#D9B056")
-- The light on the edge of the blade while she strikes: how thick it is and how deep, and where it
-- lies under the middle of the blade. And how far and how brightly it lights her.
local EDGE_THICK, EDGE_DEEP, EDGE_UNDER = 0.13, 0.16, 0.18
local LAMP_RANGE, LAMP_BRIGHT = 15, 2.4
-- What is left of her when it is over.
local STONE = Color3.fromHex("#8B8475")

type Piece = { part: BasePart, joint: string, rest: CFrame, color: Color3, stone: boolean }
export type Body = {
    model: Model,
    size: number,
    parts: { BasePart },
    pieces: { Piece },
    places: { CFrame },
    -- The light a cut leaves: a sheet behind the whole blade, and a thin line behind its point that
    -- stays longer.
    trails: { Trail },
    glint: ParticleEmitter,
    edge: Part,
    lamp: PointLight,
    sword: Piece,
}

local DuelistBody = {}

local AT: { [string]: Vector3 } = {}
for _, joint in DuelRig.Joints do
    AT[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
end

local function quiet(part: BasePart)
    part.Anchored = true
    part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
end

local function pivotOf(part: BasePart): Vector3
    -- The importer can bake a tilt into pivots: only where they are matters.
    return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
end

-- The pieces of her art. nil if it isn't there, or not all of it.
local function fromArt(model: Model, size: number): { Piece }?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local source = if folder ~= nil then folder:FindFirstChild(ART_NAME) else nil
    if source == nil then
        return nil
    end
    local found: { [string]: BasePart? } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #PREFIX) == PREFIX then
            found[string.sub(descendant.Name, #PREFIX + 1)] = descendant
        end
    end
    for _, joint in DuelRig.Joints do
        if found[joint.name] == nil then
            warn(`The swordswoman's art has no {PREFIX}{joint.name}: import it again.`)
            return nil
        end
    end
    -- Her shoulders say how big it came in and which way it faces.
    local right, left = found.ArmR_Upper, found.ArmL_Upper
    if right == nil or left == nil then
        return nil
    end
    local wide = pivotOf(right) - pivotOf(left)
    local scale = (AT.ArmR_Upper.X - AT.ArmL_Upper.X) / math.max(wide.Magnitude, 0.01) * size
    local facing = if wide.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
    local pieces: { Piece } = {}
    for _, joint in DuelRig.Joints do
        local original = found[joint.name] :: BasePart
        local rest = (CFrame.new(pivotOf(original)) * facing):ToObjectSpace(original.CFrame)
        local part = original:Clone()
        part.Size *= scale
        quiet(part)
        part.Parent = model
        table.insert(pieces, {
            part = part,
            joint = joint.name,
            rest = CFrame.new(rest.Position * scale) * rest.Rotation,
            color = part.Color,
            stone = joint.name ~= "Sword",
        })
    end
    return pieces
end

local function fromBlocks(model: Model, size: number): { Piece }
    local pieces: { Piece } = {}
    for _, block in DuelistBlocks.Blocks do
        local part = Instance.new("Part")
        part.Name = `Duelist_{block.joint}`
        quiet(part)
        part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
        part.Size = block.size * size
        part.Color = block.color
        part.Material = block.material
        part.Parent = model
        table.insert(pieces, {
            part = part :: BasePart,
            joint = block.joint,
            rest = CFrame.new(block.at.Position * size) * block.at.Rotation,
            color = block.color,
            stone = block.joint ~= "Sword",
        })
    end
    return pieces
end

local function onBlade(sword: Piece, along: number, size: number): Attachment
    local made = Instance.new("Attachment")
    made.Position = sword.rest:PointToObjectSpace(Vector3.new(0, 0, -along * size))
    made.Parent = sword.part
    return made
end

-- The light the blade leaves in the air, from so far along it to its point.
local function trailOf(sword: Piece, size: number, along: number, clear: number, seconds: number, thins: number): Trail
    local trail = Instance.new("Trail")
    trail.Attachment0, trail.Attachment1 = onBlade(sword, along, size), onBlade(sword, DuelRig.BladeTo, size)
    trail.Color = ColorSequence.new(EDGE_LIGHT, EDGE_GOLD)
    trail.Transparency = NumberSequence.new(clear, 1)
    trail.WidthScale = NumberSequence.new(1, thins)
    trail.LightEmission = 0.8
    trail.LightInfluence = 0
    trail.Lifetime = seconds
    trail.MinLength = 0.2
    trail.FaceCamera = false
    trail.Enabled = false
    trail.Parent = sword.part
    return trail
end

-- The edge itself, alight.
local function edgeOf(model: Model, size: number): (Piece, PointLight)
    local long = DuelRig.BladeTo - DuelRig.BladeFrom - 0.5
    local part = Instance.new("Part")
    part.Name = "Edge"
    quiet(part)
    part.CastShadow = false
    part.Size = Vector3.new(EDGE_THICK, EDGE_DEEP, long) * size
    part.Color = EDGE_LIGHT
    part.Material = Enum.Material.Neon
    part.Transparency = 1
    part.Parent = model
    local lamp = Instance.new("PointLight")
    lamp.Color = EDGE_GOLD:Lerp(EDGE_LIGHT, 0.4)
    lamp.Range = LAMP_RANGE * size
    lamp.Brightness = 0
    lamp.Shadows = false
    lamp.Parent = part
    local rest = CFrame.new(Vector3.new(0, -EDGE_UNDER, -DuelRig.BladeFrom - 0.25 - long / 2) * size)
    return { part = part, joint = "Sword", rest = rest, color = EDGE_LIGHT, stone = false }, lamp
end

-- A glint at the point of the sword: the cut is about to come.
local function glintAt(point: Attachment, size: number): ParticleEmitter
    local glint = Instance.new("ParticleEmitter")
    glint.Texture = SPARK
    glint.Color = ColorSequence.new(EDGE_LIGHT)
    glint.LightEmission = 1
    glint.LightInfluence = 0
    glint.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.35, 4.5 * size),
        NumberSequenceKeypoint.new(1, 0),
    })
    glint.Lifetime = NumberRange.new(0.24)
    glint.Speed = NumberRange.new(0)
    glint.LockedToPart = true
    glint.ZOffset = 1
    glint.Rate = 0
    glint.Parent = point
    return glint
end

function DuelistBody.build(parent: Instance, size: number): Body
    local model = Instance.new("Model")
    model.Name = "Swordswoman"
    local pieces = fromArt(model, size) or fromBlocks(model, size)
    local parts: { BasePart } = {}
    local sword = pieces[1]
    for _, piece in pieces do
        table.insert(parts, piece.part)
        if piece.joint == "Sword" then
            sword = piece
        end
    end
    local edge, lamp = edgeOf(model, size)
    table.insert(pieces, edge)
    table.insert(parts, edge.part)
    local sheet = trailOf(sword, size, DuelRig.BladeFrom + 1.6, 0.5, 0.18, 0.7)
    local line = trailOf(sword, size, DuelRig.BladeTo - 0.8, 0.15, 0.26, 0.1)
    local glint = glintAt(onBlade(sword, DuelRig.BladeTo, size), size)
    model.Parent = parent
    return {
        model = model,
        size = size,
        parts = parts,
        pieces = pieces,
        places = table.create(#pieces, CFrame.identity),
        trails = { sheet, line },
        glint = glint,
        edge = edge.part :: Part,
        lamp = lamp,
        sword = sword,
    }
end

-- Puts her at `ground`, her joints where `frames` has them (in studs of a body nine tall).
function DuelistBody.pose(body: Body, ground: CFrame, frames: { [string]: CFrame })
    local size = body.size
    for i, piece in body.pieces do
        local frame = frames[piece.joint]
        body.places[i] = ground * (CFrame.new(frame.Position * size) * frame.Rotation) * piece.rest
    end
    workspace:BulkMoveTo(body.parts, body.places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Where the point of her sword is, and the middle of its blade.
function DuelistBody.blade(body: Body): (Vector3, Vector3)
    local sword = body.sword
    local grip = sword.part.CFrame * sword.rest:Inverse()
    local function along(studs: number): Vector3
        return grip * Vector3.new(0, 0, -studs * body.size)
    end
    return along(DuelRig.BladeTo), along((DuelRig.BladeFrom + DuelRig.BladeTo) / 2)
end

-- How brightly her blade burns, 0 to 1.
function DuelistBody.glow(body: Body, k: number)
    body.edge.Transparency = 1 - 0.95 * k
    body.lamp.Brightness = LAMP_BRIGHT * k
end

-- Whether her sword leaves light behind it.
function DuelistBody.leavesLight(body: Body, does: boolean)
    for _, trail in body.trails do
        trail.Enabled = does
    end
end

-- How far she has turned back to stone, 0 to 1.
function DuelistBody.stone(body: Body, k: number)
    for _, piece in body.pieces do
        if piece.stone then
            piece.part.Color = piece.color:Lerp(STONE, k)
            if k >= 0.5 and piece.part.Material ~= Enum.Material.Slate then
                piece.part.Material = Enum.Material.Slate
                for _, child in piece.part:GetChildren() do
                    if child:IsA("SurfaceAppearance") then
                        child:Destroy()
                    end
                end
            end
        end
    end
end

return DuelistBody
