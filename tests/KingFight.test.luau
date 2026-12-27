--!strict

local TestHelpers = require("./TestHelpers")

local BruteFight = require("../src/shared/Combat/BruteFight")
local Dungeon = require("../src/shared/Dungeon/Dungeon")
local KingFight = require("../src/shared/Config/KingFight")
local KingRig = require("../src/shared/Config/KingRig")

local test, assertEqual = TestHelpers.test, TestHelpers.assertEqual

local attacks = table.clone(KingFight.brain.phases[1].attacks)
local call = KingFight.call
assert(call ~= nil, "he can call")
table.insert(attacks, call)

test("Every step of every attack says how it hits", function()
    for _, attack in attacks do
        local steps = assert(KingFight.steps[attack.id], attack.id)
        assertEqual(#steps, #attack.steps, `{attack.id}'s steps`)
        for i, step in attack.steps do
            local how = assert(BruteFight.stepOf(KingFight, attack.id, i), attack.id)
            if how.kind == "Sweep" then
                assert(
                    math.abs(assert(how.from, "from") - assert(how.to, "to")) > 150,
                    `{attack.id} {i} goes round him`
                )
                assert(step.reach > KingFight.stops, `{attack.id} {i} reaches further than he comes`)
            elseif how.kind == "Slam" then
                assert(assert(how.ahead, "ahead") > 0, `{attack.id} {i} comes down in front of him`)
            elseif how.kind == "Slide" then
                assert(step.lunge > 30 and step.width > 0, `{attack.id} {i} goes somewhere`)
            end
            -- Somebody quick gets out from under every mark.
            assert(step.tell >= 0.4, `{attack.id} {i} can be seen coming`)
        end
    end
end)

test("Wherever you stand, he can do something", function()
    for distance = 0, 90, 5 do
        local can = false
        for _, attack in KingFight.brain.phases[1].attacks do
            can = can or (attack.below == nil and distance >= attack.minRange and distance <= attack.maxRange)
        end
        assert(can, `at {distance} studs`)
    end
end)

test("A sweep starts slowly, ends where it should and passes everybody in between", function()
    local step: BruteFight.Step = { kind = "Sweep", from = 112, to = -96 }
    assertEqual(BruteFight.sweepAt(step, 0), 112)
    assertEqual(BruteFight.sweepAt(step, 1), -96)
    assert(BruteFight.sweepAt(step, 0.2) > 85, "slowly")
    local before = 112
    local seen = 0
    for i = 1, 20 do
        local now = BruteFight.sweepAt(step, i / 20)
        for _, angle in { 90, 0, -45 } do
            if BruteFight.passes(before, now, angle) then
                seen += 1
            end
        end
        before = now
    end
    assert(seen >= 3, "each of the three once")
    assert(not BruteFight.passes(112, 90, -100), "nobody behind him")
end)

test("A leap leaves the floor and comes back to it", function()
    assertEqual(BruteFight.heightAt(20, 0), 0)
    assertEqual(BruteFight.heightAt(20, 1), 0)
    assertEqual(BruteFight.heightAt(20, BruteFight.LeapLands / 2), 20)
end)

test("A mark is there for at least half of a short tell, and never longer than it", function()
    assertEqual(BruteFight.markedBefore(2), BruteFight.MarkedBefore)
    assertEqual(BruteFight.markedBefore(0.42), 0.21)
end)

test("The dungeon's Scrap King is this one", function()
    local boss = Dungeon.bosses[1]
    assertEqual(Dungeon.mindOf(boss, 1), "King")
    assertEqual(boss.scale, KingFight.scale)
    assertEqual(boss.damage, KingFight.damage)
end)

test("Every joint of his hangs on one that comes before it", function()
    local seen: { [string]: true? } = {}
    for i, joint in KingRig.Joints do
        assertEqual(seen[joint.name], nil, `{joint.name} is there once`)
        assert(i == 1 or (joint.parent ~= nil and seen[joint.parent] == true), `{joint.name}'s parent`)
        seen[joint.name] = true
    end
    for _, list in { KingRig.Robe, KingRig.Sleepers } do
        for _, name in list do
            assert(seen[name] == true, name)
        end
    end
end)
