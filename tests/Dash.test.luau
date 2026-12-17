--!strict

local Dash = require("../src/shared/Movement/Dash")
local MovementConfig = require("../src/shared/Config/MovementConfig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local UNLOCK = MovementConfig.DashUnlockLevel

test("Dash unlocks at its level", function()
    assertEqual(Dash.isUnlocked(UNLOCK - 1), false, "one level short")
    assertEqual(Dash.isUnlocked(UNLOCK), true, "at the level")
    local ok, reason = Dash.canDash(UNLOCK - 1, nil, 0)
    assertEqual(ok, false, "locked")
    assertEqual(reason, "Locked", "reason")
end)

test("Dash has a cooldown", function()
    assertEqual((Dash.canDash(UNLOCK, nil, 0)), true, "first dash")
    local ok, reason = Dash.canDash(UNLOCK, 0, 1)
    assertEqual(ok, false, "too soon")
    assertEqual(reason, "Cooldown", "reason")
    assertEqual((Dash.canDash(UNLOCK, 0, MovementConfig.DashCooldownSeconds)), true, "ready again")
end)

test("Two quick taps dash, slow taps don't", function()
    local tap = Dash.newDoubleTap()
    assertEqual(Dash.tap(tap, 0), false, "first tap")
    assertEqual(Dash.tap(tap, 0.2), true, "quick second tap")
    assertEqual(Dash.tap(tap, 0.3), false, "a third tap starts a new pair")
    assertEqual(Dash.tap(tap, 1), false, "too slow")
    assertEqual(Dash.tap(tap, 1 + MovementConfig.DoubleTapSeconds * 0.9), true, "near the edge of the window")
end)

test("A dash covers a useful distance", function()
    local distance = MovementConfig.DashSpeed * MovementConfig.DashSeconds
    assert(distance >= 10 and distance <= 16, `dash distance {distance}`)
    assert(MovementConfig.DashGuardSeconds >= MovementConfig.DashSeconds, "guard lasts the whole dash")
end)

TestHelpers.finish("Dash")
