--!strict

--[[
    Twists: a boss of the dungeon that you have beaten before comes back with something changed,
    another one in every run (docs 20-Dungeon.md). The first time you meet one it is as it is, so
    that you can learn it.
    Pure: tested in Lune. The server (DungeonTwists) carries them out.
]]

local Dungeon = require("./Dungeon")
local Enemies = require("../Config/Enemies")

export type TwistId = "Burning" | "Plated" | "Hasty" | "Doubled" | "Mending" | "Quaking" | "Loud" | "Bursting"

export type Twist = {
    id: TwistId,
    -- Part of the boss's name, and the line under it.
    name: string,
    words: string,
    -- Only for a boss that can slam, or that calls for help.
    needs: ("Slam" | "Calls")?,
}

local Twists = {}

-- Burning: fire where it lands or has charged. How wide a patch is and how far apart they are
-- along a charge (studs), how long they burn, how often they hurt (seconds), and how much, as
-- a share of the boss's usual blow.
Twists.Fire = table.freeze({ radius = 5, apart = 8, share = 0.55, seconds = 5, every = 0.5, damage = 0.14 })
-- Plated: the armour closes this long after the fight began or after it was open last, and opens
-- by itself after a while. What a blow does to it as long as it is closed, and what breaking it
-- does (a share of all its health).
Twists.Plate = table.freeze({ first = 8, every = 13, seconds = 12, takes = 0.25, breaks = 0.05 })
-- Mending: left alone for so many seconds, it gets this share of its health back every second.
Twists.Mend = table.freeze({ after = 7, share = 0.025 })
-- Quaking: a ring runs out from where it landed, from the edge of the slam to so many times as
-- far. It hurts (a share of the slam) who stands in it, not who jumps or dashes.
Twists.Quake = table.freeze({ after = 0.35, reach = 2.1, speed = 34, wide = 3, high = 3, damage = 0.55 })
-- Loud: it calls so many times as many.
Twists.Loud = 2
-- Bursting: what it called bursts so long after it fell, within so many studs, for this share of
-- the boss's usual blow.
Twists.Blast = table.freeze({ after = 0.9, radius = 9, damage = 0.9 })
-- Hasty and Doubled: shares of the usual.
local HASTY = { walk = 1.35, windup = 0.78, cooldown = 0.7, speed = 1.12, health = 0.78 }
local COPY = { scale = 0.6, health = 0.32, damage = 0.6, reach = 0.65 }

local list: { Twist } = {
    { id = "Burning", name = "Burning", words = "It leaves fire where it has been", needs = nil },
    { id = "Plated", name = "Plated", words = "A charged blow breaks its armour", needs = nil },
    { id = "Hasty", name = "Hasty", words = "Quicker, and not as tough", needs = nil },
    { id = "Doubled", name = "Doubled", words = "It has not come alone", needs = nil },
    { id = "Mending", name = "Mending", words = "It mends itself when you leave it alone", needs = nil },
    { id = "Quaking", name = "Quaking", words = "Jump when the floor comes for you", needs = "Slam" },
    { id = "Loud", name = "Loud", words = "It calls twice as many", needs = "Calls" },
    { id = "Bursting", name = "Bursting", words = "Keep away from what it calls once it falls", needs = "Calls" },
}
for _, twist in list do
    table.freeze(twist)
end
Twists.list = table.freeze(list)

local byId: { [string]: Twist } = {}
for _, twist in list do
    byId[twist.id] = twist
end

function Twists.get(id: TwistId): Twist
    return byId[id]
end

function Twists.isTwist(id: unknown): boolean
    return type(id) == "string" and byId[id] ~= nil
end

-- Whether this boss can have it.
function Twists.fits(id: TwistId, boss: Dungeon.Boss): boolean
    local needs = Twists.get(id).needs
    if needs == "Calls" then
        return #boss.calls > 0
    elseif needs == "Slam" then
        for _, move in boss.moves do
            if move.kind == "Slam" then
                return true
            end
        end
        return false
    end
    return true
end

--[[
    The one for this fight. `used` are those that have come in this run already: they come again
    only once all that fit have been there. `roll` is a number in [0, 1).
]]
function Twists.draw(boss: Dungeon.Boss, used: { [string]: boolean }, roll: number): TwistId?
    local fresh: { TwistId } = {}
    local all: { TwistId } = {}
    for _, twist in list do
        if Twists.fits(twist.id, boss) then
            table.insert(all, twist.id)
            if not used[twist.id] then
                table.insert(fresh, twist.id)
            end
        end
    end
    local from = if #fresh > 0 then fresh else all
    return from[math.min(math.floor(roll * #from) + 1, #from)]
end

-- "The Burning Scrap King", "The Two Burning Sentinels".
function Twists.called(id: TwistId, boss: Dungeon.Boss): string
    return (string.format(boss.twisted, Twists.get(id).name))
end

local function with(
    definition: Enemies.EnemyDefinition,
    moves: { Enemies.Special },
    change: (body: Enemies.EnemyDefinition) -> (),
    changeMove: (move: Enemies.Special) -> ()
): (Enemies.EnemyDefinition, { Enemies.Special })
    local body = table.clone(definition)
    change(body)
    local changed: { Enemies.Special } = {}
    for _, given in moves do
        local move = table.clone(given)
        changeMove(move)
        table.insert(changed, table.freeze(move))
    end
    body.special = changed[1]
    return table.freeze(body), changed
end

-- Its own numbers with this twist.
function Twists.body(
    id: TwistId,
    definition: Enemies.EnemyDefinition,
    moves: { Enemies.Special }
): (Enemies.EnemyDefinition, { Enemies.Special })
    if id ~= "Hasty" then
        return definition, moves
    end
    return with(definition, moves, function(body: Enemies.EnemyDefinition)
        body.health = math.round(body.health * HASTY.health)
        body.walkSpeed *= HASTY.walk
        body.windupSeconds *= HASTY.windup
        body.attackCooldownSeconds *= HASTY.cooldown
    end, function(move: Enemies.Special)
        move.windupSeconds *= HASTY.windup
        move.cooldownSeconds *= HASTY.cooldown
        move.speed *= HASTY.speed
    end)
end

-- The smaller one at its side (Doubled).
function Twists.copy(
    definition: Enemies.EnemyDefinition,
    moves: { Enemies.Special }
): (Enemies.EnemyDefinition, { Enemies.Special })
    return with(definition, moves, function(body: Enemies.EnemyDefinition)
        body.scale *= COPY.scale
        body.health = math.round(body.health * COPY.health)
        body.damage = math.round(body.damage * COPY.damage)
        body.attackRange *= COPY.reach
        body.xp = math.round(body.xp * COPY.health)
    end, function(move: Enemies.Special)
        move.damage = math.round(move.damage * COPY.damage)
        move.radius *= COPY.reach
        move.height *= COPY.reach
    end)
end

-- Where it burns after a move from `from` to `to`, on the ground: how far along (0 to 1) each
-- patch is, for a way of so many studs.
function Twists.fires(long: number): { number }
    local count = math.max(1, math.floor(long / Twists.Fire.apart) + 1)
    local at: { number } = {}
    for i = 1, count do
        table.insert(at, if count == 1 then 1 else (i - 1) / (count - 1))
    end
    return at
end

-- How far out the ring of a quake is after so many seconds, for a slam of this radius. nil once
-- it has run out.
function Twists.ringAt(radius: number, seconds: number): number?
    local at = radius * 0.5 + Twists.Quake.speed * seconds
    return if at <= radius * Twists.Quake.reach then at else nil
end

return table.freeze(Twists)
