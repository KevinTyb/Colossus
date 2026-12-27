--!strict

local TestHelpers = require("./TestHelpers")

local BruteFight = require("../src/shared/Combat/BruteFight")
local Dungeon = require("../src/shared/Dungeon/Dungeon")
local PairFight = require("../src/shared/Config/PairFight")
local SentinelRig = require("../src/shared/Config/SentinelRig")

local test, assertEqual = TestHelpers.test, TestHelpers.assertEqual

local PAIR: { BruteFight.Fight } = { PairFight.Glaive, PairFight.Shield }

test("Every step of every attack says how it hits, and can be seen coming", function()
    for _, fight in PAIR do
        for _, attack in fight.brain.phases[1].attacks do
            local steps = assert(fight.steps[attack.id], attack.id)
            assertEqual(#steps, #attack.steps, `{attack.id}'s steps`)
            for i, step in attack.steps do
                local how = assert(BruteFight.stepOf(fight, attack.id, i), attack.id)
                assert(step.tell >= 0.45, `{attack.id} {i} can be seen coming`)
                if how.kind == "Sweep" or how.kind == "Thrust" then
                    assert(step.reach + step.lunge > fight.stops, `{attack.id} {i} reaches further than it comes`)
                end
            end
        end
    end
end)

test("Wherever you stand, one of the two can do something", function()
    for distance = 0, 90, 5 do
        local can = false
        for _, fight in PAIR do
            for _, attack in fight.brain.phases[1].attacks do
                can = can or (attack.below == nil and distance >= attack.minRange and distance <= attack.maxRange)
            end
        end
        assert(can, `at {distance} studs`)
    end
end)

test("Each answers the other with an attack it has", function()
    for i, fight in PAIR do
        local other = PAIR[3 - i]
        for theirs, own in assert(fight.answers, "answers") do
            assert(BruteFight.attackOf(other, theirs) ~= nil, theirs)
            assert(BruteFight.attackOf(fight, own) ~= nil, own)
        end
    end
end)

test("In the dungeon one has the glaive and one the shield, however many there are", function()
    local boss = Dungeon.bosses[2]
    assertEqual(boss.id, "TwinSentinels")
    assertEqual(boss.count, 2)
    assertEqual(Dungeon.mindOf(boss, 1), "Glaive")
    assertEqual(Dungeon.mindOf(boss, 2), "Shield")
    assertEqual(Dungeon.mindOf(boss, 3), "Glaive")
    for _, fight in PAIR do
        assertEqual(fight.scale, boss.scale)
        assertEqual(fight.damage, boss.damage)
    end
end)

test("The shield always lets something through, and does not cover the back", function()
    local guards = assert(PairFight.Shield.guards, "guards")
    assert(guards.takes >= 0.25 and guards.takes < 1, "something, but not all of it")
    assert(guards.wide < 90, "from the side it is open")
    assertEqual(PairFight.Glaive.guards, nil)
end)

test("Every joint hangs on one that comes before it", function()
    for _, joints in { SentinelRig.Glaive, SentinelRig.Shield } do
        local known: { [string]: boolean } = {}
        for _, joint in joints do
            assert(joint.parent == nil or known[joint.parent], joint.name)
            known[joint.name] = true
        end
    end
end)
