--!strict

--[[
    Where everything in a room of the dungeon stands (server World/DungeonBuild puts it there).
    Pure: tested in Lune.

    Every measure is from the room's entry: the middle of its doorway on the floor, X to the
    right and -Z into the room, as you come in. The walls are a grid of pieces, 16 wide and 13
    high. The middle of the room is always empty, so that the bosses and you have room to move:
    all the scenery stands in the two strips beside it, against the side walls.
]]

export type Kit = "DungeonKit" | "FoundryKit"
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
    -- Set against a wall by its back: its origin is this far out plus half its own depth.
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
export type BoxKind = "Wall" | "Floor" | "Trim" | "Metal"
export type Box = {
    kind: BoxKind,
    x: number,
    y: number,
    z: number,
    wide: number,
    high: number,
    deep: number,
}

-- `clear`: from the door behind you this far in, the middle of the room is empty.
export type Plan = { size: Size, clear: number, pieces: { Piece }, boxes: { Box } }

local RoomPlan = {}

-- The grid of the walls and floors.
local TILE, ROW = 16, 13
RoomPlan.Tile, RoomPlan.Row = TILE, ROW
-- The strip beside the empty middle, and the channel at its inner edge.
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

-- Behind you, left, ahead, right.
local function walls(size: Size, turn: number): { Wall }
    local half, middle = size.wide / 2, -size.deep / 2
    return {
        { x = 0, z = 0, alongX = -1, alongZ = 0, yaw = 180, length = size.wide, hasDoor = true },
        { x = -half, z = middle, alongX = 0, alongZ = -1, yaw = 90, length = size.deep, hasDoor = turn == -1 },
        { x = 0, z = -size.deep, alongX = 1, alongZ = 0, yaw = 0, length = size.wide, hasDoor = turn == 0 },
        { x = half, z = middle, alongX = 0, alongZ = 1, yaw = -90, length = size.deep, hasDoor = turn == 1 },
    }
end

--[[
    The things on the foundry's floor, as large as they were made. The pillars of the side walls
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
}) :: any
local MOULDS = table.freeze({ "MouldHand", "MouldHelm", "MouldSword", "MouldShut" })
local NARROW = table.freeze({ "MouldHand", "MouldHelm", "MouldShut" })
local HEAPS = table.freeze({ "Ingots", "SlagHeap" })
-- From a corner to the middle of the place in it.
local CORNER = 7.15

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
    The whole room. `turn` is where its way out lies: -1 left, 0 straight on, 1 right. `rolls`
    gives numbers in [0, 1) for what differs from room to room.
]]
function RoomPlan.make(isBoss: boolean, turn: number, theme: Theme, rolls: () -> number): Plan
    local size = RoomPlan.size(isBoss)
    local thick = RoomPlan.Thick
    local pieces: { Piece } = {}
    local boxes: { Box } = {}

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
    for _, wall in walls(size, turn) do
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
    box("Wall", 0, size.high + thick / 2, middle, size.wide + thick * 2, thick, size.deep + thick * 2)
    for k = 1, size.deep / TILE do
        local z = -(k - 0.5) * TILE
        for i = 1, size.wide / TILE do
            local x = (i - 0.5) * TILE - size.wide / 2
            if math.abs(x) < size.free / 2 then
                put("DungeonKit", look("Floor"), x, 0, z, 90 * math.floor(rolls() * 4))
            end
            put("DungeonKit", "Ceiling", x, size.high, z, 0)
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
    -- A boss's room has the furnace on the wall across from you, unless the way out is there.
    local hasFurnace = isBoss and theme == "Foundry" and turn ~= 0
    for _, sign in { -1, 1 } do
        local isDoorSide = turn == sign
        local inner, wall = size.free / 2, size.wide / 2
        local channelAt = sign * (inner + CHANNEL / 2)
        local side = STRIP - CHANNEL
        local sideAt = sign * (inner + CHANNEL + side / 2)
        local yaw = -90 * sign
        -- The metal (or the water) runs along the inner edge, and paving lies behind it.
        box("Metal", channelAt, -METAL_UNDER - 0.5, middle, CHANNEL, 1, size.deep)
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
    if hasFurnace then
        local piece = put("FoundryKit", "Furnace", 0, 0, -size.deep, 0)
        piece.glows, piece.againstWall, piece.solid = true, true, THINGS.Furnace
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
    local clear = if hasFurnace then size.deep - THINGS.Furnace.deep else size.deep
    return { size = size, clear = clear, pieces = pieces, boxes = boxes }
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
