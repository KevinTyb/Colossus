--!strict

--[[
    The sanctuary (M4, docs 18-Echo.md): where it is, what stands where in it, and the wall
    that shifts. Pure: tested in Lune.

    Kevin's call (26 Dec 2026): the stairs of light lead to a whole new area with a design
    like heaven, nothing like anywhere in the valley. Songs play there, you play them back on
    a crystal, and then a wall starts shifting and reveals where Echo lies.

    It is built far away from the valley and from the Warden's field, high up, and players are
    taken there behind a black screen (server SanctuaryService).

    Its own frame: the crystal in the middle, on the floor. You arrive at +Z and walk towards
    -Z; the wall is behind the crystal, and Echo behind the wall.
]]

local Sanctuary = {}

-- The foot of the crystal (world).
Sanctuary.X = 0
Sanctuary.Y = 900
Sanctuary.Z = 6000
-- Within this many studs of it a player is in the sanctuary (its sky, light and music).
Sanctuary.Reach = 1200

-- The way in: where you open your eyes, and the arch that leads back down behind you.
Sanctuary.ArriveZ = 54
Sanctuary.ArchZ = 74
-- Half as wide as the walk to the middle, and the court round the crystal.
Sanctuary.WalkHalf = 17
Sanctuary.WalkZ = 78
Sanctuary.CourtHalf = 42
Sanctuary.CourtFront = 20
-- The front of the wall, and Echo's perch behind it.
Sanctuary.WallZ = -40
Sanctuary.EchoZ = -53
-- How high the crystal's dais is.
Sanctuary.DaisY = 1.2
-- How far under the floor somebody has to be to have fallen off.
Sanctuary.FallY = -14

function Sanctuary.contains(x: number, y: number, z: number): boolean
    local dx, dy, dz = x - Sanctuary.X, y - Sanctuary.Y, z - Sanctuary.Z
    return dx * dx + dy * dy + dz * dz <= Sanctuary.Reach * Sanctuary.Reach
end

--[[
    The wall is a picture that has been taken apart: 24 square stones, each with golden lines
    on it, every one turned the wrong way. Each song turns eight of them back, from the
    outside in, until the lines are a pair of wings round a doorway. Then the four stones in
    the doorway slide out of the way.
]]
export type Stone = {
    column: number,
    row: number,
    -- Its middle, from the middle of the wall's foot.
    x: number,
    y: number,
    -- The song that turns it.
    song: number,
    -- How many quarter turns it is out by.
    turns: number,
    -- It turns with the first half of its song's stones, or the second: no two neighbours
    -- ever turn at once.
    second: boolean,
    -- Which way it slides when the doorway opens (0: it stays).
    slides: number,
}

export type Pose = {
    -- How far it has come out of the wall, and along it.
    out: number,
    along: number,
    -- How far it is turned, about the way it faces (radians).
    roll: number,
}

-- How big each stone is across, and how thick.
Sanctuary.StoneSize = 6.5
Sanctuary.StoneDepth = 2.6
Sanctuary.Columns = 6
Sanctuary.Rows = 4
-- The doorway: this many stones wide and high.
local DOOR_WIDE, DOOR_HIGH = 2, 2
-- A stone comes this far out before it turns or slides: clear of the ones beside it.
local OUT = 2.9
-- The lines of the wings all lead away from this height in the middle of the doorway.
local WINGS_FROM = 3
-- And lie this far apart on a stone.
local LINES_APART = 2

local function smooth(from: number, to: number, x: number): number
    local k = math.clamp((x - from) / (to - from), 0, 1)
    return k * k * (3 - 2 * k)
end

local stones: { Stone } = {}
for row = 1, Sanctuary.Rows do
    for column = 1, Sanctuary.Columns do
        local fromMiddle = column - (Sanctuary.Columns + 1) / 2
        local side = if fromMiddle < 0 then -1 else 1
        local inDoor = math.abs(fromMiddle) < DOOR_WIDE / 2 and row <= DOOR_HIGH
        local stone: Stone = {
            column = column,
            row = row,
            x = fromMiddle * Sanctuary.StoneSize,
            y = (row - 0.5) * Sanctuary.StoneSize,
            -- The outer columns first.
            song = Sanctuary.Columns / 2 + 0.5 - math.abs(fromMiddle),
            turns = if (column + 2 * row) % 3 == 0 then -side else side,
            second = (column + row) % 2 == 1,
            slides = if inDoor then side else 0,
        }
        table.insert(stones, table.freeze(stone))
    end
end
Sanctuary.stones = table.freeze(stones)

function Sanctuary.wallWidth(): number
    return Sanctuary.Columns * Sanctuary.StoneSize
end

function Sanctuary.wallHeight(): number
    return Sanctuary.Rows * Sanctuary.StoneSize
end

-- How wide and how high the doorway is.
function Sanctuary.door(): (number, number)
    return DOOR_WIDE * Sanctuary.StoneSize, DOOR_HIGH * Sanctuary.StoneSize
end

-- Where a stone is once its song has played this far (0 to 1), and the doorway has opened
-- this far (0 to 1).
function Sanctuary.pose(stone: Stone, played: number, opened: number): Pose
    local from = if stone.second then 0.45 else 0
    local turned = math.clamp((played - from) / 0.55, 0, 1)
    local out = math.min(smooth(0, 0.25, turned), 1 - smooth(0.75, 1, turned))
    local slid = 0
    if stone.slides ~= 0 then
        -- The upper pair goes first.
        local waits = if stone.row == DOOR_HIGH then 0 else 0.2
        local gone = math.clamp((opened - waits) / 0.8, 0, 1)
        out = math.max(out, smooth(0, 0.25, gone))
        slid = smooth(0.25, 1, gone) * stone.slides * DOOR_WIDE * Sanctuary.StoneSize
    end
    return {
        out = OUT * out,
        along = slid,
        roll = (1 - smooth(0.25, 0.75, turned)) * stone.turns * math.pi / 2,
    }
end

-- A golden line on a stone's face: its middle, how it lies (radians, 0 along x), and how long.
export type Line = { x: number, y: number, angle: number, length: number }

-- The lines on one stone, as they lie when it is the right way up: they lead away from the
-- foot of the doorway, like the feathers of a wing.
function Sanctuary.lines(stone: Stone): { Line }
    local half = Sanctuary.StoneSize / 2 - 0.35
    local angle = math.atan2(stone.y - WINGS_FROM, stone.x)
    local dx, dy = math.cos(angle), math.sin(angle)
    local found: { Line } = {}
    for side = -1, 1 do
        local ox, oy = -dy * side * LINES_APART, dx * side * LINES_APART
        -- As far as the stone reaches, each way.
        local from, to = -math.huge, math.huge
        for _, axis in { { ox, dx }, { oy, dy } } do
            local offset, way = axis[1], axis[2]
            if math.abs(way) > 1e-6 then
                local a, b = (-half - offset) / way, (half - offset) / way
                from, to = math.max(from, math.min(a, b)), math.min(to, math.max(a, b))
            end
        end
        if to - from > 1 then
            local middle = (from + to) / 2
            table.insert(found, {
                x = ox + dx * middle,
                y = oy + dy * middle,
                angle = angle,
                length = to - from,
            })
        end
    end
    return found
end

return table.freeze(Sanctuary)
