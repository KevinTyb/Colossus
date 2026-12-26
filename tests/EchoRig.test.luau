--!strict

local EchoMoves = require("../src/shared/World/EchoMoves")
local EchoRig = require("../src/shared/Config/EchoRig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Every joint comes after the one that carries it, and no name comes twice", function()
    local seen: { [string]: boolean } = { Root = true }
    for _, joint in EchoRig.joints do
        assert(seen[joint.parent] == true, `{joint.name}: {joint.parent} comes first`)
        assert(seen[joint.name] == nil, `{joint.name} is there once`)
        seen[joint.name] = true
    end
    assertEqual(#EchoRig.joints, 18, "every piece of the art but the perch")
end)

test("Its left wing is the mirror image of its right one", function()
    for part = 1, 3 do
        for i = 0, 10 do
            local open, flight = i / 10, (i % 4) / 3
            local x, y, z = EchoRig.wing(part, false, open, 0.3, flight, i * 0.13, 1)
            local mx, my, mz = EchoRig.wing(part, true, open, 0.3, flight, i * 0.13, 1)
            assert(x == mx and y == -my and z == -mz, `part {part}`)
        end
    end
end)

test("Its wings fold, open and spread without a jump", function()
    for part = 1, 3 do
        local lastY: number? = nil
        for i = 0, 200 do
            -- Folded, open, and then flat to fly.
            local open, flight = math.min(i / 100, 1), math.max(i / 100 - 1, 0)
            local _, y = EchoRig.wing(part, false, open, 1 - open, flight, 0, 0)
            if lastY ~= nil then
                assert(math.abs(y - lastY) < 3, `part {part} jumps at {i}`)
            end
            lastY = y
        end
    end
end)

test("It beats its wings only in the air, and a beat runs out along the wing", function()
    local _, _, still = EchoRig.wing(1, false, 0, 0, 0, 0.3, 1)
    local _, _, later = EchoRig.wing(1, false, 0, 0, 0, 0.6, 1)
    assertEqual(still, later, "folded wings hold still")
    -- When in a beat each part is at its highest.
    local tops: { number } = {}
    for part = 1, 3 do
        local best, at = -math.huge, 0
        for i = 0, 499 do
            -- (Half a beat on, so that the top is not at the edge.)
            local beats = 0.5 + i / 500
            local _, _, z = EchoRig.wing(part, false, 1, 0, 1, beats, 1)
            if z > best then
                best, at = z, beats
            end
        end
        tops[part] = at
    end
    assert(tops[1] < tops[2] and tops[2] < tops[3], `{tops[1]}, {tops[2]}, {tops[3]}`)
end)

test("Now and then a tilt goes right over, and most are small", function()
    local over, count = 0, 0
    for seed = 1, 20 do
        for index = 1, 50 do
            local roll = math.abs(EchoMoves.tilt(seed, index).roll)
            assert(roll >= 24 and roll <= EchoMoves.MostRoll, `{roll} degrees`)
            over += if roll > 33 then 1 else 0
            count += 1
        end
    end
    assert(over > count * 0.05 and over < count * 0.2, `{over} of {count} right over`)
end)

TestHelpers.finish("EchoRig")
