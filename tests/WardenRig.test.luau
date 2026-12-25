--!strict

local TestHelpers = require("./TestHelpers")
local WardenRig = require("../src/shared/Config/WardenRig")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Every joint comes after its parent, and there is one root", function()
    local seen: { [string]: boolean } = {}
    local roots = 0
    for _, joint in WardenRig.Joints do
        assert(not seen[joint.name], `{joint.name} is there twice`)
        if joint.parent == nil then
            roots += 1
        else
            assert(seen[joint.parent], `{joint.name} comes before {joint.parent}`)
        end
        seen[joint.name] = true
    end
    assertEqual(roots, 1, "one root")
    assertEqual(#WardenRig.Joints, 78, "every piece of the art")
end)

test("Poses only turn joints he has", function()
    local known: { [string]: boolean } = {}
    for _, joint in WardenRig.Joints do
        known[joint.name] = true
    end
    for name, pose in WardenRig.Poses do
        for joint, turn in pose.turns do
            assert(known[joint], `{name} turns {joint}`)
            assertEqual(#turn, 3, `{name}: {joint}`)
        end
        assertEqual(#pose.hips, 3, `{name}: hips`)
        assertEqual(#pose.scythe, 3, `{name}: scythe`)
    end
end)

test("Every pose sets all three joints of the eight fingers over his face", function()
    for name, pose in WardenRig.Poses do
        for finger = 1, 8 do
            for part = 1, 3 do
                assert(pose.turns[`Fold{finger}_{part}`] ~= nil, `{name}: Fold{finger}_{part}`)
            end
        end
    end
end)

test("He kneels low, and lifts his head without getting up", function()
    local poses = WardenRig.Poses :: any
    assert(poses.Kneel.hips[2] < poses.Stand.hips[2] - 4, "down on one knee")
    for _, name in { "Look", "LookHalf", "LookOpen" } do
        assertEqual(poses[name].hips[2], poses.Kneel.hips[2], name)
    end
end)

TestHelpers.finish("WardenRig")
