--!strict

--[[
    Player combat numbers (GDD v2, "Combat and enemies"). Provisional until playtests.
    Gauntlet damage per tier lives in Gauntlets.
]]

local CombatConfig = {
    PlayerMaxHealth = 100,
    -- Health comes back on its own once the player has gone this long without a hit.
    RegenDelaySeconds = 8,
    RegenPerSecond = 4,
    -- Standing in a Luminous Pool in the Caverns heals this fast, even mid-fight.
    PoolHealPerSecond = 15,
    -- The gauntlet strike: hits the closest enemy in front of the player.
    StrikeRange = 10,
    StrikeCooldownSeconds = 0.3,
    -- How far around from straight ahead still counts as "in front" (cosine of the angle).
    -- -0.1 is about 95 degrees either side, so anything not behind you counts;
    -- the client also turns the character to face its target as it punches.
    StrikeMinFacing = -0.1,
    -- The server accepts strikes this much sooner than the cooldown, because network
    -- jitter can bunch up two strikes the client sent exactly one cooldown apart.
    StrikeServerSlack = 0.1,
    -- Seconds before a defeated player respawns at the Camp. Nothing is lost.
    RespawnSeconds = 3,
}

return table.freeze(CombatConfig)
