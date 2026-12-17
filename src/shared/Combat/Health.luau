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

return table.freeze(Health)
