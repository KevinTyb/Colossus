--!strict

--[[
    Kits of pieces that this screen moves by itself (the owl, the sanctuary's wall, crystal and
    stairs), imported from Blender into ReplicatedStorage.Art. Every piece is modelled unturned,
    with its pivot at its joint; whoever uses it says where its joint is.

    The importer can turn a whole kit half round, or scale it: a pair of pieces that belong on
    the right and on the left say whether it has.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Kit = {
    -- By name, without the prefix.
    pieces: { [string]: BasePart? },
    -- How much bigger it should be than it was imported, and which way it faces there.
    scale: number,
    facing: CFrame,
}

-- Two pieces, and how far apart their joints are.
export type Marks = { right: string, left: string, apart: number }

local ArtKit = {}

local function pivotOf(part: BasePart): Vector3
    -- The importer can bake a tilt into pivots: only where they are matters.
    return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
end

-- Reads a kit, or says no if it isn't in the place, or not all there.
function ArtKit.read(name: string, prefix: string, wanted: { string }, marks: Marks): Kit?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local art = if folder ~= nil then folder:FindFirstChild(name) else nil
    if art == nil then
        return nil
    end
    local pieces: { [string]: BasePart? } = {}
    for _, descendant in art:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #prefix) == prefix then
            pieces[string.sub(descendant.Name, #prefix + 1)] = descendant
        end
    end
    for _, piece in wanted do
        if pieces[piece] == nil then
            warn(`The {name} kit has no {prefix}{piece}: import it again. Blocks stand in for it until then.`)
            return nil
        end
    end
    local right, left = pieces[marks.right], pieces[marks.left]
    if right == nil or left == nil then
        return nil
    end
    local across = pivotOf(right) - pivotOf(left)
    local scale = marks.apart / math.max(across.Magnitude, 0.001)
    if math.abs(scale - 1) < 0.02 then
        scale = 1
    end
    return {
        pieces = pieces,
        scale = scale,
        facing = if across.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity,
    }
end

-- A copy of a piece that nothing bumps into, and where it sits from its joint.
function ArtKit.copy(kit: Kit, piece: string, parent: Instance): (BasePart, CFrame)
    local original = kit.pieces[piece] :: BasePart
    local rest = (CFrame.new(pivotOf(original)) * kit.facing):ToObjectSpace(original.CFrame)
    local part = original:Clone()
    part.Size *= kit.scale
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.Name = piece
    part.Parent = parent
    return part, CFrame.new(rest.Position * kit.scale) * rest.Rotation
end

return ArtKit
