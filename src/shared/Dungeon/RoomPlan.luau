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
-- The metal lies this far under the floor.
local METAL_UNDER = 0.4
-- In front of a side door the strip stays free for this long.
local DOOR_FREE = 16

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

-- The big things of the foundry, and how long the place for each of them is.
local MOULDS = table.freeze({ "MouldHand", "MouldHelm", "MouldSword", "MouldShut" })
local SMALL = table.freeze({ "Ingots", "ToolRack", "SlagHeap" })
local MOULD: Block = table.freeze({ wide = 22, high = 16, deep = 12 })
local LITTLE: Block = table.freeze({ wide = 8, high = 8, deep = 8 })
local FURNACE: Block = table.freeze({ wide = 32, high = 39, deep = 10 })

-- The middles of the places for the moulds along a side wall, counted from the door behind you.
-- A door in the wall, or the furnace, keeps the middle of it (`middleTaken` long) free.
function RoomPlan.places(length: number, middleTaken: number): { number }
    local list: { number } = {}
    local half = length / 2
    local room = half - middleTaken / 2
    if middleTaken == 0 then
        -- Evenly over the whole wall, with room for a small thing between two of them.
        local count = math.floor(length / (MOULD.wide + LITTLE.wide + 2))
        for i = 1, count do
            table.insert(list, length * (i - 0.5) / count)
        end
        return list
    end
    local count = math.floor(room / (MOULD.wide + 2))
    for i = 1, count do
        table.insert(list, room * (i - 0.5) / count)
    end
    for i = 1, count do
        table.insert(list, half + middleTaken / 2 + room * (i - 0.5) / count)
    end
    return list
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
            put("DungeonKit", "Cornice", x, size.high - 2, z, wall.yaw)
        end
        for joint = 1, columns - 1 do
            local a = (joint - columns / 2) * TILE
            local isDoor = wall.hasDoor and a == 0
            local x, z = at(a, 1)
            for row = if isDoor then 3 else 1, rows do
                put("DungeonKit", "PierShaft", x, (row - 1) * ROW, z, wall.yaw)
            end
            if not isDoor then
                put("DungeonKit", "PierFoot", x, 0, z, wall.yaw)
            end
            put("DungeonKit", "PierHead", x, size.high - 4.6, z, wall.yaw)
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
                    sign * (RoomPlan.DoorWide / 2 + 1),
                    0.6,
                    RoomPlan.DoorHigh / 2 + 1,
                    2,
                    RoomPlan.DoorHigh + 2,
                    1.6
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
            put("DungeonKit", "Brace", sign * (size.wide / 2 - 2), size.high - 3, z, -90 * sign)
        end
    end

    -- The strips at the sides ---------------------------------------------------------------
    local furnace: Wall? = nil
    if isBoss and theme == "Foundry" then
        -- On the far wall, or if the way out is there on one of the sides.
        local list = walls(size, turn)
        furnace = if turn ~= 0 then list[3] else list[if rolls() < 0.5 then 2 else 4]
    end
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
        put("FoundryKit", "ChannelEnd", channelAt, 0, 0, 180)
        local spout = put("FoundryKit", "Spout", channelAt, 0, -size.deep, 0)
        spout.glows, spout.againstWall = true, true
        if isDoorSide then
            -- Two grates to walk over to the door by.
            for _, half in { -1, 1 } do
                put("FoundryKit", "Grate", channelAt, 0, middle + half * 4, 0)
            end
        end
        local hasFurnace = furnace ~= nil and furnace.x == sign * wall
        local taken = if hasFurnace then FURNACE.wide + 4 elseif isDoorSide then DOOR_FREE else 0
        local places = RoomPlan.places(size.deep, taken)
        local last = ""
        for i, place in places do
            -- (Never the same one twice in a row.)
            local name = pick(MOULDS :: any)
            while name == last do
                name = pick(MOULDS :: any)
            end
            last = name
            local mould = put("FoundryKit", name, sign * wall, 0, -place, yaw)
            mould.glows, mould.againstWall, mould.solid = name ~= "MouldShut", true, MOULD
            local after = places[i + 1]
            if after ~= nil and after - place >= MOULD.wide + LITTLE.wide and taken == 0 then
                local little = put("FoundryKit", pick(SMALL :: any), sign * wall, 0, -(place + after) / 2, yaw)
                little.againstWall, little.solid = true, LITTLE
            end
        end
        for k = 1, size.deep / TILE do
            local z = -(k - 0.5) * TILE
            put("FoundryKit", "Rail", sign * wall, RoomPlan.railHeight(size), z, yaw).againstWall = true
            if not (isDoorSide and math.abs(z - middle) < TILE) then
                put("FoundryKit", pick({ "Pipes_A", "Pipes_B" }), sign * wall, ROW * 1.35, z, yaw).againstWall = true
            end
        end
        for k = 1, size.deep / TILE - 1, 2 do
            local hook = put("FoundryKit", "ChainHook", sign * (inner + STRIP * 0.3), size.high - 3, -k * TILE, yaw)
            hook.hangs = true
        end
    end
    if furnace ~= nil then
        local piece = put("FoundryKit", "Furnace", furnace.x, 0, furnace.z, furnace.yaw)
        piece.glows, piece.againstWall, piece.solid = true, true, FURNACE
    end
    if theme == "Foundry" then
        -- The crane: its beam across the whole room, and what it carries.
        local y, z = RoomPlan.railHeight(size), RoomPlan.craneAt(size, 0)
        for i = 1, size.wide / TILE do
            put("FoundryKit", "CraneBeam", (i - 0.5) * TILE - size.wide / 2, y, z, 0).isCrane = true
        end
        local x = (rolls() - 0.5) * size.free * 0.6
        put("FoundryKit", "Trolley", x, y, z, 0).isCrane = true
        local ladle = put("FoundryKit", "Ladle", x, y - 1, z, 0)
        ladle.glows, ladle.hangs, ladle.isCrane = true, true, true
    end
    local isAhead = furnace ~= nil and furnace.alongX ~= 0
    local clear = if isAhead then size.deep - FURNACE.deep else size.deep
    return { size = size, clear = clear, pieces = pieces, boxes = boxes }
end

-- How high the crane's rails run.
function RoomPlan.railHeight(size: Size): number
    return size.high - ROW
end

-- Where the crane is after so many seconds: it goes along the room and back, and rests at both
-- ends.
function RoomPlan.craneAt(size: Size, seconds: number): number
    local near, far = -size.deep * 0.22, -size.deep * 0.78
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
