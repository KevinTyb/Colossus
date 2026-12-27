--!strict

--[[
    Enemy types (GDD v2, "Combat and enemies"). Every enemy runs the same brain
    (Combat/EnemyBrain); these numbers are all that make them different.
    Provisional until playtests.
]]

local Items = require("./Items")

export type EnemyTypeId = "Scavenger" | "Sentinel"
-- Enemies come in three sizes. Bigger ones hit harder, take longer and give more XP.
export type Variant = "Small" | "Normal" | "Large"

export type VariantDefinition = {
    id: Variant,
    -- Shown before the enemy's name ("" for Normal).
    prefix: string,
    -- Added to the type's level, shown above the enemy's head.
    levelOffset: number,
    scale: number,
    health: number,
    damage: number,
    xp: number,
    speed: number,
}

export type Drop = {
    item: Items.ItemId,
    min: number,
    max: number,
    -- 0 to 1: the chance this drop happens at all.
    chance: number,
}

-- A second attack. Scavengers charge: they crouch, then dash in a straight line and
-- hurt anyone they run into. Sentinels slam: they leap at where the player stands and
-- land with a shockwave that hurts everyone nearby, most at the centre.
export type SpecialKind = "Charge" | "Slam"

export type Special = {
    kind: SpecialKind,
    -- Used only when the target is between these distances.
    minRange: number,
    maxRange: number,
    -- The telegraph before it goes.
    windupSeconds: number,
    -- How long the dash or the leap lasts.
    activeSeconds: number,
    cooldownSeconds: number,
    damage: number,
    -- Charge: how close counts as running into someone. Slam: the shockwave's reach.
    radius: number,
    -- Charge speed in studs a second (0 for a slam).
    speed: number,
    -- How high a slam leaps (0 for a charge).
    height: number,
}

export type EnemyDefinition = {
    id: EnemyTypeId,
    displayName: string,
    -- Shown above its head so players can judge a fight. Compared with the player's level.
    level: number,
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
    -- When idle it strolls to random spots this close to its spawn point,
    -- pausing between minPause and maxPause seconds at each.
    wanderRadius: number,
    wanderMinPause: number,
    wanderMaxPause: number,
    respawnSeconds: number,
    -- Model size multiplier: 1 for a type's base definition, set by `resolve` for variants.
    scale: number,
    variant: Variant,
    drops: { Drop },
    special: Special?,
}

local function define(definition: EnemyDefinition): EnemyDefinition
    if definition.special ~= nil then
        table.freeze(definition.special)
    end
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
        level = 3,
        health = 60,
        damage = 12,
        xp = 20,
        walkSpeed = 14,
        detectRange = 32,
        attackRange = 6,
        windupSeconds = 0.6,
        attackCooldownSeconds = 1.6,
        leashRange = 70,
        wanderRadius = 22,
        wanderMinPause = 2,
        wanderMaxPause = 6,
        respawnSeconds = 30,
        scale = 1,
        variant = "Normal",
        drops = {
            { item = "MechanicalScrap", min = 2, max = 4, chance = 1 },
            { item = "Copper", min = 1, max = 2, chance = 0.3 },
        },
        special = {
            kind = "Charge",
            minRange = 9,
            maxRange = 24,
            windupSeconds = 0.8,
            activeSeconds = 0.5,
            cooldownSeconds = 6,
            damage = 16,
            radius = 4,
            speed = 55,
            height = 0,
        },
    }),
    Sentinel = define({
        id = "Sentinel",
        displayName = "Sentinel",
        level = 5,
        health = 160,
        damage = 22,
        xp = 60,
        walkSpeed = 10,
        detectRange = 40,
        attackRange = 9,
        windupSeconds = 1.1,
        attackCooldownSeconds = 2.4,
        leashRange = 80,
        wanderRadius = 16,
        wanderMinPause = 3,
        wanderMaxPause = 8,
        respawnSeconds = 45,
        scale = 1,
        variant = "Normal",
        drops = {
            { item = "CircuitFragment", min = 1, max = 2, chance = 1 },
            { item = "MechanicalScrap", min = 2, max = 3, chance = 0.5 },
        },
        special = {
            kind = "Slam",
            minRange = 0,
            maxRange = 16,
            windupSeconds = 0.8,
            activeSeconds = 0.8,
            cooldownSeconds = 8,
            damage = 30,
            radius = 14,
            speed = 0,
            height = 14,
        },
    }),
}
table.freeze(definitions)

local variants: { [Variant]: VariantDefinition } = {
    Small = table.freeze({
        id = "Small" :: Variant,
        prefix = "Young",
        levelOffset = -1,
        scale = 0.7,
        health = 0.6,
        damage = 0.6,
        xp = 0.6,
        speed = 1.2,
    }),
    Normal = table.freeze({
        id = "Normal" :: Variant,
        prefix = "",
        levelOffset = 0,
        scale = 1,
        health = 1,
        damage = 1,
        xp = 1,
        speed = 1,
    }),
    Large = table.freeze({
        id = "Large" :: Variant,
        prefix = "Hulking",
        -- +1 keeps every size inside its area's level band (Quarry 2-4, Ruins 4-6).
        levelOffset = 1,
        scale = 1.5,
        health = 2,
        damage = 1.5,
        xp = 2,
        speed = 0.8,
    }),
}
table.freeze(variants)

local Enemies = {}

Enemies.definitions = definitions
Enemies.variants = variants

function Enemies.isVariant(value: unknown): boolean
    return type(value) == "string" and variants[value :: Variant] ~= nil
end

-- A type's numbers for one size. Ranges scale with the body, so a big one reaches further.
function Enemies.resolve(id: EnemyTypeId, variantId: Variant): EnemyDefinition
    local base = Enemies.get(id)
    local variant = variants[variantId]
    if variant == nil then
        error(`Unknown enemy variant: {variantId}`, 2)
    end
    if variantId == "Normal" then
        return base
    end
    local resolved = table.clone(base)
    resolved.displayName = `{variant.prefix} {base.displayName}`
    resolved.level = math.max(1, base.level + variant.levelOffset)
    resolved.health = math.round(base.health * variant.health)
    resolved.damage = math.max(1, math.round(base.damage * variant.damage))
    resolved.xp = math.max(1, math.round(base.xp * variant.xp))
    resolved.walkSpeed = base.walkSpeed * variant.speed
    resolved.attackRange = base.attackRange * variant.scale
    resolved.scale = variant.scale
    resolved.variant = variantId
    local special = base.special
    if special ~= nil then
        local scaled = table.clone(special)
        scaled.damage = math.max(1, math.round(special.damage * variant.damage))
        scaled.radius = special.radius * variant.scale
        scaled.maxRange = special.maxRange * variant.scale
        resolved.special = table.freeze(scaled)
    end
    return table.freeze(resolved)
end

-- The same enemy with another second attack.
function Enemies.withSpecial(definition: EnemyDefinition, special: Special): EnemyDefinition
    local changed = table.clone(definition)
    changed.special = special
    return table.freeze(changed)
end

-- A slam's damage at this distance from where it lands: full near the centre (40% of
-- the radius), falling to 30% at the edge, nothing beyond.
function Enemies.slamDamage(special: Special, distance: number): number
    if distance > special.radius then
        return 0
    end
    local inner = special.radius * 0.4
    if distance <= inner then
        return special.damage
    end
    local t = (distance - inner) / (special.radius - inner)
    return math.max(1, math.round(special.damage * (1 - 0.7 * t)))
end

export type Threat = "Easy" | "Even" | "Hard"

-- How a fight looks for a player: two or more levels below them is easy,
-- two or more above is hard.
function Enemies.threat(enemyLevel: number, playerLevel: number): Threat
    local difference = enemyLevel - playerLevel
    local threat: Threat = "Even"
    if difference <= -2 then
        threat = "Easy"
    elseif difference >= 2 then
        threat = "Hard"
    end
    return threat
end

-- Picks a size from a 0 to 1 roll: mostly normal, some small, a few large.
function Enemies.rollVariant(roll: number): Variant
    if roll < 0.25 then
        return "Small"
    elseif roll < 0.85 then
        return "Normal"
    end
    return "Large"
end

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
