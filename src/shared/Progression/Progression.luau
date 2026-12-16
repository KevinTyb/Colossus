--!strict

--[[
    Pure XP and level rules. No Roblox services.

    Only XP is saved. The level is always worked out from XP, so the two can never disagree.
]]

local Levels = require("../Config/Levels")

export type LevelProgress = {
    level: number,
    -- XP earned since reaching this level.
    xpIntoLevel: number,
    -- XP this level takes from start to end, or 0 at the max level.
    xpForLevel: number,
}

local Progression = {}

local function assertValidXp(xp: number)
    if type(xp) ~= "number" or xp ~= xp or xp == math.huge or math.floor(xp) ~= xp or xp < 0 then
        error(`Invalid XP: {tostring(xp)}`, 3)
    end
end

function Progression.levelForXp(xp: number): number
    assertValidXp(xp)
    local level = 1
    for candidate = 2, Levels.MaxLevel do
        if xp >= Levels.XpToReach[candidate] then
            level = candidate
        else
            break
        end
    end
    return level
end

-- Total XP needed to be this level. Errors on a level outside 1 to MaxLevel.
function Progression.xpToReach(level: number): number
    local xp = Levels.XpToReach[level]
    if xp == nil then
        error(`Invalid level: {tostring(level)}`, 2)
    end
    return xp
end

function Progression.progress(xp: number): LevelProgress
    assertValidXp(xp)
    local level = Progression.levelForXp(xp)
    local start = Levels.XpToReach[level]
    if level >= Levels.MaxLevel then
        return { level = level, xpIntoLevel = xp - start, xpForLevel = 0 }
    end
    return { level = level, xpIntoLevel = xp - start, xpForLevel = Levels.XpToReach[level + 1] - start }
end

--[[
    Adds XP and returns the new total, the level before and the level after.
    Amounts must be whole and positive. The total stops at Levels.MaxXp.
]]
function Progression.addXp(xp: number, amount: number): (number, number, number)
    assertValidXp(xp)
    if type(amount) ~= "number" or amount ~= amount or math.floor(amount) ~= amount or amount < 1 then
        error(`Invalid XP amount: {tostring(amount)}`, 2)
    end
    local before = Progression.levelForXp(xp)
    local total = math.min(xp + amount, Levels.MaxXp)
    return total, before, Progression.levelForXp(total)
end

-- Cleans XP loaded from a save: a whole number from 0 to MaxXp, or 0.
function Progression.sanitizeXp(raw: unknown): number
    if type(raw) ~= "number" or raw ~= raw or raw == math.huge or raw == -math.huge then
        return 0
    end
    return math.clamp(math.floor(raw), 0, Levels.MaxXp)
end

return table.freeze(Progression)
