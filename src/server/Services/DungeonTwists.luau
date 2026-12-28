--!strict

--[[
    Carries out the twist of a boss in the dungeon (rules: Shared/Dungeon/Twists): fire on the
    floor, armour that closes, a ring that runs out from a slam. A fight has one of these
    (DungeonService), which looks after it until it is over. What it hurts, it hurts like any
    blow: a dash goes through it, and the blessings see it first.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Enemies = require(Shared.Config.Enemies)
local Remotes = require(Shared.Net.Remotes)
local Twists = require(Shared.Dungeon.Twists)

local Downed = require(script.Parent.Downed)
local DungeonPowers = require(script.Parent.DungeonPowers)
local EnemyService = require(script.Parent.EnemyService)
local Net = require(script.Parent.Net)
local PlayerHealth = require(script.Parent.PlayerHealth)

local TICK = 0.1
-- Fire and the ring reach this high over the floor; a blast a little higher.
local FIRE_HIGH, BLAST_HIGH = 5, 10

type Fire = { at: Vector3, radius: number, ends: number }
type Ring = { at: Vector3, radius: number, began: number, damage: number, hit: { [Player]: boolean } }
type Plate = { isClosed: boolean, changesAt: number }

export type Fight = {
    -- Everybody in this fight.
    players: () -> { Player },
    id: Twists.TwistId,
    -- The boss's usual blow.
    damage: number,
    bodies: { EnemyService.Enemy },
    fires: { Fire },
    -- When fire can hurt each of them again.
    burnsNext: { [Player]: number },
    rings: { Ring },
    plates: { [EnemyService.Enemy]: Plate },
    lastHurt: { [EnemyService.Enemy]: number },
    isOver: boolean,
}

local DungeonTwists = {}

local function show(fight: Fight, what: string, ...: any)
    for _, player in fight.players() do
        if player.Parent ~= nil then
            Net.event(Remotes.Dungeon):FireClient(player, "Twist", what, ...)
        end
    end
end

-- Where their feet are, if they are on them.
local function feetOf(player: Player): Vector3?
    local root = Downed.standingRoot(player)
    return if root ~= nil then root.Position - Vector3.yAxis * 3 else nil
end

local function flat(offset: Vector3): number
    return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

-- False if they dashed through it, or are down already.
local function hurt(player: Player, amount: number): boolean
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if character == nil or humanoid == nil or humanoid.Health <= 0 then
        return false
    end
    local guard = character:GetAttribute("GuardUntil")
    if type(guard) == "number" and os.clock() < guard then
        return false
    end
    local left = DungeonPowers.hurts(player, nil, amount)
    if left > 0 then
        PlayerHealth.hurt(humanoid, left)
        character:SetAttribute("LastHitAt", os.clock())
    end
    return true
end

local function light(fight: Fight, spots: { Vector3 }, radius: number)
    for _, at in spots do
        table.insert(fight.fires, { at = at, radius = radius, ends = os.clock() + Twists.Fire.seconds })
    end
    show(fight, "Fire", spots, radius, Twists.Fire.seconds)
end

local function burn(fight: Fight, now: number)
    for i = #fight.fires, 1, -1 do
        if now > fight.fires[i].ends then
            table.remove(fight.fires, i)
        end
    end
    for _, player in fight.players() do
        local feet = feetOf(player)
        if feet == nil or now < (fight.burnsNext[player] or 0) then
            continue
        end
        for _, fire in fight.fires do
            local offset = feet - fire.at
            if flat(offset) <= fire.radius and math.abs(offset.Y) < FIRE_HIGH then
                fight.burnsNext[player] = now + Twists.Fire.every
                hurt(player, fight.damage * Twists.Fire.damage)
                break
            end
        end
    end
end

local function runRings(fight: Fight, now: number)
    for i = #fight.rings, 1, -1 do
        local ring = fight.rings[i]
        local since = now - ring.began
        local out = if since >= 0 then Twists.ringAt(ring.radius, since) else 0
        if out == nil then
            table.remove(fight.rings, i)
        elseif since >= 0 then
            for _, player in fight.players() do
                local feet = feetOf(player)
                if feet == nil or ring.hit[player] then
                    continue
                end
                local offset = feet - ring.at
                -- (It moves on between two looks.)
                local behind = out - flat(offset)
                local isThere = behind >= -Twists.Quake.wide / 2
                    and behind <= Twists.Quake.wide / 2 + Twists.Quake.speed * TICK
                if isThere and math.abs(offset.Y) < Twists.Quake.high then
                    ring.hit[player] = hurt(player, ring.damage)
                end
            end
        end
    end
end

local function close(fight: Fight, enemy: EnemyService.Enemy, plate: Plate, isClosed: boolean, now: number)
    plate.isClosed = isClosed
    plate.changesAt = now + (if isClosed then Twists.Plate.seconds else Twists.Plate.every)
    show(fight, "Plates", enemy.model, isClosed)
end

-- Begins with the fight. `bodies` are filled in once they are there (DungeonTwists.has).
function DungeonTwists.begin(players: () -> { Player }, id: Twists.TwistId, damage: number): Fight
    return {
        players = players,
        id = id,
        damage = damage,
        bodies = {},
        fires = {},
        burnsNext = {},
        rings = {},
        plates = {},
        lastHurt = {},
        isOver = false,
    }
end

function DungeonTwists.has(fight: Fight, bodies: { EnemyService.Enemy })
    local now = os.clock()
    fight.bodies = bodies
    for _, enemy in bodies do
        fight.lastHurt[enemy] = now
        if fight.id == "Plated" then
            fight.plates[enemy] = { isClosed = false, changesAt = now + Twists.Plate.first }
        end
    end
    task.spawn(function()
        while not fight.isOver do
            local at = os.clock()
            burn(fight, at)
            runRings(fight, at)
            for _, enemy in fight.bodies do
                if enemy.health <= 0 then
                    continue
                end
                local plate: Plate? = fight.plates[enemy]
                if plate ~= nil and at >= plate.changesAt then
                    close(fight, enemy, plate, not plate.isClosed, at)
                end
                local isAlone = at - (fight.lastHurt[enemy] or at) >= Twists.Mend.after
                if fight.id == "Mending" and isAlone and enemy.health < enemy.definition.health then
                    EnemyService.mend(enemy, enemy.definition.health * Twists.Mend.share * TICK)
                end
            end
            task.wait(TICK)
        end
    end)
end

-- What is left of a blow on one of its bodies.
function DungeonTwists.takes(fight: Fight, enemy: EnemyService.Enemy, amount: number): number
    fight.lastHurt[enemy] = os.clock()
    local plate: Plate? = fight.plates[enemy]
    return if plate ~= nil and plate.isClosed then math.max(1, math.round(amount * Twists.Plate.takes)) else amount
end

-- A charged blow of this player's has landed on it: armour that is closed breaks.
function DungeonTwists.struckHard(fight: Fight, enemy: EnemyService.Enemy, player: Player)
    local plate: Plate? = fight.plates[enemy]
    if plate ~= nil and plate.isClosed and enemy.health > 0 then
        close(fight, enemy, plate, false, os.clock())
        show(fight, "Breaks", enemy.root.Position, enemy.definition.scale)
        EnemyService.damage(enemy, player, math.round(enemy.definition.health * Twists.Plate.breaks))
    end
end

-- It has charged from here to there, or landed there.
function DungeonTwists.moved(fight: Fight, special: Enemies.Special, from: Vector3, to: Vector3)
    if fight.isOver then
        return
    end
    if fight.id == "Burning" then
        if special.kind == "Slam" then
            light(fight, { to }, special.radius * Twists.Fire.share)
            return
        end
        local spots: { Vector3 } = {}
        for _, along in Twists.fires((to - from).Magnitude) do
            table.insert(spots, from:Lerp(to, along))
        end
        light(fight, spots, Twists.Fire.radius)
    elseif fight.id == "Quaking" and special.kind == "Slam" then
        table.insert(fight.rings, {
            at = to,
            radius = special.radius,
            began = os.clock() + Twists.Quake.after,
            damage = special.damage * Twists.Quake.damage,
            hit = {},
        })
        show(fight, "Quake", to, special.radius)
    end
end

-- One of those it called has fallen here.
function DungeonTwists.helperFell(fight: Fight, at: Vector3)
    if fight.id ~= "Bursting" or fight.isOver then
        return
    end
    local blast = Twists.Blast
    show(fight, "Fuse", at, blast.after, blast.radius)
    task.delay(blast.after, function()
        if fight.isOver then
            return
        end
        show(fight, "Blast", at, blast.radius)
        for _, player in fight.players() do
            local feet = feetOf(player)
            if feet ~= nil and flat(feet - at) <= blast.radius and math.abs(feet.Y - at.Y) < BLAST_HIGH then
                hurt(player, fight.damage * blast.damage)
            end
        end
    end)
end

function DungeonTwists.stop(fight: Fight)
    fight.isOver = true
end

return DungeonTwists
