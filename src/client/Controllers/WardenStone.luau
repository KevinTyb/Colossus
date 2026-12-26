--!strict

--[[
    The Warden in stone (M4, docs 17-Warden-Defeat.md), on this screen: a stone twin of every
    piece of him, for his end (WardenFall), and his head on its own, in its torn hood: falling,
    lying on the field until you take it, and small, in your hand (HeldHead).

    ReplicatedStorage.Art.WardenStone has the head as one piece and the stone to paint him
    with. Without it both are made of his own pieces, in plain slate. Only looked at: nothing
    here collides.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local WardenRig = require(Config:WaitForChild("WardenRig"))
local WardenScenes = require(Config:WaitForChild("WardenScenes"))
local WardenStormRig = require(Config:WaitForChild("WardenStormRig"))

local WardenBody = require(script.Parent.WardenBody)

local ART_NAME = "WardenStone"
local PREFIX = WardenRig.Prefix
local HEAD, FIRST_SKIN, SECOND_SKIN = "StoneHead", "StoneSkin1", "StoneSkin2"
-- How far apart the two skins stand in the art, the first on his right: that says how big it
-- was imported, and which way round.
local SKINS_APART = 8

local STONE = Color3.fromHex("#6F6B78")
local SHADOW = Color3.fromHex("#1B1920")
-- How much bigger each stone twin is than its piece, so that it covers it (studs).
local OVER = 0.07

-- How his head lies on flat ground: on its side, his face to you. Turned from upright, then
-- round, from the way he faced.
local LIES = CFrame.Angles(math.rad(9), 0, math.rad(-68))
local LIES_ROUND = -0.25
local LYING = "WardenHeadLies"

local WardenStone = {}

-- What comes away together when the chains pull. His fingers are the eight over his face.
export type Group = "ArmR" | "ArmL" | "Legs" | "Body" | "Head" | "Fingers"

export type Block = {
    part: BasePart,
    -- The piece of him it covers.
    source: BasePart,
    name: string,
    group: Group,
    -- How high the stone has to have come up him before this turns (studs; his hands turn
    -- after his arms, and his face last).
    at: number,
    shown: number,
}

-- His head: each part, and where it sits from the joint that carried it.
export type Head = { model: Model, parts: { BasePart }, rests: { CFrame } }

local function find(name: string): BasePart?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local art = if folder ~= nil then folder:FindFirstChild(ART_NAME) else nil
    local found = if art ~= nil then art:FindFirstChild(PREFIX .. name, true) else nil
    return if found ~= nil and found:IsA("BasePart") then found else nil
end

-- The painted stone for a piece, if the art is in the place.
local function skinFor(name: string): string?
    local storm = WardenStormRig.Pieces :: { [string]: string? }
    local skin = find(if storm[name] ~= nil then SECOND_SKIN else FIRST_SKIN)
    return if skin ~= nil and skin:IsA("MeshPart") and skin.TextureID ~= "" then skin.TextureID else nil
end

local function quiet(part: BasePart, parent: Instance)
    for _, child in part:GetChildren() do
        child:Destroy()
    end
    part.Name = "WardenStone"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.LocalTransparencyModifier = 0
    part.Parent = parent
end

-- A stone copy of one of his pieces, just where it is.
local function petrified(source: BasePart, name: string, parent: Instance): BasePart
    local part = source:Clone()
    quiet(part, parent)
    part.Transparency = 0
    part.Size = source.Size + Vector3.one * OVER
    local skin = if name == "Hollow" then nil else skinFor(name)
    if part:IsA("MeshPart") then
        part.TextureID = skin or ""
    end
    if skin == nil then
        part.Material = Enum.Material.Slate
        -- (There is nothing in his hood but the dark.)
        part.Color = if name == "Hollow" then SHADOW else STONE
    end
    return part
end

local function isHead(name: string): boolean
    return name == "Cowl"
        or name == "CowlBase"
        or name == "Face"
        or name == "Hollow"
        or string.sub(name, 1, 4) == "Hood"
end

local function groupOf(name: string): Group
    local start = string.sub(name, 1, 4)
    if start == "Fold" then
        return "Fingers"
    elseif isHead(name) then
        return "Head"
    elseif string.match(name, "^Arm%d?R") ~= nil or name == "Chain_WristR" then
        return "ArmR"
    elseif string.match(name, "^Arm%d?L") ~= nil or name == "Chain_WristL" then
        return "ArmL"
    elseif name == "Hips" or start == "LegR" or start == "LegL" or start == "Robe" or start == "Chai" then
        return "Legs"
    end
    return "Body"
end

-- (The front of the stone goes from -2 to 26: see WardenFall.)
local function turnsAt(name: string, group: Group, height: number): number
    if group == "ArmR" or group == "ArmL" then
        local along = if string.find(name, "Hand") ~= nil
            then 2.8
            elseif string.find(name, "Upper") ~= nil then 0
            else 1.5
        return (if string.sub(name, 1, 4) == group then 16.8 else 15.6) + along
    elseif group == "Fingers" then
        return 20.6 + 0.9 * (tonumber(string.sub(name, -1)) or 1)
    elseif name == "Face" then
        return 24.2
    elseif group == "Head" then
        return if string.sub(name, 1, 4) == "Hood" then 22.2 else 21
    end
    return math.clamp(height, 0, 20)
end

--[[
    A stone twin of every piece of him that shows and doesn't glow, not to be seen yet; and of
    the face he had, which comes out of the dark in his hood as the storm there dies. None
    without his art.
]]
function WardenStone.statue(body: WardenBody.Body, parent: Instance): { Block }
    local blocks: { Block } = {}
    local rig = body.rig
    if rig == nil then
        return blocks
    end
    for _, piece in rig.pieces do
        local name: string = piece.name
        if string.sub(name, -5) == "_Glow" or (piece.part.Transparency >= 1 and name ~= "Face") then
            continue
        end
        local group: Group = groupOf(name)
        local part = petrified(piece.part, name, parent)
        part.Transparency = 1
        local block: Block = {
            part = part,
            source = piece.part,
            name = name,
            group = group,
            at = turnsAt(name, group, body.ground:PointToObjectSpace(piece.part.Position).Y),
            shown = 0,
        }
        table.insert(blocks, block)
    end
    return blocks
end

-- Shows this much of a twin (0 to 1). What it covers goes once nothing of it can be seen.
function WardenStone.show(block: Block, k: number)
    if math.abs(k - block.shown) < 0.004 and (k < 1 or block.shown >= 1) then
        return
    end
    block.shown = k
    block.part.Transparency = 1 - k
    block.source.LocalTransparencyModifier = if k >= 1 then 1 else 0
end

type Template = { parts: { BasePart }, rests: { CFrame } }
local template: Template? = nil

local function pivotOf(part: BasePart): Vector3
    return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
end

-- The head from its own art.
local function artHead(): Template?
    local head, right, left = find(HEAD), find(FIRST_SKIN), find(SECOND_SKIN)
    if head == nil or right == nil or left == nil then
        return nil
    end
    local across = pivotOf(right) - pivotOf(left)
    local scale = SKINS_APART / math.max(across.Magnitude, 0.01)
    local facing = if across.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.new()
    local rest = (CFrame.new(pivotOf(head)) * facing):ToObjectSpace(head.CFrame)
    local part = head:Clone()
    part.Size *= scale
    return { parts = { part }, rests = { CFrame.new(rest.Position * scale) * rest.Rotation } }
end

-- The head from his own pieces: his torn hood, and the face he had in it.
local function builtHead(): Template
    local folder = Instance.new("Folder")
    local body = WardenBody.build(folder)
    local made: Template = { parts = {}, rests = {} }
    local rig = body.rig
    if rig ~= nil then
        for _, piece in rig.pieces do
            -- (His cowl is whole only while he has no other.)
            if isHead(piece.name) and (piece.name ~= "Cowl" or not rig.storm) then
                table.insert(made.parts, petrified(piece.part, piece.name, folder))
                table.insert(made.rests, WardenBody.onHead(piece))
            end
        end
    else
        local block = Instance.new("Part")
        block.Size = Vector3.new(3.4, 5, 3.4)
        block.Material = Enum.Material.Slate
        block.Color = STONE
        table.insert(made.parts, block)
        table.insert(made.rests, CFrame.new(0, 1.4, 0))
    end
    for _, part in made.parts do
        part.Parent = nil
    end
    folder:Destroy()
    return made
end

-- His head, `scale` times its size. Put it somewhere with WardenStone.place.
function WardenStone.head(parent: Instance, scale: number?): Head
    local source = template
    if source == nil then
        source = artHead() or builtHead()
        template = source
    end
    local size = scale or 1
    local model = Instance.new("Model")
    model.Name = "WardenStoneHead"
    local head: Head = { model = model, parts = {}, rests = {} }
    for i, original in (source :: Template).parts do
        local part = original:Clone()
        quiet(part, model)
        part.Transparency = 0
        part.Size = original.Size * size
        local rest = (source :: Template).rests[i]
        table.insert(head.parts, part)
        table.insert(head.rests, CFrame.new(rest.Position * size) * rest.Rotation)
    end
    model.Parent = parent
    return head
end

-- Puts the joint his head hung from at `at`.
function WardenStone.place(head: Head, at: CFrame)
    for i, part in head.parts do
        part.CFrame = at * head.rests[i]
    end
end

-- How far down his head reaches from that joint when it is turned like `turn`: how high to
-- hold it over the ground (as if each part were an egg that just fills its box).
function WardenStone.height(head: Head, turn: CFrame): number
    local lowest = 0
    for i, part in head.parts do
        local at = turn.Rotation * head.rests[i]
        local half = part.Size / 2
        local down = Vector3.new(at.XVector.Y * half.X, at.YVector.Y * half.Y, at.ZVector.Y * half.Z).Magnitude
        lowest = math.min(lowest, at.Position.Y - down)
    end
    return -lowest
end

-- Where that joint is as his head lies on the field, the middle of it in its place there.
-- (`spot` is where he stood.)
function WardenStone.lies(head: Head, spot: CFrame): CFrame
    local turn = CFrame.Angles(0, LIES_ROUND, 0) * LIES
    local middle = Vector3.zero
    for _, rest in head.rests do
        middle += (turn * rest).Position / #head.rests
    end
    local at = WardenScenes.places.head
    return spot * CFrame.new(at.x - middle.X, WardenStone.height(head, turn), at.z - middle.Z) * turn
end

-- Lays it there, once, for as long as it hasn't been taken.
function WardenStone.lay(parent: Instance, spot: CFrame)
    if parent:FindFirstChild(LYING) ~= nil then
        return
    end
    local head = WardenStone.head(parent)
    head.model.Name = LYING
    WardenStone.place(head, WardenStone.lies(head, spot))
end

function WardenStone.clear(parent: Instance)
    local lying = parent:FindFirstChild(LYING)
    if lying ~= nil then
        lying:Destroy()
    end
end

return WardenStone
