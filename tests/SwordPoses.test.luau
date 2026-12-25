--!strict

local SwordPoses = require("../src/shared/Combat/SwordPoses")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function near(a: number, b: number): boolean
    return math.abs(a - b) < 1e-6
end

test("The combo has three moves that each end back in the carry pose", function()
    assertEqual(#SwordPoses.Combo, 3, "three swings")
    for _, move in SwordPoses.Combo do
        local last = move.keys[#move.keys]
        assertEqual(last.pose, SwordPoses.Carry, `{move.name} ends in Carry`)
        assertEqual(move.hitAt > 0 and move.hitAt < move.duration, true, `{move.name} hits mid-move`)
        assertEqual(move.trailFrom < move.trailTo, true, `{move.name} trail window`)
    end
end)

test("Keys run forward in time", function()
    for _, move in
        {
            SwordPoses.Combo[1],
            SwordPoses.Combo[2],
            SwordPoses.Combo[3],
            SwordPoses.ChargedRelease,
            SwordPoses.Caught,
            SwordPoses.Flung,
            SwordPoses.Forced,
        }
    do
        local last = 0
        for _, k in move.keys do
            assertEqual(k.t > last, true, `{move.name} key at {k.t}`)
            last = k.t
        end
    end
end)

test("A move starts from where the character was and ends where it says", function()
    local move = SwordPoses.Combo[1]
    local from = { armPitch = 33 }
    assertEqual(near(SwordPoses.sample(move, 0, from).armPitch, 33), true, "starts from the old pose")
    local finish = SwordPoses.sample(move, move.duration + 1, from)
    assertEqual(near(finish.elbow, SwordPoses.Carry.elbow), true, "ends in Carry")
    assertEqual(near(finish.armPitch or 0, 0), true, "arm back down")
end)

test("Blending fills in missing channels as zero", function()
    local mid = SwordPoses.blend({ a = 10 }, { b = 20 }, 0.5)
    assertEqual(mid.a, 5, "a toward 0")
    assertEqual(mid.b, 10, "b from 0")
end)

test("Standing straight needs no drop; the stance crouches", function()
    assertEqual(near(SwordPoses.legDrop({}, 1, 1), 0), true, "straight legs")
    local drop = SwordPoses.legDrop(SwordPoses.ChargeStance, 1.2, 1.3)
    assertEqual(drop > 0.2 and drop < 1, true, `stance drop {drop}`)
end)

TestHelpers.finish("SwordPoses")
