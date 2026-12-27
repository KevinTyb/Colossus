--!strict

--[[
    Dash rules: unlocked at a level, with a cooldown, triggered by a double tap.
    Pure, with the clock passed in, so the client and server agree and tests can run.
]]

local Cooldown = require("../Util/Cooldown")
local MovementConfig = require("../Config/MovementConfig")

export type FailReason = "Locked" | "Cooldown"
export type DoubleTap = { lastTapAt: number? }

local Dash = {}

function Dash.isUnlocked(level: number): boolean
    return level >= MovementConfig.DashUnlockLevel
end

-- `wait` is the share of the usual cooldown this player has to wait (nil: all of it).
function Dash.canDash(level: number, lastDashAt: number?, now: number, wait: number?): (boolean, FailReason?)
    if not Dash.isUnlocked(level) then
        return false, "Locked"
    end
    if not Cooldown.isReady(lastDashAt, now, MovementConfig.DashCooldownSeconds * (wait or 1)) then
        return false, "Cooldown"
    end
    return true, nil
end

function Dash.newDoubleTap(): DoubleTap
    return { lastTapAt = nil }
end

-- Records a tap. Returns true when it is the second tap within the window; a third
-- quick tap then starts a new pair rather than dashing again.
function Dash.tap(state: DoubleTap, now: number): boolean
    local last = state.lastTapAt
    if last ~= nil and now - last <= MovementConfig.DoubleTapSeconds then
        state.lastTapAt = nil
        return true
    end
    state.lastTapAt = now
    return false
end

return table.freeze(Dash)
