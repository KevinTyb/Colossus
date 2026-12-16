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
}

return table.freeze(MovementConfig)
