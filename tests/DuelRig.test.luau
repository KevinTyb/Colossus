--!strict

local TestHelpers = require("./TestHelpers")

local DuelFight = require("../src/shared/Config/DuelFight")
local DuelMoves = require("../src/shared/Config/DuelMoves")
local DuelRig = require("../src/shared/Config/DuelRig")

local test, assertEqual = TestHelpers.test, TestHelpers.assertEqual

local at: { [string]: { number } } = {}
for _, joint in DuelRig.Joints do
    at[joint.name] = joint.at
end

test("Every joint hangs on one that comes before it", function()
    local seen: { [string]: true? } = {}
    for i, joint in DuelRig.Joints do
        assertEqual(seen[joint.name], nil, `{joint.name} is there once`)
        if i == 1 then
            assertEqual(joint.parent, nil, "the hips hang on nothing")
        else
            assert(joint.parent ~= nil and seen[joint.parent] == true, `{joint.name}'s parent`)
        end
        seen[joint.name] = true
    end
end)

test("Her right and her left are alike", function()
    for name, place in at do
        local twin: { number }? = nil
        for _, pair in { { "R_", "L_" }, { "CoatR", "CoatL" }, { "CoatFR", "CoatFL" } } do
            if string.find(name, pair[1], 1, true) ~= nil then
                twin = at[(string.gsub(name, pair[1], pair[2]))]
                assert(twin ~= nil, `{name} has a twin`)
            end
        end
        if twin ~= nil then
            assertEqual(twin[1], -place[1], `{name} across`)
            assertEqual(twin[2], place[2], `{name} up`)
            assertEqual(twin[3], place[3], `{name} back`)
        end
    end
end)

test("Her hair and her coat are whole chains that clear the floor", function()
    for _, chain in DuelRig.Chains do
        assert(at[chain.on] ~= nil, `{chain.on} is a joint`)
        local above = math.huge
        for _, name in chain.joints do
            assert(at[name][2] < above, `{name} hangs under the one before it`)
            above = at[name][2]
        end
        assert(chain.tip[2] < above and chain.tip[2] > 0.5, "and ends over the floor")
    end
end)

test("Her sword arm reaches everywhere her moves take it", function()
    local arm = at.ArmR_Upper[2] - at.ArmR_Hand[2]
    for move, steps in DuelMoves.shapes do
        for i, shape in steps do
            for _, key in { shape.wind, shape.hit } do
                -- (Roughly: her shoulder moves with her chest.)
                local up = key.gripUp - at.ArmR_Upper[2]
                local far = math.sqrt(key.gripOut ^ 2 + up ^ 2)
                assert(far < arm + 1.6, `{move}{i}: {far} studs from her shoulder`)
            end
        end
    end
end)

test("She lands when a fall hits, and hangs where the leap left her", function()
    assertEqual(DuelFight.heightAt("Drop", 1, 0), 0, "she leaves the floor")
    assertEqual(DuelFight.heightAt("Drop", 1, 1), DuelFight.High, "all the way up")
    assertEqual(DuelFight.heightAt("Drop", 2, 0), DuelFight.High, "and falls from there")
    assertEqual(DuelFight.heightAt("Drop", 2, DuelFight.FallLands), 0, "down when it hits")
    assertEqual(DuelFight.heightAt("Drop", 2, 1), 0, "and stays down")
    assertEqual(DuelFight.heightAt("Dance", 1, 1), DuelFight.DanceHigh, "lower for the dance")
    assertEqual(DuelFight.heightAt("Flow", 1, 0.5), nil, "a cut has no height of its own")
end)

TestHelpers.finish("DuelRig")
