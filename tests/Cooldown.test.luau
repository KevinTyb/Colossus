--!strict

local Cooldown = require("../src/shared/Util/Cooldown")

local testsPassed = 0

local function test(name: string, callback: () -> ())
    callback()
    testsPassed += 1

    print("[PASS] " .. name)
end

test("First action is immediately available", function()
    assert(Cooldown.isReady(nil, 0, 1), "First action should not require a cooldown")
end)

test("Immediate repeated action is rejected", function()
    assert(not Cooldown.isReady(10, 10, 1), "Immediate repeated action should be rejected")
end)

test("Action before cooldown expires is rejected", function()
    assert(not Cooldown.isReady(10, 10.5, 1), "Action should be rejected before cooldown expires")
end)

test("Action at exact cooldown boundary is accepted", function()
    assert(Cooldown.isReady(10, 11, 1), "Action should be accepted at the cooldown boundary")
end)

test("Action after cooldown expires is accepted", function()
    assert(Cooldown.isReady(10, 12, 1), "Action should be accepted after cooldown expires")
end)

test("Different cooldown durations are supported", function()
    assert(not Cooldown.isReady(10, 12, 5), "Action should be rejected during a longer cooldown")

    assert(Cooldown.isReady(10, 15, 5), "Action should be accepted after the longer cooldown")
end)

test("Zero-duration cooldown is immediately available", function()
    assert(Cooldown.isReady(10, 10, 0), "Zero-duration cooldown should allow immediate action")
end)

print("")
print(string.format("All %d cooldown tests passed", testsPassed))

TestHelpers.finish("Cooldown")
