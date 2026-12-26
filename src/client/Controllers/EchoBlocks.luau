--!strict

--[[
    Echo as plain blocks, for as long as its art isn't in the place (EchoBody). Its left side is
    the mended one, as in the art: a cracked eye, and feathers of whatever metal somebody had.
    The iron leg and the snapped tuft are on its right.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoMoves = require(Shared:WaitForChild("World"):WaitForChild("EchoMoves"))
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))

local EchoParts = require(script.Parent.EchoParts)

local hex = Color3.fromHex
local BRASS, BRASS_DARK, BRASS_PALE = hex("#C08A3E"), hex("#7D5A2A"), hex("#E0B469")
local TEAL, TEAL_PALE = hex("#1F6F6B"), hex("#9ED6CC")
local IRON, COPPER, LEAD = hex("#5A5C66"), hex("#9C5B3C"), hex("#8A8F9C")
local STONE, DARK = hex("#CFC4B8"), hex("#1B1A20")

-- Studs from between its feet.
local MIDDLE = 0.52
local NECK = CFrame.new(0, 0.97, -0.03)
local SHOULDER_X, SHOULDER_Y, SHOULDER_Z = 0.4, 0.88, 0.06
local EYE_X, EYE_Y, EYE_Z = 0.21, 0.27, -0.33
-- The hole in its back that the key fits.
local KEYHOLE = CFrame.new(0, 0.62, 0.35)
-- Degrees: how far it leans forward to fly, and how far its head sinks when it sleeps.
local LEANS, SINKS = 44, 24
-- Its feathers, from the one next to its body to the outermost: how long each is, and what
-- the mended side has in its place.
local FEATHERS = {
    { long = 0.62, color = TEAL, mended = TEAL },
    { long = 0.7, color = TEAL_PALE, mended = COPPER },
    { long = 0.78, color = TEAL, mended = IRON },
    { long = 0.84, color = TEAL, mended = TEAL },
    { long = 0.86, color = TEAL_PALE, mended = LEAD },
    { long = 0.84, color = BRASS_PALE, mended = COPPER },
}

type Piece = { part: BasePart, at: CFrame }
type Feather = { part: BasePart, side: number, index: number, long: number }
type Lid = { part: BasePart, side: number }

local EchoBlocks = {}

local function block(name: string, size: Vector3, color: Color3, parent: Instance): Part
    local made = Instance.new("Part")
    made.Name = name
    EchoParts.quiet(made)
    made.Size = size
    made.Color = color
    made.Material = Enum.Material.SmoothPlastic
    made.Parent = parent
    return made
end

-- The perch it sleeps on, `floor` being the floor under it.
function EchoBlocks.perch(floor: CFrame, parent: Instance)
    local high = EchoScenes.PerchHigh
    for _, piece in
        {
            { Vector3.new(1.8, 0.4, 1.8), 0.2, STONE },
            { Vector3.new(0.5, high - 0.4, 0.5), high / 2, STONE },
            { Vector3.new(2.2, 0.3, 0.45), high - 0.15, BRASS_DARK },
        } :: { { any } }
    do
        local size: Vector3, y: number, color: Color3 = piece[1], piece[2], piece[3]
        local part = block("Perch", size, color, parent)
        part.CFrame = floor * CFrame.new(0, y, 0)
        if color == STONE then
            part.Material = Enum.Material.Marble
            part.CanCollide = true
        end
    end
end

function EchoBlocks.build(folder: Folder): EchoParts.Body
    local parts: { BasePart } = {}
    local function part(name: string, size: Vector3, color: Color3): Part
        local made = block(name, size, color, folder)
        table.insert(parts, made)
        return made
    end
    local function neon(name: string, size: Vector3): Part
        local made = part(name, size, EchoParts.Unlit)
        EchoParts.glowing(made)
        return made
    end
    local bodyPieces: { Piece }, headPieces: { Piece } = {}, {}
    local feetPieces: { Piece }, tailPieces: { Piece } = {}, {}
    local function add(list: { Piece }, made: BasePart, at: CFrame)
        local piece: Piece = { part = made, at = at }
        table.insert(list, piece)
    end

    -- Its body, its feet at 0.
    add(bodyPieces, part("Body", Vector3.new(0.74, 0.8, 0.64), BRASS), CFrame.new(0, 0.56, 0))
    add(bodyPieces, part("Collar", Vector3.new(0.62, 0.14, 0.56), BRASS_DARK), CFrame.new(0, 0.94, 0))
    add(bodyPieces, part("Breast", Vector3.new(0.54, 0.44, 0.06), TEAL), CFrame.new(0, 0.42, -0.33))
    add(bodyPieces, part("Rim", Vector3.new(0.3, 0.3, 0.06), BRASS_PALE), CFrame.new(0, 0.62, -0.34))
    local core = neon("Core_Glow", Vector3.new(0.2, 0.2, 0.08))
    add(bodyPieces, core, CFrame.new(0, 0.62, -0.36))
    -- The keyhole, in its plate, between its wings.
    add(bodyPieces, part("Plate", Vector3.new(0.24, 0.3, 0.04), BRASS_PALE), KEYHOLE * CFrame.new(0, 0, -0.02))
    add(bodyPieces, part("Keyhole", Vector3.new(0.05, 0.13, 0.05), DARK), KEYHOLE)
    -- A patch, with its stitches.
    add(bodyPieces, part("Patch", Vector3.new(0.05, 0.3, 0.26), COPPER), CFrame.new(0.37, 0.34, 0.1))
    for _, side in { -1, 1 } do
        add(
            feetPieces,
            part("Foot", Vector3.new(0.14, 0.12, 0.3), if side > 0 then IRON else BRASS_DARK),
            CFrame.new(side * 0.18, 0.06, -0.08)
        )
        add(
            feetPieces,
            part("Leg", Vector3.new(0.1, 0.16, 0.1), if side > 0 then IRON else BRASS_DARK),
            CFrame.new(side * 0.18, 0.16, 0)
        )
    end
    for i = -1, 1 do
        add(
            tailPieces,
            part("Tail", Vector3.new(0.2, 0.5, 0.05), if i == -1 then IRON else TEAL),
            CFrame.Angles(0, 0, math.rad(12 * i)) * CFrame.new(0, -0.2, 0.01 * i)
        )
    end

    -- Its head, from its neck.
    add(headPieces, part("Head", Vector3.new(0.84, 0.54, 0.62), BRASS), CFrame.new(0, 0.26, 0))
    add(headPieces, part("Brow", Vector3.new(0.88, 0.1, 0.2), BRASS_DARK), CFrame.new(0, 0.48, -0.26))
    add(headPieces, part("Beak", Vector3.new(0.12, 0.2, 0.14), BRASS_DARK), CFrame.new(0, 0.12, -0.38))
    local eyes: { { part: BasePart, share: number, isLeft: boolean } } = {}
    local lids: { Lid } = {}
    for _, side in { -1, 1 } do
        local cracked = side < 0
        add(
            headPieces,
            part("Socket", Vector3.new(0.34, 0.34, 0.06), DARK),
            CFrame.new(side * EYE_X, EYE_Y, EYE_Z + 0.02)
        )
        local eye = neon(
            if side > 0 then "EyeR_Glow" else "EyeL_Glow",
            if cracked then Vector3.new(0.12, 0.24, 0.06) else Vector3.new(0.25, 0.25, 0.06)
        )
        add(
            headPieces,
            eye,
            CFrame.new(side * EYE_X, EYE_Y, EYE_Z) * CFrame.Angles(0, 0, if cracked then math.rad(28) else 0)
        )
        table.insert(eyes, { part = eye :: BasePart, share = if cracked then 0.75 else 1, isLeft = side < 0 })
        table.insert(lids, { part = part("Lid", Vector3.new(0.36, 0.34, 0.05), BRASS_PALE) :: BasePart, side = side })
        -- One of the tufts has snapped off short.
        add(
            headPieces,
            part("Tuft", Vector3.new(0.09, if side > 0 then 0.18 else 0.42, 0.14), TEAL_PALE),
            CFrame.new(side * 0.34, if side > 0 then 0.56 else 0.66, 0) * CFrame.Angles(0, 0, math.rad(side * -24))
        )
    end

    local feathers: { Feather } = {}
    for _, side in { -1, 1 } do
        for i, feather in FEATHERS do
            local color = if side < 0 then feather.mended else feather.color
            -- (The mended ones are cut a little short.)
            local long = feather.long * (if side < 0 and color ~= feather.color then 0.86 else 1)
            local made: Feather = {
                part = part("Feather", Vector3.new(0.22, long, 0.05), color),
                side = side,
                index = i,
                long = long,
            }
            table.insert(feathers, made)
        end
    end
    -- Its own left is -X.
    local function move(feet: CFrame, pose: EchoScenes.Pose, beats: number, much: number): CFrame
        local rad = math.rad
        local flight = pose.flight
        local shaken = EchoParts.shaken(feet, pose.shake)
        -- Leaning into its flight, about its middle.
        local body = shaken
            * CFrame.new(0, MIDDLE, 0)
            * CFrame.Angles(rad(-LEANS) * flight, 0, 0)
            * CFrame.new(0, -MIDDLE, 0)
        for _, piece in bodyPieces do
            piece.part.CFrame = body * piece.at
        end
        -- Its feet are drawn up under it.
        local tucked = body
            * CFrame.new(0, 0.2, 0.05)
            * CFrame.Angles(rad(62) * flight, 0, 0)
            * CFrame.new(0, -0.2, -0.05)
        for _, piece in feetPieces do
            piece.part.CFrame = tucked * piece.at
        end
        local tail = body * CFrame.new(0, 0.3, 0.34) * CFrame.Angles(rad(-24 - 20 * flight), 0, 0)
        for _, piece in tailPieces do
            piece.part.CFrame = tail * piece.at
        end

        -- Its head: sunk on its chest, or turned, tipped and held up against its lean.
        local look = pose.head
        local neck = body
            * NECK
            * CFrame.new(0, -0.05 * pose.sag, -0.05 * pose.sag)
            * CFrame.Angles(rad(LEANS * 0.92) * flight, 0, 0)
            * CFrame.Angles(0, rad(look.yaw), 0)
            * CFrame.Angles(rad(look.pitch - SINKS * pose.sag), 0, 0)
            * CFrame.Angles(0, 0, rad(-look.roll))
        for _, piece in headPieces do
            piece.part.CFrame = neck * piece.at
        end
        for _, lid in lids do
            local open = if lid.side < 0 then pose.lidL else pose.lidR
            -- Up, and back in under its brow.
            lid.part.CFrame = neck
                * CFrame.new(lid.side * EYE_X, EYE_Y + 0.02 + 0.13 * open, EYE_Z - 0.05 + 0.24 * open)
                * CFrame.Angles(rad(-24) * open, 0, 0)
        end

        -- Its wings: folded back along its sides, or fanned out; and laid flat to fly, beating.
        local flap = EchoMoves.flap(beats) * much
        for _, feather in feathers do
            local side = feather.side
            local open = if side < 0 then pose.openL else pose.openR
            local at = body * Vector3.new(side * SHOULDER_X, SHOULDER_Y, SHOULDER_Z)
            local wing = CFrame.new(at)
                * shaken.Rotation
                * CFrame.Angles(0, 0, rad(side * flap) * flight)
                * CFrame.Angles(rad(-86) * flight, 0, 0)
                * CFrame.Angles(0, rad(-side * 82) * (1 - open), 0)
            local i = feather.index
            local way = 3 + 3 * i + (4 + 14 * i) * open
            feather.part.CFrame = wing
                * CFrame.new(side * (0.02 + 0.075 * i * open), 0.06 * open, 0.03 * (i - 3))
                * CFrame.Angles(0, 0, rad(side * way))
                * CFrame.new(0, -feather.long / 2, 0)
        end

        return neck
    end

    return {
        folder = folder,
        parts = parts,
        core = core,
        eyes = eyes,
        lamp = EchoParts.lampOn(core),
        shown = 1,
        seen = {},
        looks = CFrame.identity,
        move = move,
        keyhole = function(feet: CFrame): CFrame
            return feet * KEYHOLE
        end,
    }
end

return EchoBlocks
