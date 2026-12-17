--!strict

local DoubleJump = require("../src/shared/Movement/DoubleJump")
local MovementConfig = require("../src/shared/Config/MovementConfig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local UNLOCK = MovementConfig.DoubleJumpUnlockLevel
local AIR = MovementConfig.DoubleJumpMinAirSeconds

test("Double jump unlocks at its level", function()
    local air = DoubleJump.new()
    DoubleJump.leftGround(air, 0)
    assertEqual(DoubleJump.tryJump(air, UNLOCK - 1, 1), false, "locked below the level")
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 1), true, "works at the level")
end)

test("Only in the air, and not on the same press as the first jump", function()
    local air = DoubleJump.new()
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 0), false, "standing on the ground")
    DoubleJump.leftGround(air, 1)
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 1 + AIR / 2), false, "too soon after leaving the ground")
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 1 + AIR * 2), true, "in the air")
end)

test("Once per jump, reset on landing", function()
    local air = DoubleJump.new()
    DoubleJump.leftGround(air, 0)
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 1), true, "first double jump")
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 1.5), false, "no triple jump")
    DoubleJump.landed(air)
    DoubleJump.leftGround(air, 3)
    assertEqual(DoubleJump.tryJump(air, UNLOCK, 4), true, "works again after landing")
end)

test("Leaving the ground keeps the first take-off time", function()
    local air = DoubleJump.new()
    DoubleJump.leftGround(air, 1)
    DoubleJump.leftGround(air, 5)
    assertEqual(air.leftGroundAt, 1, "first time kept")
end)

TestHelpers.finish("DoubleJump")
