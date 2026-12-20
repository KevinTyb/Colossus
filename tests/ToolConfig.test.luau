--!strict

local ToolConfig = require("../src/shared/Config/ToolConfig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Only the weapon and the pick can be held, and the weapon is the default", function()
    assertEqual(ToolConfig.isHeldTool("Weapon"), true, "weapon")
    assertEqual(ToolConfig.isHeldTool("Pick"), true, "pick")
    assertEqual(ToolConfig.isHeldTool("Sword"), false, "not a tool name")
    assertEqual(ToolConfig.isHeldTool(nil), false, "nil")
    assertEqual(ToolConfig.held(nil), "Weapon", "nothing set means the weapon")
    assertEqual(ToolConfig.held("Pick"), "Pick", "pick")
    assertEqual(ToolConfig.held(42), "Weapon", "junk means the weapon")
end)

test("The mining swing winds up overhead, strikes down and returns to rest", function()
    local keys = ToolConfig.Swing
    for i = 2, #keys do
        assert(keys[i].t > keys[i - 1].t, "keys in time order")
    end
    local restArm = ToolConfig.sampleSwing(0)
    local topArm = ToolConfig.sampleSwing(keys[2].t)
    local hitArm = ToolConfig.sampleSwing(ToolConfig.SwingImpactAt)
    assert(topArm > 120, "the wind-up goes overhead")
    assert(hitArm < topArm - 90, "the blow comes down hard")
    assertEqual(ToolConfig.sampleSwing(ToolConfig.swingSeconds()), restArm, "back to rest")
    assertEqual(ToolConfig.sampleSwing(99), restArm, "rests after the end")
    assert(ToolConfig.SwingImpactAt > 0 and ToolConfig.SwingImpactAt < ToolConfig.swingSeconds(), "impact inside")
end)

test("A reach goes out to the tool, holds, and comes back to rest", function()
    local _, _, _, atStart = ToolConfig.sampleReach(0, true)
    local arm, _, _, atTool = ToolConfig.sampleReach(ToolConfig.ReachOutSeconds + 0.01, true)
    local _, _, _, atEnd = ToolConfig.sampleReach(ToolConfig.reachSeconds(), true)
    assertEqual(atStart, 0, "starts at rest")
    assertEqual(atTool, 1, "at the tool")
    assertEqual(atEnd, 0, "back at rest")
    assert(arm > 150, "the sword's hilt is over the shoulder")
    local hipArm = ToolConfig.sampleReach(0.1, false)
    assert(hipArm < 0, "the pick's handle is behind, at the hip")
end)

TestHelpers.finish("ToolConfig")
