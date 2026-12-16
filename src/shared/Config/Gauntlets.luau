--!strict

--[[
    Engineering Gauntlet tiers (GDD v2, "Engineering Gauntlet").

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
    define({ tier = 1, displayName = "Basic Gauntlet", miningPower = 1, damage = 15 }),
    define({ tier = 2, displayName = "Reinforced Gauntlet", miningPower = 1.5, damage = 25 }),
    define({ tier = 3, displayName = "Powered Gauntlet", miningPower = 2, damage = 40 }),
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
