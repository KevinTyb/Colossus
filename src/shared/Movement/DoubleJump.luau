--!strict

--[[
    Double jump rules: unlocked at a level, once per time in the air.
    Pure, with the clock passed in, so it can be tested.
]]

local MovementConfig = require("../Config/MovementConfig")

export type Air = {
    -- When the player left the ground, or nil while standing.
    leftGroundAt: number?,
    used: boolean,
}

local DoubleJump = {}

function DoubleJump.isUnlocked(level: number): boolean
    return level >= MovementConfig.DoubleJumpUnlockLevel
end

function DoubleJump.new(): Air
    return { leftGroundAt = nil, used = false }
end

function DoubleJump.leftGround(air: Air, now: number)
    if air.leftGroundAt == nil then
        air.leftGroundAt = now
    end
end

function DoubleJump.landed(air: Air)
    air.leftGroundAt = nil
    air.used = false
end

-- Called when the player presses jump. Returns true if this press is a double jump,
-- and uses it up until the player lands.
function DoubleJump.tryJump(air: Air, level: number, now: number): boolean
    local left = air.leftGroundAt
    if not DoubleJump.isUnlocked(level) or air.used or left == nil then
        return false
    end
    if now - left < MovementConfig.DoubleJumpMinAirSeconds then
        return false
    end
    air.used = true
    return true
end

return table.freeze(DoubleJump)
