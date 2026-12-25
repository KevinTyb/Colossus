--!strict

--[[
    Player health rules. The server reads the clock and passes it in.
]]

local CombatConfig = require("../Config/CombatConfig")

local Health = {}

-- Health after `dt` seconds of regeneration. Nothing comes back until the player
-- has gone RegenDelaySeconds without being hit, and it never goes above `max`.
function Health.regen(health: number, max: number, lastHitAt: number?, now: number, dt: number): number
    if health <= 0 or health >= max then
        return health
    end
    if lastHitAt ~= nil and now - lastHitAt < CombatConfig.RegenDelaySeconds then
        return health
    end
    return math.min(max, health + CombatConfig.RegenPerSecond * dt)
end

-- Health after a blow for someone who can't be knocked out: the blow that would have done it
-- fills them up again instead.
function Health.neverOut(health: number, max: number, damage: number): number
    local left = health - damage
    return if left > 0 then left else max
end

-- Health after `dt` seconds standing in a healing pool: no waiting for the fight to end.
function Health.poolHeal(health: number, max: number, dt: number): number
    if health <= 0 or health >= max then
        return health
    end
    return math.min(max, health + CombatConfig.PoolHealPerSecond * dt)
end

-- True if a point (x, y, z) is in a round pool centred at (px, py, pz) with this radius:
-- inside the circle and standing in it, up to 6 studs above its surface.
function Health.isInPool(x: number, y: number, z: number, px: number, py: number, pz: number, radius: number): boolean
    local dx, dz = x - px, z - pz
    return dx * dx + dz * dz <= radius * radius and y >= py - 1 and y <= py + 6
end

return table.freeze(Health)
