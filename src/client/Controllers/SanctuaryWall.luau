--!strict

--[[
    The wall that shifts, on this screen (M4, docs 18-Echo.md): each player has their own,
    because each has played their own songs. Shared/World/Sanctuary says where every stone is;
    this builds them, moves them, lights their golden lines, and makes the noise of it.

    Plain blocks for now: the carved wall is being made in Blender.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sanctuary = require(Shared:WaitForChild("World"):WaitForChild("Sanctuary"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

local hex = Color3.fromHex
local STONES = { hex("#EFE4D6"), hex("#E6D8CA"), hex("#F3EADD") }
-- A line before its song has been played, and after.
local DULL, LIT = hex("#8E7A55"), hex("#FFE3A0")
-- A stone counts as out of the wall when it has come this far.
local LOOSE = 0.35

type Moving = {
    stone: Sanctuary.Stone,
    part: BasePart,
    lines: { { part: BasePart, at: CFrame } },
    loose: boolean,
}

export type Wall = {
    folder: Folder,
    -- The foot of the wall's middle, on the front of it, facing out (+Z).
    origin: CFrame,
    stones: { Moving },
    -- What stops you walking through it, until the doorway opens.
    door: BasePart,
}

local SanctuaryWall = {}

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
    local made = Instance.new("Part")
    made.Name = name
    made.Anchored = true
    made.CanCollide = false
    made.CanTouch = false
    made.Size = size
    made.Color = color
    made.Material = material
    made.Parent = parent
    return made
end

-- `floor` is the crystal's place on the floor.
function SanctuaryWall.build(floor: CFrame, parent: Instance): Wall
    local folder = Instance.new("Folder")
    folder.Name = "SanctuaryWall"
    folder.Parent = parent
    local size, depth = Sanctuary.StoneSize, Sanctuary.StoneDepth
    local stones: { Moving } = {}
    for i, stone in Sanctuary.stones do
        local color = STONES[(i * 7 + stone.row) % #STONES + 1]
        local face = Vector3.new(size - 0.08, size - 0.08, depth)
        local moving: Moving = {
            stone = stone,
            part = part("WallStone", face, color, Enum.Material.Marble, folder),
            lines = {},
            loose = false,
        }
        for _, line in Sanctuary.lines(stone) do
            local strip: BasePart =
                part("WallLine", Vector3.new(line.length, 0.32, 0.16), DULL, Enum.Material.Neon, folder)
            strip.CanQuery = false
            strip.CastShadow = false
            local at = CFrame.new(line.x, line.y, depth / 2) * CFrame.Angles(0, 0, line.angle)
            table.insert(moving.lines, { part = strip, at = at })
        end
        table.insert(stones, moving)
    end
    local origin = floor * CFrame.new(0, 0, Sanctuary.WallZ)
    -- It can't be walked through anywhere, except the doorway once that is open.
    local wide, high = Sanctuary.door()
    local beside = (Sanctuary.wallWidth() - wide) / 2
    local function solid(across: number, x: number): BasePart
        local made = part("WallSolid", Vector3.new(across, high * 2, depth), LIT, Enum.Material.SmoothPlastic, folder)
        made.CFrame = origin * CFrame.new(x, high, -depth / 2)
        made.Transparency = 1
        made.CanCollide = true
        return made
    end
    solid(beside, -(wide + beside) / 2)
    solid(beside, (wide + beside) / 2)
    return { folder = folder, origin = origin, stones = stones, door = solid(wide, 0) }
end

-- Shows it with each of its songs played this far, and the doorway open this far (0 to 1).
-- `quietly`: it is simply so, and nothing is heard.
function SanctuaryWall.update(wall: Wall, played: { number }, opened: number, quietly: boolean?)
    local depth = Sanctuary.StoneDepth
    for _, moving in wall.stones do
        local stone = moving.stone
        local share = played[stone.song]
        local pose = Sanctuary.pose(stone, share, opened)
        local at = wall.origin
            * CFrame.new(stone.x + pose.along, stone.y, pose.out - depth / 2)
            * CFrame.Angles(0, 0, pose.roll)
        moving.part.CFrame = at
        -- (Those that have slid aside stand in front of the wall.)
        moving.part.CanCollide = pose.along ~= 0
        for _, line in moving.lines do
            line.part.CFrame = at * line.at
            line.part.Color = DULL:Lerp(LIT, share)
        end
        local loose = pose.out > LOOSE
        if loose ~= moving.loose then
            moving.loose = loose
            if not quietly then
                SoundPlayer.play(if loose then Sfx.sanctuary.loosen else Sfx.sanctuary.settle, at.Position, 0.7)
            end
        end
    end
    wall.door.CanCollide = opened < 0.85
end

return SanctuaryWall
