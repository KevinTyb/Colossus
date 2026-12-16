--!strict

--[[
    Player levels 1 to 10 (GDD v2, "Levels").

    XpToReach[n] is the total XP a player needs to be level n. Levels unlock recipes
    and mark progress; places are gated by equipment and quest items, never by level alone.

    Tuned for the first awakening: about 40 XP of mining reaches level 2 a few minutes in,
    and restoring and awakening the Groundskeeper (about 165 XP in all) reaches level 3.
    Numbers past level 3 are provisional until M3 adds combat and exploration XP.
]]

local XpToReach: { number } = {
    0, -- 1: Basic Gauntlet
    40, -- 2
    150, -- 3: conductive wiring and energy conduit recipes
    400, -- 4
    800, -- 5: Ancient Alloy crafting
    1300, -- 6
    1900, -- 7: Powered Gauntlet recipe
    2600, -- 8
    3400, -- 9
    4300, -- 10: Master Restorer
}
table.freeze(XpToReach)

local Levels = {
    MaxLevel = #XpToReach,
    XpToReach = XpToReach,
    -- Highest XP a save can hold, so a corrupt save can't overflow anything.
    MaxXp = 1_000_000,
}

return table.freeze(Levels)
