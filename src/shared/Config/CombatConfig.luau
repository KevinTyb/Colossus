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
    -- The Restorer's Blade combo: keep clicking for left swipe, right swipe, overhead
    -- slash, and round again. A click more than this long after the last strike starts
    -- over at the first swing.
    ComboLength = 3,
    ComboWindowSeconds = 0.9,
    -- Damage for each swing of the combo, times the weapon's damage.
    ComboDamage = { 1, 1, 1.4 },
    -- The overhead slash takes a little longer to recover from before the next swing.
    ComboFinisherRecoverySeconds = 0.5,
    -- The charged attack: hold the strike button. Charging starts after HoldSeconds, a
    -- release counts once it has charged for MinSeconds, and it is full at FullSeconds.
    ChargeHoldSeconds = 0.35,
    ChargeMinSeconds = 0.4,
    ChargeFullSeconds = 1.3,
    -- A full charge hits this hard (times the weapon's damage), and partial charges
    -- scale down to 1.5 times. It hits every enemy in front within reach.
    ChargeFullDamage = 3,
    ChargeMinDamage = 1.5,
    ChargeRangeBonus = 4,
    -- Walking speed while charging, as a share of normal.
    ChargeWalkScale = 0.35,
    -- Seconds before a defeated player respawns at the Camp. Nothing is lost.
    RespawnSeconds = 3,
}

return table.freeze(CombatConfig)
