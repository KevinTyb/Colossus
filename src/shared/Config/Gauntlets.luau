--!strict

--[[
    The player's weapon tiers (GDD v2 "Engineering Gauntlet"; since 19 Dec the weapon is
    the Restorer's Blade, earned from the Groundskeeper, and tier 1 is bare hands).

    Mining power multiplies a node's yield, rounded to the nearest whole number
    and never below the base yield. Damage is stored for combat in M3.
]]

export type GauntletDefinition = {
    tier: number,
    displayName: string,
    miningPower: number,
    damage: number,
}

local function define(definition: GauntletDefinition): GauntletDefinition
    return table.freeze(definition)
end

local tiers: { GauntletDefinition } = {
    -- Everyone starts with bare hands: mining works, but a punch barely scratches an enemy.
    define({ tier = 1, displayName = "Bare hands", miningPower = 1, damage = 3 }),
    -- The Groundskeeper gives you the Restorer's Blade when he wakes (sword art Sword_T1).
    define({ tier = 2, displayName = "Restorer's Blade", miningPower = 1.5, damage = 25 }),
    -- Crafted later (sword art Sword_T2).
    define({ tier = 3, displayName = "Empowered Blade", miningPower = 2, damage = 40 }),
}
table.freeze(tiers)

local Gauntlets = {}

Gauntlets.tiers = tiers
Gauntlets.MaxTier = #tiers

function Gauntlets.get(tier: number): GauntletDefinition
    local definition = tiers[tier]
    if definition == nil then
        error(`Unknown gauntlet tier: {tostring(tier)}`, 2)
    end
    return definition
end

-- The amount one mine gives with this gauntlet.
function Gauntlets.yieldFor(baseYield: number, tier: number): number
    local power = Gauntlets.get(tier).miningPower
    return math.max(baseYield, math.round(baseYield * power))
end

return table.freeze(Gauntlets)
