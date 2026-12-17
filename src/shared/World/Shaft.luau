--!strict

--[[
    The collapsed shaft from Ironwood Quarry down into the Luminous Caverns.

    Rubble blocks it until the player strikes it with the Tier II (Reinforced)
    gauntlet, which they get when the Groundskeeper awakens. The GDD gates places by
    equipment, never by level. Clearing is per player and saved as a flag.
]]

local PlayerFlags = require("../Config/PlayerFlags")

export type StrikeResult = "Cleared" | "TooWeak" | "AlreadyClear"

local FLAG: PlayerFlags.FlagId = "ShaftCleared"

local Shaft = {
    RequiredTier = 2,
    -- XP for opening the way down, once.
    ClearXp = 25,
    -- How far from the rubble's edge a strike still reaches it, in studs.
    StrikeReach = 10,
    -- Seconds between "too weak" notices, so punching the rubble doesn't spam them.
    WarningSeconds = 3,
    Flag = FLAG,
}

-- What a strike on the rubble does for a player with this gauntlet tier.
function Shaft.strike(tier: number, alreadyCleared: boolean): StrikeResult
    if alreadyCleared then
        return "AlreadyClear"
    end
    if tier < Shaft.RequiredTier then
        return "TooWeak"
    end
    return "Cleared"
end

return table.freeze(Shaft)
