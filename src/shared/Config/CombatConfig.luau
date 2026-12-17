--!strict

--[[
    Player combat numbers (GDD v2, "Combat and enemies"). Provisional until playtests.
    Gauntlet damage per tier lives in Gauntlets.
]]

local CombatConfig = {
    PlayerMaxHealth = 100,
    -- Health comes back on its own once the player has gone this long without a hit.
    RegenDelaySeconds = 5,
    RegenPerSecond = 10,
    -- The gauntlet strike: hits the closest enemy in front of the player.
    StrikeRange = 10,
    StrikeCooldownSeconds = 0.3,
    -- How far around from straight ahead still counts as "in front" (cosine of the angle).
    -- 0.2 is about 78 degrees either side, forgiving on phones.
    StrikeMinFacing = 0.2,
    -- Seconds before a defeated player respawns at the Camp. Nothing is lost.
    RespawnSeconds = 3,
}

return table.freeze(CombatConfig)
