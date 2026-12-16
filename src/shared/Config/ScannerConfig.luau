--!strict

--[[
    The gauntlet's scanner (GDD v2: a gauntlet function, not a separate tool).

    A scan highlights nearby deposits, repairable components and quest items, shows
    short info cards for the closest ones, and reveals hidden deposits in range.
    Hidden deposits carry a "RevealFlag" attribute naming the PlayerFlags flag that
    reveals them for one player.
]]

local ScannerConfig = {
    -- Studs from the player. Wide enough to find the Grove crystals from the clearing's edge.
    Radius = 80,
    -- How long highlights stay on after a scan.
    HighlightSeconds = 6,
    -- Roblox draws at most 31 Highlights at once, so keep well under that.
    MaxHighlights = 20,
    MaxInfoCards = 3,
    ClientCooldownSeconds = 2.5,
    -- Requests faster than this are ignored by the server.
    ServerCooldownSeconds = 1,
    -- XP for revealing a hidden deposit, once per flag.
    RevealXp = 5,
}

return table.freeze(ScannerConfig)
