--!strict

--[[
    Two gates: out of the first and the second room of a floor lead two ways, and over each gate
    you read what waits behind it and what it is worth (docs 20-Dungeon.md). You open one, and the
    other stays shut. The third room and the boss's have one way out.
    Pure: tested in Lune. The server (DungeonService) carries it out.
]]

local Dungeon = require("./Dungeon")
local Enemies = require("../Config/Enemies")
local Inventory = require("../Inventory/Inventory")

export type WayId = "Machines" | "Swarm" | "Champion" | "Quiet"

export type Way = {
    id: WayId,
    name: string,
    -- What waits there, and what it gives, in a few words each.
    waits: string,
    gives: string,
    colorHex: string,
    -- How often it is offered, against the others.
    weight: number,
    -- The share of the health you have lost that comes back afterwards, and how many times you
    -- choose a blessing.
    rest: number,
    blessings: number,
}

local Ways = {}

-- How near you must stand to a gate to open it (studs).
Ways.Reach = 14

local list: { Way } = {
    {
        id = "Machines",
        name = "Machines",
        waits = "As many as always",
        gives = "One blessing",
        colorHex = "#E0A24A",
        weight = 4,
        rest = Dungeon.RoomRest,
        blessings = 1,
    },
    {
        id = "Swarm",
        name = "A Swarm",
        waits = "Small ones, and a great many",
        gives = "One blessing, and half your wounds mend",
        colorHex = "#D8D06A",
        weight = 3,
        rest = 0.5,
        blessings = 1,
    },
    {
        id = "Champion",
        name = "A Champion",
        waits = "Only one, and it is strong",
        gives = "Two blessings",
        colorHex = "#E0564A",
        weight = 3,
        rest = Dungeon.RoomRest,
        blessings = 2,
    },
    {
        id = "Quiet",
        name = "A Quiet Room",
        waits = "Nothing moves in there",
        gives = "Most of your wounds mend, but no blessing",
        colorHex = "#7FD8C8",
        weight = 2,
        rest = 0.7,
        blessings = 0,
    },
}
for _, way in list do
    table.freeze(way)
end
Ways.list = table.freeze(list)

local byId: { [string]: Way } = {}
for _, way in list do
    byId[way.id] = way
end

function Ways.get(id: WayId): Way
    return byId[id]
end

function Ways.isWay(id: unknown): boolean
    return type(id) == "string" and byId[id] ~= nil
end

-- Whether two ways lead out of this room.
function Ways.isFork(room: number): boolean
    return Dungeon.placeAt(room) <= Dungeon.RoomsPerFloor - 2
end

-- Which ways lead out of a room, as Dungeon.turn says them, from a roll in [0, 1). A fork has the
-- one straight on and one at a side. The last room before a boss has a side one, and so has the
-- boss's: what there is to look at in them is on the wall ahead.
function Ways.turns(room: number, heading: number, roll: number): { number }
    local side = Dungeon.turn(heading, roll, true)
    return if Ways.isFork(room) then { 0, side } else { side }
end

--[[
    What waits behind both gates: two different ones. A quiet room comes once a floor at most
    (`hadQuiet`: it has been there). `roll` gives numbers in [0, 1).
]]
function Ways.offer(hadQuiet: boolean, roll: () -> number): { WayId }
    local open: { Way } = {}
    for _, way in list do
        if way.id ~= "Quiet" or not hadQuiet then
            table.insert(open, way)
        end
    end
    local offered: { WayId } = {}
    for _ = 1, 2 do
        local all = 0
        for _, way in open do
            all += way.weight
        end
        local at = roll() * all
        local chosen = #open
        for i, way in open do
            at -= way.weight
            if at < 0 then
                chosen = i
                break
            end
        end
        table.insert(offered, (table.remove(open, chosen) :: Way).id)
    end
    return offered
end

-- A swarm's waves: how many small ones on the first floor. Each floor further down adds one.
local SWARM = { 6, 8, 9 }

-- The waves of a room behind this gate, from a roll in [0, 1).
function Ways.waves(id: WayId, room: number, roll: number): { Dungeon.Wave }
    if id == "Machines" then
        return Dungeon.waves(room, roll)
    elseif id ~= "Swarm" then
        return {}
    end
    local waves: { Dungeon.Wave } = {}
    for _, count in SWARM do
        local wave: Dungeon.Wave = {}
        for _ = 1, math.min(count + Dungeon.floorAt(room) - 1, Dungeon.MostAtOnce) do
            table.insert(wave, { type = "Scavenger" :: Enemies.EnemyTypeId, variant = "Small" :: Enemies.Variant })
        end
        table.insert(waves, wave)
    end
    return waves
end

-- What lies in a quiet room on this floor.
function Ways.found(floor: number): Inventory.Cost
    local much = math.min(floor, 3)
    return { Iron = 50 * much, Copper = 35 * much, MechanicalScrap = 35 * much, EnergyCrystal = 6 * much }
end

return table.freeze(Ways)
