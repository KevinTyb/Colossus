--!strict

--[[
    The gauntlet strike. The server measures the distances and facing, then asks
    these functions what the strike hits and how hard.
]]

local CombatConfig = require("../Config/CombatConfig")
local Cooldown = require("../Util/Cooldown")
local Gauntlets = require("../Config/Gauntlets")

export type Candidate = {
    -- Anything that identifies the enemy to the caller.
    id: string,
    distance: number,
    -- Cosine of the angle between where the player faces and the enemy (1 = straight ahead).
    facing: number,
}

local Strike = {}

-- `slack` lets the server accept a strike slightly early (see StrikeServerSlack).
function Strike.isReady(lastStrikeAt: number?, now: number, slack: number?): boolean
    return Cooldown.isReady(lastStrikeAt, now, CombatConfig.StrikeCooldownSeconds - (slack or 0))
end

function Strike.damageFor(tier: number): number
    return Gauntlets.get(tier).damage
end

-- The closest candidate in range and in front, or nil if none is.
function Strike.pickTarget(candidates: { Candidate }): string?
    local best: Candidate? = nil
    for _, candidate in candidates do
        local valid = candidate.distance == candidate.distance
            and candidate.distance <= CombatConfig.StrikeRange
            and candidate.facing >= CombatConfig.StrikeMinFacing
        if valid and (best == nil or candidate.distance < best.distance) then
            best = candidate
        end
    end
    return if best ~= nil then best.id else nil
end

-- Health after a hit, never below zero. Returns the new health and whether it was the final blow.
function Strike.applyDamage(health: number, damage: number): (number, boolean)
    if health <= 0 then
        return 0, false
    end
    local after = math.max(0, health - damage)
    return after, after == 0
end

return table.freeze(Strike)
