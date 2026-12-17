--!strict

--[[
    Player levels 1 to 10 (GDD v2, "Levels").

    XpToReach[n] is the total XP a player needs to be level n. Levels unlock recipes
    and mark progress; places are gated by equipment and quest items, never by level alone.

    Tuned for the first awakening: about 40 XP of mining reaches level 2 a few minutes in,
    and restoring and awakening the Groundskeeper (about 165 XP in all) reaches level 3.
    Levels 4 to 6 (M3) are paced for combat and mining XP in the Quarry: roughly level 4
    a few minutes in, and level 5 around the time a player heads for the Sentinel Ruins.
    Higher levels stay provisional until M4.
]]

local XpToReach: { number } = {
    0, -- 1: Basic Gauntlet
    40, -- 2
    150, -- 3: conductive wiring and energy conduit recipes
    350, -- 4: advanced veins appear in the Quarry
    700, -- 5: Ancient Alloy crafting, Dash
    1100, -- 6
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
