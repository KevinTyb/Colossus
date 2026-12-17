--!strict

--[[
    Enemy types (GDD v2, "Combat and enemies"). Every enemy runs the same brain
    (Combat/EnemyBrain); these numbers are all that make them different.
    Provisional until playtests.
]]

local Items = require("./Items")

export type EnemyTypeId = "Scavenger" | "Sentinel"

export type Drop = {
    item: Items.ItemId,
    min: number,
    max: number,
    -- 0 to 1: the chance this drop happens at all.
    chance: number,
}

export type EnemyDefinition = {
    id: EnemyTypeId,
    displayName: string,
    health: number,
    damage: number,
    xp: number,
    walkSpeed: number,
    -- Starts chasing a player this close.
    detectRange: number,
    -- Starts a wind-up when the target is this close.
    attackRange: number,
    -- The wind-up is the telegraph: players who step out of reach before it ends are missed.
    windupSeconds: number,
    attackCooldownSeconds: number,
    -- Gives up and walks home when this far from its spawn point.
    leashRange: number,
    respawnSeconds: number,
    drops: { Drop },
}

local function define(definition: EnemyDefinition): EnemyDefinition
    for _, drop in definition.drops do
        table.freeze(drop)
    end
    table.freeze(definition.drops)
    return table.freeze(definition)
end

local definitions: { [EnemyTypeId]: EnemyDefinition } = {
    Scavenger = define({
        id = "Scavenger",
        displayName = "Scavenger",
        health = 45,
        damage = 8,
        xp = 20,
        walkSpeed = 14,
        detectRange = 32,
        attackRange = 6,
        windupSeconds = 0.6,
        attackCooldownSeconds = 1.6,
        leashRange = 70,
        respawnSeconds = 30,
        drops = {
            { item = "MechanicalScrap", min = 2, max = 4, chance = 1 },
            { item = "Copper", min = 1, max = 2, chance = 0.3 },
        },
    }),
    Sentinel = define({
        id = "Sentinel",
        displayName = "Sentinel",
        health = 120,
        damage = 15,
        xp = 60,
        walkSpeed = 10,
        detectRange = 40,
        attackRange = 9,
        windupSeconds = 1.1,
        attackCooldownSeconds = 2.4,
        leashRange = 80,
        respawnSeconds = 45,
        drops = {
            { item = "CircuitFragment", min = 1, max = 2, chance = 1 },
            { item = "MechanicalScrap", min = 2, max = 3, chance = 0.5 },
        },
    }),
}
table.freeze(definitions)

local Enemies = {}

Enemies.definitions = definitions

function Enemies.isEnemyTypeId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: EnemyTypeId] ~= nil
end

function Enemies.get(id: EnemyTypeId): EnemyDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown enemy type: {id}`, 2)
    end
    return definition
end

return table.freeze(Enemies)
