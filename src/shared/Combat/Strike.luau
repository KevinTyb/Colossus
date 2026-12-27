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

--[[
    The combo step of a strike made at `now`, after a strike of step `previousStep` at
    `lastStrikeAt`: the next swing if it came soon enough, else the first swing again.
    `slack` stretches the window (the server allows for network jitter).
]]
function Strike.nextComboStep(previousStep: number?, lastStrikeAt: number?, now: number, slack: number?): number
    if previousStep == nil or lastStrikeAt == nil or previousStep < 1 or previousStep >= CombatConfig.ComboLength then
        return 1
    end
    if now - lastStrikeAt > CombatConfig.ComboWindowSeconds + (slack or 0) then
        return 1
    end
    return previousStep + 1
end

-- Damage scale of a combo step (the overhead finisher hits harder).
function Strike.comboMultiplier(step: number): number
    return CombatConfig.ComboDamage[step] or 1
end

-- How charged a hold is, 0 to 1, from when charging began: 0 if it was too short to count.
function Strike.chargeFraction(startedAt: number?, now: number): number
    if startedAt == nil then
        return 0
    end
    local held = now - startedAt
    if held ~= held or held < CombatConfig.ChargeMinSeconds then
        return 0
    end
    return math.clamp(held / CombatConfig.ChargeFullSeconds, 0, 1)
end

-- Damage scale of a charged strike: from ChargeMinDamage at the shortest charge that
-- counts, up to ChargeFullDamage when full.
function Strike.chargedMultiplier(fraction: number): number
    if fraction <= 0 then
        return 1
    end
    local low = CombatConfig.ChargeMinSeconds / CombatConfig.ChargeFullSeconds
    local alpha = math.clamp((fraction - low) / (1 - low), 0, 1)
    return CombatConfig.ChargeMinDamage + (CombatConfig.ChargeFullDamage - CombatConfig.ChargeMinDamage) * alpha
end

-- Every candidate a charged strike hits: all in front within the longer reach, and `further`.
function Strike.pickCleaveTargets(candidates: { Candidate }, further: number?): { string }
    local hit = {}
    local reach = CombatConfig.StrikeRange + CombatConfig.ChargeRangeBonus + (further or 0)
    for _, candidate in candidates do
        if
            candidate.distance == candidate.distance
            and candidate.distance <= reach
            and candidate.facing >= CombatConfig.StrikeMinFacing
        then
            table.insert(hit, candidate.id)
        end
    end
    return hit
end

-- Damage scale of the awakened blade's plunging dive at a charge (0 to 1).
function Strike.diveMultiplier(fraction: number): number
    local alpha = math.clamp(fraction, 0, 1)
    return CombatConfig.DiveMinDamage + (CombatConfig.DiveFullDamage - CombatConfig.DiveMinDamage) * alpha
end

-- Every candidate within the dive's landing circle, whichever way they are from it.
function Strike.pickDiveTargets(candidates: { Candidate }, further: number?): { string }
    local hit = {}
    local reach = CombatConfig.DiveRadius + (further or 0)
    for _, candidate in candidates do
        if candidate.distance == candidate.distance and candidate.distance <= reach then
            table.insert(hit, candidate.id)
        end
    end
    return hit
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
