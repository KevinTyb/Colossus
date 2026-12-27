--!strict

--[[
    A body on this screen made of stiff pieces, one or two for each joint of a rig: from its art
    in ReplicatedStorage.Art (<prefix><joint>, and <prefix><joint>_Glow for what is alight), or
    from plain blocks until that is in the place. Whoever draws it says where the joints are.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GLOW = "_Glow"

export type Joint = { name: string, parent: string?, at: { number } }
export type Block = {
    joint: string,
    size: Vector3,
    at: CFrame,
    color: Color3,
    material: Enum.Material,
    isWedge: boolean?,
}
export type Rig = {
    -- The name of the art and what its pieces' names begin with.
    art: string,
    prefix: string,
    -- What it is called itself, if that isn't the name of the art.
    name: string?,
    joints: { Joint },
    -- One joint on its right and its twin on its left: they say how big the art came in and which
    -- way it faces.
    right: string,
    left: string,
    blocks: { Block },
    -- What is alight on these is never brighter than this (1 as usual).
    faint: { [string]: number }?,
}
export type Piece = { part: BasePart, joint: string, rest: CFrame, color: Color3, glows: boolean }
export type Body = {
    model: Model,
    size: number,
    pieces: { Piece },
    parts: { BasePart },
    places: { CFrame },
    faint: { [string]: number },
}

local JointBody = {}

local function quiet(part: BasePart)
    part.Anchored = true
    part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
end

local function pivotOf(part: BasePart): Vector3
    -- The importer can bake a tilt into pivots: only where they are matters.
    return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
end

-- The pieces of its art. nil if it isn't there, or not all of it.
local function fromArt(rig: Rig, model: Model, size: number): { Piece }?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local source = if folder ~= nil then folder:FindFirstChild(rig.art) else nil
    if source == nil then
        return nil
    end
    local found: { [string]: BasePart? } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #rig.prefix) == rig.prefix then
            found[string.sub(descendant.Name, #rig.prefix + 1)] = descendant
        end
    end
    local at: { [string]: Vector3 } = {}
    for _, joint in rig.joints do
        at[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
        if found[joint.name] == nil then
            warn(`The art {rig.art} has no {rig.prefix}{joint.name}: import it again.`)
            return nil
        end
    end
    local right, left = found[rig.right], found[rig.left]
    if right == nil or left == nil then
        return nil
    end
    local wide = pivotOf(right) - pivotOf(left)
    local scale = (at[rig.right] - at[rig.left]).Magnitude / math.max(wide.Magnitude, 0.01) * size
    local facing = if wide.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
    local pieces: { Piece } = {}
    local function add(original: BasePart, joint: string, pivot: Vector3, glows: boolean)
        local rest = (CFrame.new(pivot) * facing):ToObjectSpace(original.CFrame)
        local part = original:Clone()
        part.Size *= scale
        quiet(part)
        part.Parent = model
        table.insert(pieces, {
            part = part,
            joint = joint,
            rest = CFrame.new(rest.Position * scale) * rest.Rotation,
            color = part.Color,
            glows = glows,
        })
    end
    for _, joint in rig.joints do
        local main = found[joint.name] :: BasePart
        add(main, joint.name, pivotOf(main), false)
        local glow = found[joint.name .. GLOW]
        if glow ~= nil then
            add(glow, joint.name, pivotOf(main), true)
        end
    end
    return pieces
end

local function fromBlocks(rig: Rig, model: Model, size: number): { Piece }
    local pieces: { Piece } = {}
    for _, block in rig.blocks do
        local part: BasePart
        if block.isWedge then
            part = Instance.new("WedgePart")
        else
            part = Instance.new("Part")
        end
        part.Name = `{rig.name or rig.art}_{block.joint}`
        quiet(part)
        part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
        part.Size = block.size * size
        part.Color = block.color
        part.Material = block.material
        part.Parent = model
        table.insert(pieces, {
            part = part,
            joint = block.joint,
            rest = CFrame.new(block.at.Position * size) * block.at.Rotation,
            color = block.color,
            glows = block.material == Enum.Material.Neon,
        })
    end
    return pieces
end

function JointBody.build(rig: Rig, parent: Instance, size: number): Body
    local model = Instance.new("Model")
    model.Name = rig.name or rig.art
    local pieces = fromArt(rig, model, size) or fromBlocks(rig, model, size)
    local parts: { BasePart } = {}
    for _, piece in pieces do
        table.insert(parts, piece.part)
    end
    model.Parent = parent
    return {
        model = model,
        size = size,
        pieces = pieces,
        parts = parts,
        places = table.create(#pieces, CFrame.identity),
        faint = rig.faint or {},
    }
end

-- Puts it at `ground`, its joints where `frames` has them (in studs of a body of the usual size).
function JointBody.pose(body: Body, ground: CFrame, frames: { [string]: CFrame })
    local size = body.size
    for i, piece in body.pieces do
        local frame = frames[piece.joint]
        body.places[i] = ground * (CFrame.new(frame.Position * size) * frame.Rotation) * piece.rest
    end
    workspace:BulkMoveTo(body.parts, body.places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- What is alight on it: `k` 0 out, 1 as usual, 2 as bright as it gets.
function JointBody.glow(body: Body, k: number)
    for _, piece in body.pieces do
        if piece.glows then
            local most: number? = body.faint[piece.joint]
            local bright = if most ~= nil then math.min(k, most) else k
            piece.part.Color = if bright <= 1
                then Color3.fromHex("#1B1613"):Lerp(piece.color, math.max(bright, 0))
                else piece.color:Lerp(Color3.fromHex("#FFF1D6"), math.min(bright - 1, 1))
        end
    end
end

-- Shows the pieces of one joint, or hides them.
function JointBody.show(body: Body, joint: string, isShown: boolean)
    for _, piece in body.pieces do
        if piece.joint == joint then
            piece.part.Transparency = if isShown then 0 else 1
        end
    end
end

-- Where a joint is now, in the world.
function JointBody.placeOf(body: Body, ground: CFrame, frames: { [string]: CFrame }, joint: string): Vector3
    return ground * (frames[joint].Position * body.size)
end

return JointBody
