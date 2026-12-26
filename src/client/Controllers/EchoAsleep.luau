--!strict

--[[
    Echo asleep on its perch behind the wall (M4, docs 18-Echo.md), on this screen: a small
    brass owl, head down, breathing slowly.

    Plain blocks for now: Kevin picked the broken one (26 Dec 2026), and it is being built in
    Blender.
]]

local hex = Color3.fromHex
local BRASS, BRASS_DARK = hex("#C08A3E"), hex("#7D5A2A")
local TEAL, TEAL_PALE = hex("#1F6F6B"), hex("#9ED6CC")
local IRON, COPPER = hex("#5A5C66"), hex("#9C5B3C")
local STONE = hex("#CFC4B8")
-- The top of the perch.
local PERCH_HIGH = 4.4
-- Seconds for one breath.
local BREATH = 4.6

type Piece = { part: BasePart, at: CFrame, head: boolean }

export type Echo = {
    folder: Folder,
    -- Its feet, facing the doorway.
    stands: CFrame,
    pieces: { Piece },
}

local EchoAsleep = {}

-- `floor` is the floor under the perch, facing the doorway (-Z).
function EchoAsleep.build(floor: CFrame, parent: Instance): Echo
    local folder = Instance.new("Folder")
    folder.Name = "Echo"
    folder.Parent = parent
    local pieces: { Piece } = {}
    local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
        local made = Instance.new("Part")
        made.Name = name
        made.Anchored = true
        made.CanCollide = false
        made.CanTouch = false
        made.CanQuery = false
        made.Size = size
        made.Color = color
        made.Material = material
        made.Parent = folder
        return made
    end
    local smooth, stone = Enum.Material.SmoothPlastic, Enum.Material.Marble
    part("PerchFoot", Vector3.new(1.8, 0.4, 1.8), STONE, stone).CFrame = floor * CFrame.new(0, 0.2, 0)
    part("PerchPost", Vector3.new(0.5, PERCH_HIGH - 0.4, 0.5), STONE, stone).CFrame = floor
        * CFrame.new(0, PERCH_HIGH / 2, 0)
    part("PerchBar", Vector3.new(2.2, 0.3, 0.45), BRASS_DARK, smooth).CFrame = floor
        * CFrame.new(0, PERCH_HIGH - 0.15, 0)

    local function piece(name: string, size: Vector3, at: CFrame, color: Color3, head: boolean?)
        local made: Piece = { part = part(name, size, color, smooth), at = at, head = head == true }
        table.insert(pieces, made)
    end
    piece("Body", Vector3.new(0.78, 0.86, 0.66), CFrame.new(0, 0.5, 0), BRASS)
    piece("Chest", Vector3.new(0.4, 0.4, 0.08), CFrame.new(0, 0.46, -0.35), TEAL)
    -- One leg is iron.
    piece("FootR", Vector3.new(0.14, 0.12, 0.3), CFrame.new(0.18, 0.05, -0.1), IRON)
    piece("FootL", Vector3.new(0.14, 0.12, 0.3), CFrame.new(-0.18, 0.05, -0.1), BRASS_DARK)
    for _, side in { -1, 1 } do
        -- Folded wings, with feathers that do not match.
        for i, color in { TEAL, if side > 0 then COPPER else TEAL_PALE, if side > 0 then TEAL else IRON } do
            piece(
                "Feather",
                Vector3.new(0.1, 0.86 - i * 0.08, 0.26),
                CFrame.new(side * (0.42 + 0.02 * i), 0.5 - 0.03 * i, -0.2 + 0.2 * i)
                    * CFrame.Angles(math.rad(8 * i), 0, math.rad(side * 5)),
                color
            )
        end
        piece("Lid", Vector3.new(0.34, 0.3, 0.08), CFrame.new(side * 0.21, 0.02, -0.36), BRASS_DARK, true)
        piece(
            "Tuft",
            Vector3.new(0.08, if side > 0 then 0.2 else 0.46, 0.14),
            CFrame.new(side * 0.34, if side > 0 then 0.34 else 0.44, 0) * CFrame.Angles(0, 0, math.rad(side * -26)),
            TEAL_PALE,
            true
        )
    end
    piece("Head", Vector3.new(0.86, 0.56, 0.68), CFrame.new(0, 0.06, 0), BRASS, true)
    piece("Beak", Vector3.new(0.12, 0.2, 0.14), CFrame.new(0, -0.12, -0.38), BRASS_DARK, true)
    return { folder = folder, stands = floor * CFrame.new(0, PERCH_HIGH, 0), pieces = pieces }
end

function EchoAsleep.update(echo: Echo)
    local k = math.sin(os.clock() * math.pi * 2 / BREATH)
    local body = echo.stands * CFrame.Angles(math.rad(-3 + k), 0, 0)
    -- Its head has sunk forward onto its chest, a little to one side.
    local head = body * CFrame.new(0, 1.12 + 0.02 * k, -0.08) * CFrame.Angles(math.rad(-20 - 2 * k), 0, math.rad(7))
    for _, piece in echo.pieces do
        piece.part.CFrame = (if piece.head then head else body) * piece.at
    end
end

return EchoAsleep
