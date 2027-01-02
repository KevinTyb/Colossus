--!strict

--[[
    The rules of the Buried Foundry, the dungeon under the valley (docs 20-Dungeon.md).
    Pure: tested in Lune.

    A floor is three rooms full of machines and then a room with its boss, and each floor is
    harder than the one before, without end. What counts is how many rooms you clear in one run,
    and between two equal runs the faster one (only the fighting is timed).
]]

local Enemies = require("../Config/Enemies")

-- (The last two are champions: they wait behind some of the gates.)
export type BossId = "ScrapKing" | "TwinSentinels" | "Swordswoman" | "Counter" | "Hoarder"

-- A player's best run, as saved, how many they have made, and the last day (its number,
-- ExpeditionBoard.dayAt) whose first run has paid double.
export type Best = { rooms: number, seconds: number, runs: number, day: number }
export type Result = { rooms: number, seconds: number }

-- `health` and `damage` are shares of what the same machine has in the valley.
export type Strength = { health: number, damage: number }
export type Machine = { type: Enemies.EnemyTypeId, variant: Enemies.Variant }
export type Wave = { Machine }

-- What one of them says: as you walk in for the first time, when you come back after it has
-- felled you, and once you have beaten it before; and as it falls. (Config/Voices: "[0.8]" is a
-- pause.)
export type Words = { first: string, again: string, beaten: string, last: string }

export type Mind = "Duelist" | "King" | "Glaive" | "Shield"

export type Boss = {
    id: BossId,
    name: string,
    -- Its name with a twist in it (Twists).
    twisted: string,
    -- Under the name, on the boss's bar.
    title: string,
    -- What it is built from, how big, and how many of them there are.
    body: Enemies.EnemyTypeId,
    -- It has a body and a mind of its own instead (nil: it is a machine like the others, bigger):
    -- the swordswoman (Boss/Duelist), or the big ones (Boss/Brute with Config/KingFight or
    -- PairFight). One for each of its bodies, and from the first again if there are more.
    minds: { Mind }?,
    scale: number,
    count: number,
    -- On the first floor (Dungeon.strength adds to it further down).
    health: number,
    damage: number,
    walkSpeed: number,
    attackRange: number,
    windupSeconds: number,
    xp: number,
    -- Its strong moves: it picks another one each time.
    moves: { Enemies.Special },
    -- It calls small machines when this share of its health is left, so many each time.
    calls: { number },
    callCount: number,
    -- nil: it can't speak.
    words: Words?,
}

local Dungeon = {}

Dungeon.Name = "The Buried Foundry"
Dungeon.RoomsPerFloor = 4
-- Set on a player for as long as their run lasts: the room they are in. No health comes back by
-- itself in there.
Dungeon.Attribute = "Dungeon"
-- The share of the health you have lost that comes back when a room is cleared, and after a boss.
Dungeon.RoomRest, Dungeon.BossRest = 0.2, 0.5
-- How near you must stand to the stone in the Camp, and to the light after a boss (studs).
Dungeon.DoorReach, Dungeon.LightReach = 12, 14
-- No more machines than this at once.
Dungeon.MostAtOnce = 10

-- Nobody is too low in level to go down, but without the Restorer's Blade (this tier) there is
-- nothing you could do down there.
Dungeon.NeedsTier = 2

local FIRST_LEVEL, LEVELS_PER_FLOOR = 8, 2
-- The first floor's strength, what each further one adds, and where it stops.
local FIRST: Strength = { health = 1.5, damage = 1.15 }
local HEALTH_STEP, DAMAGE_STEP = 0.4, 0.2
local MOST_HEALTH, MOST_DAMAGE = 12, 4

local function machines(kind: Enemies.EnemyTypeId, variant: Enemies.Variant, count: number): Wave
    local list: Wave = {}
    for _ = 1, count do
        table.insert(list, { type = kind, variant = variant })
    end
    return list
end

local function wave(...: Wave): Wave
    local all: Wave = {}
    for _, part in { ... } do
        for _, machine in part do
            table.insert(all, machine)
        end
    end
    return table.freeze(all)
end

-- What can wait in the first, second and third room of a floor: one of these, wave after wave.
local rooms: { { { Wave } } } = {
    {
        { wave(machines("Scavenger", "Small", 6)), wave(machines("Scavenger", "Normal", 4)) },
        {
            wave(machines("Scavenger", "Normal", 3)),
            wave(machines("Scavenger", "Small", 5), machines("Scavenger", "Normal", 1)),
        },
    },
    {
        {
            wave(machines("Scavenger", "Normal", 4)),
            wave(machines("Sentinel", "Normal", 1), machines("Scavenger", "Small", 4)),
        },
        {
            wave(machines("Sentinel", "Small", 2)),
            wave(machines("Scavenger", "Large", 1), machines("Scavenger", "Small", 5)),
        },
    },
    {
        {
            wave(machines("Sentinel", "Normal", 2)),
            wave(machines("Scavenger", "Small", 7)),
            wave(machines("Sentinel", "Large", 1), machines("Scavenger", "Normal", 2)),
        },
        {
            wave(machines("Scavenger", "Large", 2)),
            wave(machines("Sentinel", "Small", 2), machines("Scavenger", "Normal", 2)),
            wave(machines("Sentinel", "Normal", 2), machines("Scavenger", "Small", 3)),
        },
    },
}

local function move(special: Enemies.Special): Enemies.Special
    return table.freeze(special)
end

-- (The attacks of one with a mind of its own are in a table of their own: Config/KingFight,
-- PairFight and DuelFight. Its moves here say how hard and how far the strongest go, for its twists.)
local bosses: { Boss } = {
    table.freeze({
        id = "ScrapKing" :: BossId,
        name = "The Scrap King",
        twisted = "The %s Scrap King",
        title = "It wears whatever it has beaten",
        body = "Scavenger" :: Enemies.EnemyTypeId,
        minds = table.freeze({ "King" :: Mind }),
        scale = 3.2,
        count = 1,
        health = 2200,
        damage = 24,
        walkSpeed = 13,
        attackRange = 15,
        windupSeconds = 0.75,
        xp = 200,
        moves = table.freeze({
            move({
                kind = "Charge",
                minRange = 16,
                maxRange = 90,
                windupSeconds = 1,
                activeSeconds = 0.9,
                cooldownSeconds = 4,
                damage = 32,
                radius = 5,
                speed = 67,
                height = 0,
            }),
            move({
                kind = "Slam",
                minRange = 0,
                maxRange = 60,
                windupSeconds = 0.9,
                activeSeconds = 1,
                cooldownSeconds = 4.5,
                damage = 40,
                radius = 18,
                speed = 0,
                height = 20,
            }),
        }),
        calls = table.freeze({ 0.7, 0.35 }),
        callCount = 4,
    }),
    table.freeze({
        id = "TwinSentinels" :: BossId,
        name = "The Two Sentinels",
        twisted = "The Two %s Sentinels",
        title = "Cast together, and never parted",
        body = "Sentinel" :: Enemies.EnemyTypeId,
        minds = table.freeze({ "Glaive" :: Mind, "Shield" :: Mind }),
        scale = 2,
        count = 2,
        health = 1000,
        damage = 28,
        walkSpeed = 12,
        attackRange = 18,
        windupSeconds = 1,
        xp = 120,
        moves = table.freeze({
            move({
                kind = "Slam",
                minRange = 0,
                maxRange = 70,
                windupSeconds = 0.8,
                activeSeconds = 0.9,
                cooldownSeconds = 7,
                damage = 38,
                radius = 14,
                speed = 0,
                height = 17,
            }),
            move({
                kind = "Charge",
                minRange = 16,
                maxRange = 90,
                windupSeconds = 0.95,
                activeSeconds = 0.85,
                cooldownSeconds = 6,
                damage = 30,
                radius = 4,
                speed = 61,
                height = 0,
            }),
        }),
        calls = table.freeze({}),
        callCount = 0,
    }),
    table.freeze({
        id = "Swordswoman" :: BossId,
        name = "The Unfinished Daughter",
        twisted = "The %s Daughter",
        title = "They put down their tools, and she got up",
        body = "Sentinel" :: Enemies.EnemyTypeId,
        minds = table.freeze({ "Duelist" :: Mind }),
        scale = 1.7,
        count = 1,
        health = 1950,
        damage = 20,
        walkSpeed = 13,
        attackRange = 14,
        windupSeconds = 0.7,
        xp = 300,
        moves = table.freeze({
            move({
                kind = "Slam",
                minRange = 0,
                maxRange = 90,
                windupSeconds = 0.8,
                activeSeconds = 0.5,
                cooldownSeconds = 10,
                damage = 40,
                radius = 14,
                speed = 0,
                height = 24,
            }),
            move({
                kind = "Charge",
                minRange = 15,
                maxRange = 62,
                windupSeconds = 0.8,
                activeSeconds = 0.26,
                cooldownSeconds = 4.5,
                damage = 32,
                radius = 3,
                speed = 90,
                height = 0,
            }),
        }),
        calls = table.freeze({}),
        callCount = 0,
        words = table.freeze({
            first = "You are not one of them. [0.8] They said they would come back and finish me.",
            again = "Back already? [0.7] Stand where you stood before.",
            beaten = "You again. [0.7] I kept your place.",
            last = "There. [1.1] Finished.",
        }),
    }),
}

Dungeon.bosses = table.freeze(bosses)

-- Champions: machines like the others, bigger, each with a twist. They have a room to themselves.
local champions: { Boss } = {
    table.freeze({
        id = "Counter" :: BossId,
        name = "The Counter",
        twisted = "The %s Counter",
        title = "It counts them every night, and some are missing",
        body = "Sentinel" :: Enemies.EnemyTypeId,
        minds = nil,
        scale = 1.45,
        count = 1,
        health = 1000,
        damage = 26,
        walkSpeed = 12,
        attackRange = 14,
        windupSeconds = 0.85,
        xp = 160,
        moves = table.freeze({
            move({
                kind = "Slam",
                minRange = 0,
                maxRange = 60,
                windupSeconds = 0.8,
                activeSeconds = 0.9,
                cooldownSeconds = 6,
                damage = 34,
                radius = 12,
                speed = 0,
                height = 15,
            }),
            move({
                kind = "Charge",
                minRange = 14,
                maxRange = 60,
                windupSeconds = 0.9,
                activeSeconds = 0.7,
                cooldownSeconds = 5,
                damage = 28,
                radius = 3.5,
                speed = 58,
                height = 0,
            }),
        }),
        calls = table.freeze({}),
        callCount = 0,
        words = nil,
    }),
    table.freeze({
        id = "Hoarder" :: BossId,
        name = "The Hoarder",
        twisted = "The %s Hoarder",
        title = "Nobody ever told it that this is enough",
        body = "Scavenger" :: Enemies.EnemyTypeId,
        minds = nil,
        scale = 2.1,
        count = 1,
        health = 1000,
        damage = 22,
        walkSpeed = 14,
        attackRange = 11,
        windupSeconds = 0.7,
        xp = 160,
        moves = table.freeze({
            move({
                kind = "Charge",
                minRange = 14,
                maxRange = 60,
                windupSeconds = 0.85,
                activeSeconds = 0.75,
                cooldownSeconds = 4,
                damage = 28,
                radius = 4,
                speed = 62,
                height = 0,
            }),
            move({
                kind = "Slam",
                minRange = 0,
                maxRange = 50,
                windupSeconds = 0.85,
                activeSeconds = 0.9,
                cooldownSeconds = 5,
                damage = 32,
                radius = 13,
                speed = 0,
                height = 15,
            }),
        }),
        calls = table.freeze({ 0.5 }),
        callCount = 3,
        words = nil,
    }),
}
Dungeon.champions = table.freeze(champions)

-- One of them, from a roll in [0, 1).
function Dungeon.champion(roll: number): Boss
    return champions[math.min(math.floor(roll * #champions) + 1, #champions)]
end

-- What the day's first run pays, against the usual.
Dungeon.DoublePay = 2

-- Whether this day's double pay is still to be had.
function Dungeon.paysDouble(best: Best, day: number): boolean
    return best.day ~= day
end

-- The mind of a boss's body, the first, the second and so on (nil: it has none of its own).
function Dungeon.mindOf(boss: Boss, index: number): Mind?
    local minds = boss.minds
    return if minds ~= nil then minds[(index - 1) % #minds + 1] else nil
end

-- Rooms are counted from 1 for the whole run. Which floor one is on:
function Dungeon.floorAt(room: number): number
    return (room - 1) // Dungeon.RoomsPerFloor + 1
end

-- And which room of that floor it is (from 1).
function Dungeon.placeAt(room: number): number
    return (room - 1) % Dungeon.RoomsPerFloor + 1
end

function Dungeon.isBossRoom(room: number): boolean
    return Dungeon.placeAt(room) == Dungeon.RoomsPerFloor
end

function Dungeon.levelAt(floor: number): number
    return FIRST_LEVEL + LEVELS_PER_FLOOR * (floor - 1)
end

function Dungeon.strength(floor: number): Strength
    local further = floor - 1
    return {
        health = math.min(FIRST.health * (1 + HEALTH_STEP * further), MOST_HEALTH),
        damage = math.min(FIRST.damage * (1 + DAMAGE_STEP * further), MOST_DAMAGE),
    }
end

function Dungeon.bossOf(floor: number): Boss
    return bosses[(floor - 1) % #bosses + 1]
end

-- What this boss says to somebody whose best run cleared `best` rooms, as they walk into `room`.
function Dungeon.greeting(boss: Boss, room: number, best: number): string?
    local words = boss.words
    if words == nil then
        return nil
    end
    local met = (table.find(bosses, boss) or 1) * Dungeon.RoomsPerFloor
    if room > met or best >= met then
        return words.beaten
    end
    return if best >= met - 1 then words.again else words.first
end

-- The waves of a room, from a roll in [0, 1). Each floor further down adds a Scavenger to every
-- wave. A boss room has none.
function Dungeon.waves(room: number, roll: number): { Wave }
    if Dungeon.isBossRoom(room) then
        return {}
    end
    local choices = rooms[Dungeon.placeAt(room)]
    local chosen = choices[math.min(math.floor(roll * #choices) + 1, #choices)]
    local list: { Wave } = {}
    for _, given in chosen do
        local all = table.clone(given)
        for _ = 2, Dungeon.floorAt(room) do
            if #all < Dungeon.MostAtOnce then
                table.insert(all, { type = "Scavenger" :: Enemies.EnemyTypeId, variant = "Normal" :: Enemies.Variant })
            end
        end
        table.insert(list, all)
    end
    return list
end

-- They come for you from anywhere in the room, and never give up.
local function restless(definition: Enemies.EnemyDefinition)
    definition.detectRange = 400
    definition.leashRange = 1000
end

-- A machine's numbers on this floor.
function Dungeon.machine(machine: Machine, floor: number): Enemies.EnemyDefinition
    local strength = Dungeon.strength(floor)
    local definition = table.clone(Enemies.resolve(machine.type, machine.variant))
    definition.level = Dungeon.levelAt(floor) + Enemies.variants[machine.variant].levelOffset
    definition.health = math.round(definition.health * strength.health)
    definition.damage = math.round(definition.damage * strength.damage)
    restless(definition)
    local special = definition.special
    if special ~= nil then
        local harder = table.clone(special)
        harder.damage = math.round(special.damage * strength.damage)
        definition.special = table.freeze(harder)
    end
    return table.freeze(definition)
end

-- A boss's numbers on this floor, and its moves.
function Dungeon.bossBody(boss: Boss, floor: number): (Enemies.EnemyDefinition, { Enemies.Special })
    local first, strength = Dungeon.strength(1), Dungeon.strength(floor)
    local health, damage = strength.health / first.health, strength.damage / first.damage
    local moves: { Enemies.Special } = {}
    for _, given in boss.moves do
        local harder = table.clone(given)
        harder.damage = math.round(given.damage * damage)
        table.insert(moves, table.freeze(harder))
    end
    local definition = table.clone(Enemies.get(boss.body))
    definition.displayName = boss.name
    definition.level = Dungeon.levelAt(floor) + 2
    definition.health = math.round(boss.health * health)
    definition.damage = math.round(boss.damage * damage)
    definition.xp = boss.xp
    definition.walkSpeed = boss.walkSpeed
    definition.attackRange = boss.attackRange
    definition.windupSeconds = boss.windupSeconds
    definition.scale = boss.scale
    definition.variant = "Large"
    definition.special = moves[1]
    restless(definition)
    return table.freeze(definition), moves
end

-- Which way the path goes out of a room: -1 left, 0 straight on, 1 right, from a roll in
-- [0, 1). `heading` is how it has turned so far (-1, 0 or 1): it never turns back on itself, so
-- no two rooms of a floor can meet. Where the largest piece of scenery stands straight ahead, as
-- in a boss's room, it has to turn (`mustTurn`). Which rooms those are: Ways.turns.
function Dungeon.turn(heading: number, roll: number, mustTurn: boolean): number
    if mustTurn then
        return if heading ~= 0 then -heading elseif roll < 0.5 then -1 else 1
    end
    local least, most = math.max(-1 - heading, -1), math.min(1 - heading, 1)
    return math.min(least + math.floor(roll * (most - least + 1)), most)
end

-- Your health after a rest that gives back this share of what you have lost.
function Dungeon.rested(health: number, max: number, share: number): number
    return math.min(max, health + (max - health) * share)
end

function Dungeon.isBetter(result: Result, best: Best): boolean
    if result.rooms ~= best.rooms then
        return result.rooms > best.rooms
    end
    return result.rooms > 0 and result.seconds < best.seconds
end

function Dungeon.new(): Best
    return { rooms = 0, seconds = 0, runs = 0, day = 0 }
end

-- Writes down how far a run has come. True if it is their best.
function Dungeon.record(best: Best, result: Result): boolean
    local isBest = Dungeon.isBetter(result, best)
    if isBest then
        best.rooms, best.seconds = result.rooms, math.floor(result.seconds)
    end
    return isBest
end

-- "7:42", or "1:02:09" for a very long run.
function Dungeon.time(seconds: number): string
    local whole = math.max(0, math.floor(seconds))
    local hours, minutes = whole // 3600, whole // 60 % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, whole % 60)
    end
    return string.format("%d:%02d", minutes, whole % 60)
end

-- "1 room", "12 rooms".
function Dungeon.count(count: number): string
    return if count == 1 then "1 room" else `{count} rooms`
end

local function whole(value: unknown): number
    if type(value) ~= "number" or value ~= value or value < 0 or value > 1e9 then
        return 0
    end
    return math.floor(value)
end

-- What a save holds, cleaned.
function Dungeon.sanitize(raw: unknown): Best
    if type(raw) ~= "table" then
        return Dungeon.new()
    end
    local source = raw :: { [string]: unknown }
    return {
        rooms = whole(source.rooms),
        seconds = whole(source.seconds),
        runs = whole(source.runs),
        day = whole(source.day),
    }
end

return Dungeon
