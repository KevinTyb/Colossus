--!strict

local TestHelpers = require("./TestHelpers")
local WardenRig = require("../src/shared/Config/WardenRig")
local WardenStormRig = require("../src/shared/Config/WardenStormRig")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

-- Every joint of his second form: his own, and the ones it adds.
local function joints(): { [string]: boolean }
    local known: { [string]: boolean } = {}
    for _, joint in WardenRig.Joints do
        known[joint.name] = true
    end
    for _, joint in WardenStormRig.Joints do
        known[joint.name] = true
    end
    return known
end

test("Every new joint comes after its parent, and none is one he already has", function()
    local seen: { [string]: boolean } = {}
    for _, joint in WardenRig.Joints do
        seen[joint.name] = true
    end
    for _, joint in WardenStormRig.Joints do
        assert(not seen[joint.name], `{joint.name} is there twice`)
        assert(joint.parent ~= nil and seen[joint.parent], `{joint.name} comes before its parent`)
        seen[joint.name] = true
    end
end)

test("Every piece of the art and every chain hangs on a joint he has", function()
    local known = joints()
    local pieces = 0
    for piece, joint in WardenStormRig.Pieces do
        assert(known[joint], `{piece} hangs on {joint}`)
        pieces += 1
    end
    assertEqual(pieces, 48, "every piece of the art")
    for _, hook in WardenStormRig.Hooks do
        assert(known[hook.joint], `a chain holds {hook.joint}`)
        assertEqual(#hook.at, 3, hook.joint)
    end
end)

test("His second form's poses only turn joints he has", function()
    local known = joints()
    for name, pose in WardenStormRig.Poses do
        for joint, turn in pose.turns do
            assert(known[joint], `{name} turns {joint}`)
            assertEqual(#turn, 3, `{name}: {joint}`)
        end
        assertEqual(#pose.hips, 3, `{name}: hips`)
    end
end)

test("Every pose sets all six wings", function()
    for name, pose in WardenStormRig.Poses do
        for _, side in { "R", "L" } do
            for wing = 1, 3 do
                for part = 1, 3 do
                    assert(pose.turns[`Wing{side}{wing}_{part}`] ~= nil, `{name}: Wing{side}{wing}_{part}`)
                end
            end
        end
    end
end)

test("The hood opens in steps that move the same parts", function()
    local known = joints()
    local heads = WardenStormRig.Heads :: any
    for _, name in { "Closed", "Half", "Open" } do
        local head = heads[name]
        for joint in head.turns do
            assert(known[joint], `{name} turns {joint}`)
            assert(heads.Open.turns[joint] ~= nil, `Open doesn't turn {joint}`)
        end
        for joint, at in head.places do
            assert(known[joint], `{name} places {joint}`)
            assertEqual(#at, 3, `{name}: {joint}`)
        end
    end
end)

TestHelpers.finish("WardenStormRig")
