--!strict

--[[
    Builds the dungeon's armour: on a figure, stretched to the size of its limbs, or a piece by
    itself to look at. The server dresses the players with it, and the client the copy of you on
    a page of the Journal.

    The finished pieces are in ReplicatedStorage.Art (KITS), one mesh for every limb of a set
    ("VV_AR_ScrapKing_LeftHand", and "..._Glow" for what shines on it). A set without any is built
    of the blocks in Config/ArmourLooks.

    A helmet hides the hats and mostly the hair under it, and the other pieces hide the clothes
    that would show through, and the limb itself: its square corners would stick out where the
    figure bends. They come back when the piece is taken off.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Armour = require(script.Parent.Armour)
local ArmourLooks = require(script.Parent.Parent.Config.ArmourLooks)

export type Worn = { [Armour.SlotId]: string }

local MODEL = "Armour"
-- On an accessory's handle or a limb while it is hidden: how see-through it was before.
local HID = "HiddenByArmour"

-- What a piece in this place hides.
local HIDES: { [Armour.SlotId]: { Enum.AccessoryType } } = {
    Helmet = { Enum.AccessoryType.Hat, Enum.AccessoryType.Hair },
    Chest = {
        Enum.AccessoryType.Front,
        Enum.AccessoryType.Jacket,
        Enum.AccessoryType.Sweater,
        Enum.AccessoryType.Shirt,
        Enum.AccessoryType.TShirt,
    },
    Arms = { Enum.AccessoryType.Shoulder },
    Legs = {
        Enum.AccessoryType.Pants,
        Enum.AccessoryType.Shorts,
        Enum.AccessoryType.DressSkirt,
        Enum.AccessoryType.LeftShoe,
        Enum.AccessoryType.RightShoe,
    },
}

-- The kits with the pieces: what the bosses and the Restorers wear, the other sets of the first
-- day, and those that come on Mondays.
local KITS = { "Armour", "ArmourFirstDay", "ArmourMondays" }
local PREFIX = "VV_AR_"
-- What still shows of you in a finished piece: your hands, and your face in an open helmet.
local SHOWS: { [ArmourLooks.LimbId]: boolean? } = { Head = true, Hand = true }
-- What the sets are called in the art, where that isn't their id.
local ART_NAMES: { [string]: string } = { Swordswoman = "UnfinishedDaughter" }

local ArmourBody = {}

local function vector(numbers: ArmourLooks.Numbers): Vector3
    return Vector3.new(numbers[1], numbers[2], numbers[3])
end

local function paint(part: Part, piece: Armour.Piece, block: ArmourLooks.Block)
    local look = ArmourLooks.looks[piece.set]
    if block.paint == "Light" then
        part.Material = Enum.Material.Neon
        part.Color = Color3.fromHex(look.light)
    elseif block.paint == "Trim" then
        part.Material = Enum.Material.Metal
        part.Color = Color3.fromHex(ArmourLooks.Trims[piece.rarity])
    else
        local coat = if block.paint == "Dark" then look.dark else look.metal
        part.Material = (Enum.Material :: any)[coat.material]
        part.Color = Color3.fromHex(coat.color)
    end
end

-- One block, on a limb of this size. `side` is -1 where it is mirrored.
local function build(
    piece: Armour.Piece,
    block: ArmourLooks.Block,
    limb: CFrame,
    stretch: Vector3,
    side: number,
    parent: Instance
): Part
    local at, size, turn = vector(block.at), vector(block.size), vector(block.turn or { 0, 0, 0 })
    local turned = CFrame.fromEulerAnglesXYZ(math.rad(turn.X), math.rad(turn.Y * side), math.rad(turn.Z * side))
    -- How much longer the limb makes each of its own three sides.
    local function along(axis: Vector3): number
        return (axis * stretch).Magnitude
    end
    local part = Instance.new("Part")
    part.Name = block.paint
    part.Size =
        Vector3.new(size.X * along(turned.XVector), size.Y * along(turned.YVector), size.Z * along(turned.ZVector))
    part.CFrame = limb * CFrame.new(Vector3.new(at.X * side, at.Y, at.Z) * stretch) * turned
    part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
    part.Massless = true
    paint(part, piece, block)
    part.Parent = parent
    return part
end

local function artOf(name: string): MeshPart?
    local art = ReplicatedStorage:FindFirstChild("Art")
    for _, kitName in KITS do
        local kit = if art ~= nil then art:FindFirstChild(kitName) else nil
        local mesh = if kit ~= nil then kit:FindFirstChild(PREFIX .. name, true) else nil
        if mesh ~= nil and mesh:IsA("MeshPart") then
            return mesh
        end
    end
    return nil
end

-- Whether the importer has turned this set's kit half round: the right arm belongs at +X.
local function isTurned(set: string): boolean
    local right, left = artOf(`{set}_RightUpperArm`), artOf(`{set}_LeftUpperArm`)
    return right ~= nil and left ~= nil and right.Position.X < left.Position.X
end

-- Whether this set has its finished pieces, and isn't built of blocks.
local function isFinished(set: Armour.SetId): boolean
    return artOf(`{ART_NAMES[set] or set}_Head`) ~= nil
end

-- The meshes of a piece on one limb. Nil if the set has none.
local function meshes(
    piece: Armour.Piece,
    limbName: string,
    limb: CFrame,
    stretch: Vector3,
    parent: Instance
): { BasePart }?
    local set = ART_NAMES[piece.set] or piece.set
    if not isFinished(piece.set) then
        return nil
    end
    local at = if isTurned(set) then limb * CFrame.Angles(0, math.pi, 0) else limb
    local parts: { BasePart } = {}
    for _, shines in { false, true } do
        local art = artOf(`{set}_{limbName}{if shines then "_Glow" else ""}`)
        if art == nil then
            continue
        end
        local part = art:Clone()
        local pivot = part.PivotOffset.Position * stretch
        part.Size *= stretch
        part.PivotOffset = CFrame.new(pivot)
        part.CFrame = at * CFrame.new(-pivot)
        part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
        part.Anchored, part.Massless = false, true
        if shines then
            part.Material = Enum.Material.Neon
            part.Color = Color3.fromHex(ArmourLooks.looks[piece.set].light)
            part.CastShadow = false
        end
        part.Parent = parent
        table.insert(parts, part)
    end
    return parts
end

-- Everything of a piece on one limb, on the side it is on (1 right, -1 left).
local function onLimb(
    piece: Armour.Piece,
    id: ArmourLooks.LimbId,
    limb: CFrame,
    stretch: Vector3,
    side: number,
    parent: Instance
): { BasePart }
    local limbName = if ArmourLooks.Limbs[id].isPair then (if side == 1 then "Right" else "Left") .. id else id
    local made = meshes(piece, limbName, limb, stretch, parent)
    if made ~= nil then
        return made
    end
    local parts: { BasePart } = {}
    for _, block in ArmourLooks.blocks(piece.set, id) do
        table.insert(parts, build(piece, block, limb, stretch, side, parent))
        if block.pair then
            table.insert(parts, build(piece, block, limb, stretch, -side, parent))
        end
    end
    return parts
end

-- The limbs of a figure that go by this name, with their sides.
local function limbsOf(figure: Model, id: ArmourLooks.LimbId): { [BasePart]: number }
    local found: { [BasePart]: number } = {}
    local names: { [string]: number } = if ArmourLooks.Limbs[id].isPair
        then { [`Right{id}`] = 1, [`Left{id}`] = -1 }
        else { [id] = 1 }
    for name, side in names do
        local limb = figure:FindFirstChild(name)
        if limb ~= nil and limb:IsA("BasePart") then
            found[limb] = side
        end
    end
    return found
end

-- Which kind of accessory this is, also for the old ones that don't say it themselves.
local function kindOf(accessory: Accessory): Enum.AccessoryType
    if accessory.AccessoryType ~= Enum.AccessoryType.Unknown then
        return accessory.AccessoryType
    elseif accessory:FindFirstChild("HairAttachment", true) ~= nil then
        return Enum.AccessoryType.Hair
    elseif accessory:FindFirstChild("HatAttachment", true) ~= nil then
        return Enum.AccessoryType.Hat
    end
    return Enum.AccessoryType.Unknown
end

local function hide(part: BasePart, isHidden: boolean)
    local before = part:GetAttribute(HID)
    if isHidden and before == nil then
        part:SetAttribute(HID, part.Transparency)
        part.Transparency = 1
    elseif not isHidden and type(before) == "number" then
        part.Transparency = before
        part:SetAttribute(HID, nil)
    end
end

-- Hides what would show through what they wear, and shows the rest again.
function ArmourBody.cover(figure: Model, worn: Worn)
    local hidden: { [Enum.AccessoryType]: boolean } = {}
    for _, slot: Armour.SlotId in Armour.slots do
        local piece = Armour.piece(worn[slot])
        if piece ~= nil then
            for _, kind in HIDES[slot] do
                if kind ~= Enum.AccessoryType.Hair or not ArmourLooks.looks[piece.set].keepsHair then
                    hidden[kind] = true
                end
            end
        end
    end
    for _, accessory in figure:GetChildren() do
        local handle = if accessory:IsA("Accessory") then accessory:FindFirstChild("Handle") else nil
        if handle == nil or not handle:IsA("BasePart") then
            continue
        end
        hide(handle, hidden[kindOf(accessory :: Accessory)] == true)
    end
    for _, slot: Armour.SlotId in Armour.slots do
        local piece = Armour.piece(worn[slot])
        for _, id: ArmourLooks.LimbId in ArmourLooks.Covers[slot] do
            if not SHOWS[id] then
                for limb in limbsOf(figure, id) do
                    hide(limb, piece ~= nil and isFinished(piece.set))
                end
            end
        end
    end
end

-- Puts these pieces on a figure, in place of what it wore of the dungeon's armour.
function ArmourBody.dress(figure: Model, worn: Worn)
    local before = figure:FindFirstChild(MODEL)
    if before ~= nil then
        before:Destroy()
    end
    ArmourBody.cover(figure, worn)
    if next(worn) == nil then
        return
    end
    local model = Instance.new("Model")
    model.Name = MODEL
    for _, slot: Armour.SlotId in Armour.slots do
        local piece = Armour.piece(worn[slot])
        if piece == nil then
            continue
        end
        for _, id: ArmourLooks.LimbId in ArmourLooks.Covers[slot] do
            local plain = vector(ArmourLooks.Limbs[id].size)
            for limb, side in limbsOf(figure, id) do
                for _, part in onLimb(piece, id, limb.CFrame, limb.Size / plain, side, model) do
                    local weld = Instance.new("WeldConstraint")
                    weld.Part0, weld.Part1 = limb, part
                    weld.Parent = part
                end
            end
        end
    end
    model.Parent = figure
end

-- A piece by itself, as it sits on a plain figure. It turns round its middle, and stands still.
function ArmourBody.piece(piece: Armour.Piece): Model
    local model = Instance.new("Model")
    model.Name = "ArmourPiece"
    for _, id: ArmourLooks.LimbId in ArmourLooks.Covers[piece.slot] do
        local limb = ArmourLooks.Limbs[id]
        local rest = vector(limb.rest)
        local sides: { number } = if limb.isPair then { 1, -1 } else { 1 }
        for _, side in sides do
            onLimb(piece, id, CFrame.new(rest.X * side, rest.Y, rest.Z), Vector3.one, side, model)
        end
    end
    for _, part in model:GetChildren() do
        if part:IsA("BasePart") then
            part.Anchored = true
        end
    end
    model.WorldPivot = CFrame.new(model:GetBoundingBox().Position)
    return model
end

return ArmourBody
