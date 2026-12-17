--!strict

--[[
    Player movement. Sprint was added after the first M1 playtest, where trips
    between areas felt too long at the default walk speed.
]]

local MovementConfig = {
    WalkSpeed = 16,
    SprintSpeed = 26,
    -- Camera field of view while walking and sprinting, for a sense of speed.
    WalkFieldOfView = 70,
    SprintFieldOfView = 78,
    -- Dash: double-tap Sprint for a quick burst forward, unlocked at a level.
    DashUnlockLevel = 5,
    DashSpeed = 70,
    DashSeconds = 0.18,
    DashCooldownSeconds = 2,
    -- Enemy hits miss during this window, so a well-timed dash dodges a wind-up.
    DashGuardSeconds = 0.3,
    -- The second tap must come within this long of the first.
    DoubleTapSeconds = 0.3,
}

return table.freeze(MovementConfig)
