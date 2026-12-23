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
    -- How hard the dash pushes (studs/s² times the character's mass): reaches full
    -- speed in about 0.03 s, without the force to fling a character that catches an edge.
    DashAcceleration = 2500,
    DashCooldownSeconds = 2,
    -- Enemy hits miss during this window, so a well-timed dash dodges a wind-up.
    DashGuardSeconds = 0.3,
    -- The second tap must come within this long of the first.
    DoubleTapSeconds = 0.3,
    -- Double jump: a second jump in mid-air, unlocked at the top level.
    DoubleJumpUnlockLevel = 10,
    -- Upward speed of the second jump (the first jump is about 50).
    DoubleJumpPower = 48,
    -- The second jump only counts after this long in the air, so one press can't trigger both.
    DoubleJumpMinAirSeconds = 0.12,
}

return table.freeze(MovementConfig)
