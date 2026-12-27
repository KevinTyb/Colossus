--!strict

--[[
    Where everything in a room of the dungeon stands (server World/DungeonBuild puts it there).
    Pure: tested in Lune.

    Every measure is from the room's entry: the middle of its doorway on the floor, X to the
    right and -Z into the room, as you come in. The walls are a grid of pieces, 16 wide and 13
    high. The middle of the room is always empty, so that the bosses and you have room to move:
    all the scenery stands in the two strips beside it, against the side walls.
]]

export type Kit = "DungeonKit" | "FoundryKit" | "HallsKit" | "GiantsKit"
export type Theme = "Foundry" | "Drowned" | "Giants"

export type Size = {
    wide: number,
    deep: number,
    high: number,
    -- As wide as this in the middle, and as deep as the room, nothing stands in the way.
    free: number,
}

-- A piece of a kit: its origin, turned by `yaw` degrees. The front of a piece (+Z) faces into
-- the room at yaw 0 on the far wall.
export type Piece = {
    kit: Kit,
    name: string,
    x: number,
    y: number,
    z: number,
    yaw: number,
    -- Stretched along its own X by this much (1: as it was made).
    stretch: number,
    -- It has a part that glows, named "<name>_Glow".
    glows: boolean,
    -- Set against a wall by its back: its origin is this far out plus half its own depth. (In the
    -- HallsKit and the GiantsKit the origin of such a piece is at its back already.)
    againstWall: boolean,
    -- It hangs from its origin and swings.
    hangs: boolean,
    -- Part of the crane, which goes to and fro over the room.
    isCrane: boolean,
    -- Solid, and no larger than this (nil: only looked at).
    solid: Block?,
}
-- Along the wall, up, and out of it.
export type Block = { wide: number, high: number, deep: number }

-- What is solid, or stands there until the kits do: a plain box by its middle.
--   Water   the river in the drowned halls: you wade through it
--   Bed     what is under the water, and the walls down there
--   Kerb    the edge of the dry floor
--   Walk    a way over the water
--   Groove  the floor under the tracks of the unfinished giants
export type BoxKind = "Wall" | "Floor" | "Trim" | "Metal" | "Groove" | "Water" | "Bed" | "Kerb" | "Walk"
export type Box = {
    kind: BoxKind,
    x: number,
    y: number,
    z: number,
    wide: number,
    high: number,
    deep: number,
}

-- Water that falls: from this middle of its upper edge, turned like a piece, down to `foot`. By
-- then it is `aside` to its right and `out` before it.
export type Fall = {
    x: number,
    y: number,
    z: number,
    yaw: number,
    wide: number,
    foot: number,
    aside: number,
    out: number,
    -- It ends in water (and not where the next one begins).
    splashes: boolean,
}

-- `clear`: from the door behind you this far in, the middle of the room is empty.
-- `light`: where the roof is broken and light comes down.
export type Plan = {
    size: Size,
    clear: number,
    pieces: { Piece },
    boxes: { Box },
    falls: { Fall },
    light: { x: number, z: number }?,
}

local RoomPlan = {}

-- The grid of the walls and floors.
local TILE, ROW = 16, 13
RoomPlan.Tile, RoomPlan.Row = TILE, ROW
-- The strip beside the empty middle, and the foundry's channel at its inner edge.
local STRIP, CHANNEL = 16, 3.2
RoomPlan.Strip, RoomPlan.Channel = STRIP, CHANNEL
RoomPlan.DoorWide, RoomPlan.DoorHigh = 14, 16
-- The walls and floors are this thick.
RoomPlan.Thick = 3
-- The way between two rooms, and the longer one that goes down to the next floor.
RoomPlan.Passage, RoomPlan.SteepPassage, RoomPlan.SteepDown = 18, 42, 13
-- The crane's rails are this high.
local RAIL = 2
-- The metal lies this far under the floor.
local METAL_UNDER = 0.4
-- The river in the drowned halls: how far under the floor its surface is, and what you wade on.
local WATER_UNDER, BED_UNDER = 0.7, 1.5
-- The edge of the dry floor is this wide, and lies before it.
local KERB = 1.2
RoomPlan.WaterUnder = WATER_UNDER

local ROOM: Size = table.freeze({ wide = 96, deep = 64, high = 39, free = 64 })
local BOSS: Size = table.freeze({ wide = 128, deep = 128, high = 52, free = 96 })

function RoomPlan.size(isBoss: boolean): Size
    return if isBoss then BOSS else ROOM
end

-- A wall seen from inside: the middle of its foot, the way along it (to the right as you look
-- at it) and which way its pieces are turned.
type Wall = {
    x: number,
    z: number,
    alongX: number,
    alongZ: number,
    yaw: number,
    length: number,
    hasDoor: boolean,
}

-- Whether one of a room's ways out lies there: -1 left, 0 straight on, 1 right.
local function leads(turns: { number }, turn: number): boolean
    return table.find(turns, turn) ~= nil
end

-- Behind you, left, ahead, right.
local function walls(size: Size, turns: { number }): { Wall }
    local half, middle = size.wide / 2, -size.deep / 2
    return {
        { x = 0, z = 0, alongX = -1, alongZ = 0, yaw = 180, length = size.wide, hasDoor = true },
        { x = -half, z = middle, alongX = 0, alongZ = -1, yaw = 90, length = size.deep, hasDoor = leads(turns, -1) },
        { x = 0, z = -size.deep, alongX = 1, alongZ = 0, yaw = 0, length = size.wide, hasDoor = leads(turns, 0) },
        { x = half, z = middle, alongX = 0, alongZ = 1, yaw = -90, length = size.deep, hasDoor = leads(turns, 1) },
    }
end

--[[
    The things that stand at the side walls, as large as they were made. The pillars of those walls
    leave places between them: a long one in the middle (and in a boss's room two more), and one
    in each corner that is as long as the narrow moulds.
]]
local THINGS: { [string]: Block } = table.freeze({
    MouldHand = { wide = 14, high = 15.4, deep = 11.8 },
    MouldHelm = { wide = 14, high = 14.6, deep = 11.8 },
    MouldShut = { wide = 13.7, high = 14.5, deep = 6.9 },
    MouldSword = { wide = 21.4, high = 6.4, deep = 7.3 },
    ToolRack = { wide = 8.5, high = 10, deep = 2.3 },
    Ingots = { wide = 7.6, high = 3.7, deep = 5.9 },
    SlagHeap = { wide = 7.6, high = 3.2, deep = 6.5 },
    Furnace = { wide = 32, high = 39, deep = 10.2 },
    -- The drowned halls.
    FaceFallen = { wide = 21.9, high = 15.8, deep = 10.7 },
    HandOpen = { wide = 14, high = 12.6, deep = 9.3 },
    Mason_A = { wide = 10.7, high = 13.2, deep = 8.3 },
    Mason_B = { wide = 8.8, high = 11.4, deep = 9.1 },
    ColumnFallen = { wide = 20.9, high = 6.4, deep = 5.9 },
    ColumnBroken = { wide = 6, high = 12.1, deep = 7.3 },
    Lamp = { wide = 2.3, high = 9.5, deep = 2.3 },
    Weeper = { wide = 31.8, high = 39, deep = 9.9 },
    -- The unfinished giants.
    Knight_A = { wide = 24, high = 30, deep = 10.7 },
    Knight_B = { wide = 24, high = 30, deep = 10.7 },
    KnightDone = { wide = 13, high = 23.4, deep = 9 },
    HeadBlock = { wide = 13.6, high = 11.9, deep = 10 },
    HandBlock = { wide = 12.8, high = 10.7, deep = 9 },
    Scaffold_A = { wide = 12.9, high = 17, deep = 5.9 },
    Scaffold_B = { wide = 11.9, high = 9, deep = 4.9 },
    ToolBench = { wide = 9, high = 4.4, deep = 3.7 },
    LanternPost = { wide = 2.3, high = 9, deep = 2.2 },
    Cradle = { wide = 32, high = 45, deep = 10 },
}) :: any
local MOULDS = table.freeze({ "MouldHand", "MouldHelm", "MouldSword", "MouldShut" })
local NARROW = table.freeze({ "MouldHand", "MouldHelm", "MouldShut" })
local HEAPS = table.freeze({ "Ingots", "SlagHeap" })
-- From a corner to the middle of the place in it.
local CORNER = 7.15
-- What can be in a long place of the drowned halls, besides the face.
local LONG = table.freeze({ "Masons", "Column", "Hand" })
-- The masons stand in the water, this far out of the wall by their middle. Behind them there is
-- room for the roots, and this much of it at a corner.
local MASON_OUT, ROOTS_DEEP = 8.6, 3.7
-- The fallen column lies before the drain, its back this far out.
local COLUMN_OUT = 4.8
-- Where the river comes out of the broken drain: so high, so far out of the wall and so wide.
local DRAIN = table.freeze({ high = 8.34, out = 2.9, wide = 2.7 })
-- Out of the great face's eyes it runs down the cheeks and over the jaw into the trough, along
-- these points: so far to its side, so high and so far out of the wall. (A hair before the stone.)
type Point = { side: number, high: number, out: number }
local TEARS: { Point } = {
    { side = 3.95, high = 20.9, out = 5.35 },
    { side = 3.9, high = 19, out = 5.6 },
    { side = 3.65, high = 14, out = 4.65 },
    { side = 3.6, high = 12.4, out = 4.3 },
    { side = 3.5, high = 1, out = 3.9 },
}
local TEAR_WIDE = 0.6
-- What hangs on the walls: ivy from this far under the roof, where the cornice hides its edge, and
-- a lamp on a pillar's face.
local IVY_UNDER, SCONCE_HIGH, PIER_OUT = 1.9, 9, 2
-- A lantern's post before a pillar.
local POST_OUT = 3.6
-- The water's line on the walls ahead and behind you is a hair lower than at the sides: they cross
-- in the corners, and would flicker.
local LINE_LOWER = 0.03

-- Linen that hangs down before a wall ahead or behind you, and under a beam: so far from the wall
-- ahead, from the one at the side, and under the roof (its edge is behind the cornice).
local CLOTH_OUT, CLOTH_IN, CLOTH_UNDER = 1.6, 15.1, 1.4
-- In the boss's room the hollow and the finished knight are this far from the middle of the wall.
local BESIDE_GREAT = 41.3
-- The lanterns on the block that the Daughter was carved out of: so far along, up and out of the wall.
local CRADLE_LANTERNS = table.freeze({ { 12.4, 21.4, 8 }, { -12.4, 12.6, 8 } }) :: { { number } }

-- What belongs to each knight that is still in his block: a scaffold and the lantern on it, so far
-- along from him, up, and out of the wall.
type Beside = { scaffold: string, along: number, out: number, lantern: { number } }
local BESIDE: { [string]: Beside } = {
    Knight_A = { scaffold = "Scaffold_A", along = -7.45, out = 9.5, lantern = { -2.4, 12.15, 9.5 } },
    Knight_B = { scaffold = "Scaffold_B", along = 7, out = 9.2, lantern = { 9.6, 5.15, 9.2 } },
}
-- What stands in the corners of their rooms besides the great helmet, each of it once.
local CORNERS = table.freeze({ "KnightDone", "HandBlock", "Workplace" })

-- Where the pillars of a wall stand along it, from its middle.
function RoomPlan.piers(size: Size, isSide: boolean, hasDoor: boolean): { number }
    if isSide then
        return if size.deep > 64 then { -48, -16, 16, 48 } else { -16, 16 }
    end
    if size.wide <= 96 then
        return { -16, 16 }
    end
    -- (Not at 48: there the metal comes out of the wall.)
    return if hasDoor then { -32, -16, 16, 32 } else { -32, 32 }
end

--[[
    The whole room. `turns` is where its ways out lie: -1 left, 0 straight on, 1 right (never both
    sides: one of them has the largest things). `rolls` gives numbers in [0, 1) for what differs from room to room.
]]
function RoomPlan.make(isBoss: boolean, turns: { number }, theme: Theme, rolls: () -> number): Plan
    local size = RoomPlan.size(isBoss)
    local thick = RoomPlan.Thick
    local pieces: { Piece } = {}
    local boxes: { Box } = {}
    local falls: { Fall } = {}
    local light: { x: number, z: number }? = nil

    local function put(kit: Kit, name: string, x: number, y: number, z: number, yaw: number): Piece
        local piece: Piece = {
            kit = kit,
            name = name,
            x = x,
            y = y,
            z = z,
            yaw = yaw,
            stretch = 1,
            glows = false,
            againstWall = false,
            hangs = false,
            isCrane = false,
            solid = nil,
        }
        table.insert(pieces, piece)
        return piece
    end
    local function box(kind: BoxKind, x: number, y: number, z: number, wide: number, high: number, deep: number)
        table.insert(boxes, { kind = kind, x = x, y = y, z = z, wide = wide, high = high, deep = deep })
    end
    local function pick(list: { string }): string
        return list[math.min(math.floor(rolls() * #list) + 1, #list)]
    end
    -- One of the same piece's looks: mostly the plain one, now and then the broken one.
    local function look(name: string): string
        local roll = rolls()
        return name .. (if roll < 0.5 then "_A" elseif roll < 0.85 then "_B" else "_C")
    end

    -- The walls ------------------------------------------------------------------------
    local rows = size.high / ROW
    for _, wall in walls(size, turns) do
        local function at(along: number, out: number): (number, number)
            -- `out` is into the room. Its front points along (sin yaw, cos yaw).
            local yaw = math.rad(wall.yaw)
            return wall.x + wall.alongX * along + math.sin(yaw) * out,
                wall.z + wall.alongZ * along + math.cos(yaw) * out
        end
        -- A box by its middle: `long` along the wall and `deep` out of it.
        local function along(kind: BoxKind, a: number, out: number, y: number, long: number, high: number, deep: number)
            local x, z = at(a, out)
            local isSide = wall.alongX == 0
            box(kind, x, y, z, if isSide then deep else long, high, if isSide then long else deep)
        end
        local columns = wall.length / TILE
        for row = 1, rows do
            for column = 1, columns do
                local a = (column - (columns + 1) / 2) * TILE
                -- The doorway's own piece fills the two in the middle of the lowest two rows.
                if not (wall.hasDoor and row <= 2 and math.abs(a) < TILE) then
                    local x, z = at(a, -0.5)
                    put("DungeonKit", look("Wall"), x, (row - 1) * ROW, z, wall.yaw)
                end
            end
        end
        for column = 1, columns do
            local a = (column - (columns + 1) / 2) * TILE
            if not (wall.hasDoor and math.abs(a) < TILE) then
                local x, z = at(a, 0.6)
                put("DungeonKit", "Foot", x, 0, z, wall.yaw)
            end
            local x, z = at(a, 0.8)
            -- (A hair lower at the sides, so that nothing flickers where two of them cross.)
            put("DungeonKit", "Cornice", x, size.high - (if wall.alongX == 0 then 2.02 else 2), z, wall.yaw)
        end
        for _, a in RoomPlan.piers(size, wall.alongX == 0, wall.hasDoor) do
            local x, z = at(a, 1)
            for row = 1, rows do
                put("DungeonKit", "PierShaft", x, (row - 1) * ROW, z, wall.yaw)
            end
            x, z = at(a, 1.2)
            put("DungeonKit", "PierFoot", x, 0, z, wall.yaw)
            put("DungeonKit", "PierHead", x, size.high - 2.6, z, wall.yaw)
        end
        local full = wall.length + thick * 2
        if wall.hasDoor then
            local x, z = at(0, -0.5)
            put("DungeonKit", "DoorWall", x, 0, z, wall.yaw).glows = true
            local side = (full - RoomPlan.DoorWide) / 2
            for _, sign in { -1, 1 } do
                along("Wall", sign * (RoomPlan.DoorWide + side) / 2, -thick / 2, size.high / 2, side, size.high, thick)
                along(
                    "Trim",
                    sign * (RoomPlan.DoorWide / 2 + 1.4),
                    0.9,
                    RoomPlan.DoorHigh / 2 + 1,
                    2.8,
                    RoomPlan.DoorHigh + 2,
                    2.2
                )
            end
            local over = size.high - RoomPlan.DoorHigh
            along("Wall", 0, -thick / 2, RoomPlan.DoorHigh + over / 2, RoomPlan.DoorWide, over, thick)
            along("Trim", 0, 0.7, RoomPlan.DoorHigh + 1.2, RoomPlan.DoorWide + 6, 2.4, 2)
        else
            along("Wall", 0, -thick / 2, size.high / 2, full, size.high, thick)
        end
    end

    -- The floor, the roof and its beams ---------------------------------------------------
    local middle = -size.deep / 2
    box("Floor", 0, -thick / 2, middle, size.free, thick, size.deep)
    if theme == "Drowned" then
        -- The roof is broken over the floor where you fight, never at the doors.
        local across, along = size.free / TILE, size.deep / TILE - 2
        light = {
            x = (math.min(math.floor(rolls() * across), across - 1) + 0.5) * TILE - size.free / 2,
            z = -(math.min(math.floor(rolls() * along), along - 1) + 1.5) * TILE,
        }
    end
    box("Wall", 0, size.high + thick / 2, middle, size.wide + thick * 2, thick, size.deep + thick * 2)
    for k = 1, size.deep / TILE do
        local z = -(k - 0.5) * TILE
        for i = 1, size.wide / TILE do
            local x = (i - 0.5) * TILE - size.wide / 2
            if math.abs(x) < size.free / 2 then
                put("DungeonKit", look("Floor"), x, 0, z, 90 * math.floor(rolls() * 4))
            end
            local isBroken = light ~= nil and light.x == x and light.z == z
            put(
                if isBroken then "HallsKit" else "DungeonKit",
                if isBroken then "CeilingBroken" else "Ceiling",
                x,
                size.high,
                z,
                0
            )
        end
    end
    for k = 1, size.deep / TILE - 1, 2 do
        local z = -k * TILE
        for i = 1, size.wide / TILE do
            put("DungeonKit", "Beam", (i - 0.5) * TILE - size.wide / 2, size.high, z, 0)
        end
        for _, sign in { -1, 1 } do
            put("DungeonKit", "Brace", sign * (size.wide / 2 - 6), size.high - 11, z, -90 * sign)
        end
    end

    -- The strips at the sides ---------------------------------------------------------------
    -- A boss's room has the furnace (or the great face) on the wall across from you, unless the way
    -- out is there.
    local great = if not isBoss or leads(turns, 0)
        then nil
        elseif theme == "Foundry" then "Furnace"
        elseif theme == "Drowned" then "Weeper"
        else "Cradle"

    -- One side of the drowned halls. The river has it: whatever stands there, stands in the water.
    local function drown(sign: number, hasFace: boolean)
        local inner, wall, yaw = size.free / 2, size.wide / 2, -90 * sign
        local isDoorSide = leads(turns, sign)
        local stripAt = sign * (inner + STRIP / 2)
        -- (The bed reaches under the floor and the walls, so that nothing is open down there.)
        box("Bed", stripAt, -BED_UNDER - 1, middle, STRIP + 2, 2, size.deep + 2)
        box("Bed", sign * (wall + 0.5), -BED_UNDER / 2, middle, 1, BED_UNDER, size.deep + 2)
        for _, z in { 0.5, -size.deep - 0.5 } do
            box("Bed", stripAt, -BED_UNDER / 2, z, STRIP, BED_UNDER, 1)
        end
        box("Kerb", sign * (inner + KERB / 2), -1.25, middle, KERB, 2.5, size.deep)
        box("Water", stripAt, -WATER_UNDER - 0.1, middle, STRIP, 0.2, size.deep)
        for k = 1, size.deep / 8 do
            local z = -(k - 0.5) * 8
            -- (The bridge brings its own.)
            if not (isDoorSide and math.abs(z - middle) < 8) then
                -- (No broken one beside it: the lamps stand there.)
                local isPlain = rolls() < 0.8 or (isDoorSide and math.abs(z - middle) < TILE)
                put("HallsKit", if isPlain then "Kerb_A" else "Kerb_B", sign * inner, 0, z, -yaw)
            end
        end
        for k = 1, size.deep / TILE do
            local a = (k - 0.5) * TILE
            local isDoor = isDoorSide and math.abs(a - size.deep / 2) < TILE
            put("HallsKit", if isDoor then "WaterlineLow" else "Waterline", sign * wall, 0, -a, yaw).againstWall = true
        end
        for _, a in RoomPlan.piers(size, true, isDoorSide) do
            put("HallsKit", "PierWet", sign * wall, 0, middle + a, yaw).againstWall = true
        end

        -- `a` is along the wall from its middle, to the door behind you, and `out` how far the
        -- middle of a thing in front of the others is from the wall.
        local function stand(name: string, a: number, out: number?): Piece
            local thing = put("HallsKit", name, sign * (wall - (out or 0)), 0, middle + a, yaw)
            thing.againstWall, thing.solid = out == nil, THINGS[name]
            thing.glows = name == "Lamp" or name == "Mason_B" or name == "ColumnBroken"
            return thing
        end

        -- The broken drain, at this place on a wall, and what runs out of it.
        local function drain(x: number, z: number, turned: number)
            put("HallsKit", "Inflow", x, 0, z, turned).againstWall = true
            table.insert(falls, {
                x = x + math.sin(math.rad(turned)) * DRAIN.out,
                y = DRAIN.high,
                z = z + math.cos(math.rad(turned)) * DRAIN.out,
                yaw = turned,
                wide = DRAIN.wide,
                foot = -WATER_UNDER,
                aside = 0,
                out = 1,
                splashes = true,
            })
        end

        -- The corners: roots on the wall behind you or ahead, or a hand under a drain. (Across from
        -- the face there is always one, so that you hear and see the river in every room.)
        local hasHand = false
        for _, nearer in { -1, 1 } do
            local z = if nearer == 1 then 0 else -size.deep
            put("HallsKit", "Waterline", sign * (wall - TILE / 2), -LINE_LOWER, z, if nearer == 1 then 180 else 0).againstWall =
                true
            local corner = nearer * (size.deep / 2 - CORNER)
            local isRoots = rolls() < 0.7
            if isRoots and (nearer == 1 or hasFace) then
                local roots = put(
                    "HallsKit",
                    pick({ "Roots_A", "Roots_B" }),
                    sign * (wall - TILE / 2),
                    0,
                    z,
                    if nearer == 1 then 180 else 0
                )
                roots.againstWall = true
                local what = pick({ "Mason_A", "Mason_B", "ColumnBroken" })
                stand(what, nearer * (size.deep / 2 - ROOTS_DEEP - THINGS[what].wide / 2), MASON_OUT)
            else
                stand("HandOpen", corner)
                drain(sign * (wall - 11.6), z, if nearer == 1 then 180 else 0)
                hasHand = true
            end
        end

        -- The long places between the pillars.
        local long: { number } = if isBoss then { -2 * TILE, 0, 2 * TILE } else { 0 }
        local open: { number } = {}
        for _, a in long do
            if a == 0 and isDoorSide then
                box("Walk", stripAt, -0.6, middle, STRIP, 1.2, RoomPlan.DoorWide)
                put("HallsKit", "Bridge", sign * wall, 0, middle, yaw).againstWall = true
                for _, half in { -1, 1 } do
                    stand("Lamp", half * (RoomPlan.DoorWide / 2 + 1.8), 13)
                end
            else
                table.insert(open, a)
            end
        end
        if hasFace and #open > 0 then
            stand("FaceFallen", table.remove(open, math.min(math.floor(rolls() * #open) + 1, #open)) :: number)
        end
        local left = table.clone(LONG :: any) :: { string }
        if hasHand and not isBoss then
            table.remove(left, table.find(left, "Hand"))
        end
        for _, a in open do
            local what = pick(left)
            table.remove(left, table.find(left, what))
            if what == "Masons" then
                stand("Mason_A", a - 6.2, MASON_OUT)
                stand("Mason_B", a + 6.2, MASON_OUT)
            elseif what == "Column" then
                -- The drain is over it.
                stand("ColumnFallen", a, COLUMN_OUT).againstWall = true
                drain(sign * wall, middle + a, yaw)
            else
                stand("HandOpen", a - 4)
                stand("Lamp", a + 9, 6)
            end
        end
        -- And from the roof, between the beams.
        for k = 1, size.deep / TILE, 2 do
            local z = -(k - 0.5 + (if sign == 1 then 1 else 0)) * TILE
            put("HallsKit", "RootsHanging", sign * (inner + STRIP * 0.45), size.high, z, yaw + rolls() * 40).hangs =
                true
        end
    end

    -- One side of the unfinished giants' workshop: blocks on their tracks, and knights that are
    -- still half in the stone.
    local corners: { [number]: { [number]: string } } = { [-1] = {}, [1] = {} }
    local knight = if rolls() < 0.5 then "Knight_A" else "Knight_B"
    local blocks: { number } = if isBoss then { -2 * TILE, 0, 2 * TILE } else { 0 }
    if theme == "Giants" then
        -- The helmet looks into the room from the left. The others are where they fall.
        corners[-1][if rolls() < 0.5 then -1 else 1] = "HeadBlock"
        local left = table.clone(CORNERS :: any) :: { string }
        for _, sign in { -1, 1 } do
            for _, nearer in { -1, 1 } do
                if corners[sign][nearer] == nil then
                    local what = pick(left)
                    table.remove(left, table.find(left, what))
                    corners[sign][nearer] = what
                end
            end
        end
        if corners[1][-1] == "KnightDone" then
            -- The high scaffold would hide the finished knight there. (They take turns, the left
            -- side first.)
            local before = #blocks - (if leads(turns, -1) then 1 else 0)
            knight = if before % 2 == 0 then "Knight_B" else "Knight_A"
        end
    end
    local function carve(sign: number)
        local inner, wall, yaw = size.free / 2, size.wide / 2, -90 * sign
        local isDoorSide = leads(turns, sign)
        local track = sign * (inner + CHANNEL / 2)
        box("Groove", track, -thick / 2, middle, CHANNEL, thick, size.deep)
        for k = 1, size.deep / 8 do
            put("GiantsKit", "Track", track, 0, -(k - 0.5) * 8, 0)
        end
        put("GiantsKit", "TrackEnd", track, 0, -0.8, 180)
        put("GiantsKit", "TrackEnd", track, 0, -size.deep + 0.8, 0)

        -- `out` is how far a thing that stands free is from the wall, by its middle.
        local function stand(name: string, a: number, out: number?): Piece
            local thing = put("GiantsKit", name, sign * (wall - (out or 0)), 0, middle + a, yaw)
            thing.againstWall, thing.solid = out == nil, THINGS[name]
            if name == "LanternPost" then
                -- Its arm points to the middle of the wall.
                thing.glows, thing.yaw = true, if a * sign > 0 then yaw + 180 else yaw
            end
            return thing
        end
        for _, nearer in { -1, 1 } do
            local what = corners[sign][nearer]
            -- So far from the wall ahead, or the one behind you.
            local function from(far: number): number
                return nearer * (size.deep / 2 - far)
            end
            if what == "KnightDone" then
                stand("KnightDone", from(7.5))
            elseif what == "HeadBlock" then
                stand("HeadBlock", from(8), 7.4)
            elseif what == "HandBlock" then
                stand("HandBlock", from(7.6), 6)
                put("GiantsKit", "HoistRope", sign * (wall - 6), size.high + 0.4, middle + from(7.6), yaw).hangs = true
            else
                stand("ToolBench", from(9), 3.1)
                stand("Chips_A", from(5), 8)
                stand("LanternPost", from(2.4), 5)
            end
        end
        for _, a in blocks do
            if a == 0 and isDoorSide then
                for _, half in { -1, 1 } do
                    stand("LanternPost", half * 8.9, 9)
                end
                stand("Chips_B", if rolls() < 0.5 then -11 else 11, 4.2)
                continue
            end
            stand(knight, a)
            local beside = BESIDE[knight]
            stand(beside.scaffold, a + sign * beside.along, beside.out)
            local lantern = stand("Lantern", a + sign * beside.lantern[1], beside.lantern[3])
            lantern.y, lantern.glows = beside.lantern[2], true
            knight = if knight == "Knight_A" then "Knight_B" else "Knight_A"
        end
        -- Linen from the ends of the first beam and the last.
        for _, z in { -TILE, -size.deep + TILE } do
            put("GiantsKit", pick({ "Cloth_A", "Cloth_B" }), sign * (wall - CLOTH_IN), size.high - 3, z, 0)
        end
    end

    -- The great fallen face lies in every one of the halls, on one side of it.
    local faceSide = if leads(turns, 1) then -1 elseif leads(turns, -1) then 1 elseif rolls() < 0.5 then -1 else 1
    for _, sign in { -1, 1 } do
        if theme == "Drowned" then
            drown(sign, sign == faceSide)
            continue
        end
        if theme == "Giants" then
            carve(sign)
        end
        local isDoorSide = leads(turns, sign)
        local inner, wall = size.free / 2, size.wide / 2
        local channelAt = sign * (inner + CHANNEL / 2)
        local side = STRIP - CHANNEL
        local sideAt = sign * (inner + CHANNEL + side / 2)
        local yaw = -90 * sign
        -- The metal runs along the inner edge, and paving lies behind it.
        if theme == "Foundry" then
            box("Metal", channelAt, -METAL_UNDER - 0.5, middle, CHANNEL, 1, size.deep)
        end
        box("Floor", sign * (wall - side / 2 + thick / 2), -thick / 2, middle, side + thick, thick, size.deep)
        for k = 1, size.deep / TILE do
            put("DungeonKit", "FloorSide", sideAt, 0, -(k - 0.5) * TILE, 0)
        end
        if theme ~= "Foundry" then
            continue
        end
        for k = 1, size.deep / 8 do
            put("FoundryKit", "Channel", channelAt, 0, -(k - 0.5) * 8, 0).glows = true
        end
        put("FoundryKit", "ChannelEnd", channelAt, 0, -0.4, 180)
        local spout = put("FoundryKit", "Spout", channelAt, 0, -size.deep, 0)
        spout.glows, spout.againstWall = true, true
        if isDoorSide then
            -- Two grates to walk over to the door by.
            for _, half in { -1, 1 } do
                put("FoundryKit", "Grate", channelAt, 0, middle + half * 4, 0)
            end
        end
        -- What stands on the paving: `a` is along the wall from its middle, to the door behind
        -- you, and `out` how far the middle of a thing in front of the others is from the wall.
        local function stand(name: string, a: number, out: number?)
            local thing = put("FoundryKit", name, sign * (wall - (out or 0)), 0, middle + a, yaw)
            thing.againstWall, thing.solid = out == nil, THINGS[name]
            thing.glows = out == nil and name ~= "MouldShut" and name ~= "ToolRack"
        end
        local last = ""
        -- (Never the same mould twice in a row.)
        local function mould(list: { string }, a: number)
            local name = pick(list)
            while name == last do
                name = pick(list)
            end
            last = name
            stand(name, a)
        end
        local corner = size.deep / 2 - CORNER
        mould(NARROW :: any, -corner)
        if isBoss then
            mould(MOULDS :: any, -2 * TILE)
        end
        if isDoorSide then
            stand("SlagHeap", if rolls() < 0.5 then -12.4 else 12.4, 5.2)
        else
            mould(MOULDS :: any, 0)
        end
        if isBoss then
            mould(MOULDS :: any, 2 * TILE)
        end
        local isShut = rolls() < 0.5 and last ~= "MouldShut"
        if isShut then
            stand("MouldShut", corner)
        else
            stand("ToolRack", corner - 1.8)
            stand(pick(HEAPS :: any), corner - 0.8, 8.2)
        end
        for k = 1, size.deep / TILE do
            local z = -(k - 0.5) * TILE
            put("FoundryKit", "Rail", sign * wall, RoomPlan.railHeight(size), z, yaw).againstWall = true
        end
        -- Pipes behind you, and across from you where nothing else is. (Their origin is at their
        -- back.)
        local pipes: { number } = if isBoss then { 40, 56 } else { 24, 40 }
        for i, x in pipes do
            if i == 2 and isShut then
                -- The mould fills that corner.
                continue
            end
            put("FoundryKit", pick({ "Pipes_A", "Pipes_B" }), sign * x, 0, 0, 180)
        end
        if not isBoss then
            put("FoundryKit", pick({ "Pipes_A", "Pipes_B" }), sign * 24, 0, -size.deep, 0)
        end
        -- Hooks hang from the first beam and the last one, where the crane doesn't come.
        for _, z in { -TILE, -size.deep + TILE } do
            put("FoundryKit", "ChainHook", sign * (inner + STRIP * 0.3), size.high - 3, z, yaw).hangs = true
        end
    end
    if great ~= nil then
        local kit: Kit = if theme == "Foundry"
            then "FoundryKit"
            elseif theme == "Drowned" then "HallsKit"
            else "GiantsKit"
        local piece = put(kit, great, 0, 0, -size.deep, 0)
        piece.glows, piece.againstWall, piece.solid = true, true, THINGS[great]
    end
    if great == "Cradle" then
        for _, at in CRADLE_LANTERNS do
            put("GiantsKit", "Lantern", at[1], at[2], -size.deep + at[3], 0).glows = true
        end
    end
    if great == "Weeper" then
        for _, sign in { -1, 1 } do
            for i = 2, #TEARS do
                local from, to = TEARS[i - 1], TEARS[i]
                table.insert(falls, {
                    x = sign * from.side,
                    y = from.high,
                    z = -size.deep + from.out,
                    yaw = 0,
                    wide = TEAR_WIDE,
                    foot = to.high,
                    aside = sign * (to.side - from.side),
                    out = to.out - from.out,
                    splashes = i == #TEARS,
                })
            end
        end
    end
    if theme ~= "Foundry" then
        -- The walls ahead and behind you, over the dry floor: a light at each pillar, and between
        -- them ivy, or linen and the hollow where one of the giants stood. Where nothing else is,
        -- there is a picture: the giants who walked into the river, or the plan of the Daughter.
        for _, wall in walls(size, turns) do
            if wall.alongX == 0 then
                continue
            end
            local kit: Kit = if theme == "Drowned" then "HallsKit" else "GiantsKit"
            local isAhead = wall.yaw == 0
            local function hang(name: string, a: number, y: number, out: number): Piece
                local front = math.cos(math.rad(wall.yaw))
                local piece = put(kit, name, wall.x + wall.alongX * a, y, wall.z + front * out, wall.yaw)
                piece.againstWall = true
                return piece
            end
            for _, a in RoomPlan.piers(size, false, wall.hasDoor) do
                if theme == "Drowned" then
                    hang("Sconce", a, SCONCE_HIGH, PIER_OUT).glows = true
                else
                    local post = hang("LanternPost", a, 0, POST_OUT)
                    post.glows, post.yaw = true, if a > 0 then wall.yaw + 180 else wall.yaw
                end
            end
            local hollow = if theme == "Giants"
                    and isAhead
                    and not wall.hasDoor
                then (if rolls() < 0.5 then -1 else 1)
                else 0
            for _, side in { -1, 1 } do
                if theme == "Drowned" then
                    hang(pick({ "Ivy_A", "Ivy_B" }), side * 1.5 * TILE, size.high - IVY_UNDER, 0)
                elseif side == hollow then
                    hang("Niche", side * (if isBoss then BESIDE_GREAT else 24.6), 0, 0)
                elseif hollow ~= 0 and isBoss then
                    hang("KnightDone", side * BESIDE_GREAT, 0, 0).solid = THINGS.KnightDone
                else
                    hang(pick({ "Cloth_A", "Cloth_B" }), side * 1.5 * TILE, size.high - CLOTH_UNDER, CLOTH_OUT)
                end
            end
            if not wall.hasDoor and great == nil then
                hang(if theme == "Drowned" then "Relief" else "PlanWall", 0, 0, 0).glows = true
            end
        end
    end
    if theme == "Foundry" then
        -- The crane: its beam across the whole room on the two rails, a little shorter than the
        -- room so that it passes the pillars, and what it carries.
        local y, z = RoomPlan.railHeight(size) + RAIL, RoomPlan.craneAt(size, 0)
        local stretch = (size.wide - 4.2) / size.wide
        for i = 1, size.wide / TILE do
            local beam = put("FoundryKit", "CraneBeam", ((i - 0.5) * TILE - size.wide / 2) * stretch, y, z, 0)
            beam.isCrane, beam.stretch = true, stretch
        end
        local x = (rolls() - 0.5) * size.free * 0.6
        put("FoundryKit", "Trolley", x, y + 2.4, z, 0).isCrane = true
        local ladle = put("FoundryKit", "Ladle", x, y + 0.3, z, 0)
        ladle.glows, ladle.hangs, ladle.isCrane = true, true, true
    end
    local clear = if great ~= nil then size.deep - THINGS[great].deep else size.deep
    return { size = size, clear = clear, pieces = pieces, boxes = boxes, falls = falls, light = light }
end

-- How high the crane's rails run: their undersides.
function RoomPlan.railHeight(size: Size): number
    return size.high - ROW - RAIL
end

-- Where the crane is after so many seconds: it goes along the room and back, and rests at both
-- ends.
function RoomPlan.craneAt(size: Size, seconds: number): number
    local near = -math.max(size.deep * 0.22, TILE + 4.5)
    local far = -size.deep - near
    local share = math.clamp(0.5 - 0.62 * math.cos(seconds * math.pi / 26), 0, 1)
    return near + (far - near) * share * share * (3 - 2 * share)
end

-- The nearest point on the empty floor, `margin` away from its edge: machines that leap never
-- land in the scenery.
function RoomPlan.clamp(plan: Plan, x: number, z: number, margin: number): (number, number)
    local side = math.max(plan.size.free / 2 - margin, 0)
    return math.clamp(x, -side, side), math.clamp(z, -plan.clear + margin, -margin)
end

return RoomPlan
