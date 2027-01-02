--!strict

local Dungeon = require("../src/shared/Dungeon/Dungeon")
local Party = require("../src/shared/Dungeon/Party")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Each friend makes the machines last longer, but less than twice as long", function()
    assertEqual(Party.health(1), 1, "alone it is as always")
    for count = 2, Party.Most do
        local more, before = Party.health(count), Party.health(count - 1)
        assert(more > before and more < count, `{count} together`)
    end
    assertEqual(Party.health(Party.Most + 3), Party.health(Party.Most), "never more than for a full party")
    assertEqual(Party.health(0), 1, "nor less than for one")
end)

test("A boss mostly goes for the nearest, and sometimes for another one", function()
    assertEqual(Party.pick({}, 0.3), nil, "nobody stands")
    assertEqual(Party.pick({ 40 }, 0.99), 1, "one alone")
    local counts = { 0, 0, 0, 0 }
    for roll = 0, 0.9999, 0.001 do
        local chosen = Party.pick({ 30, 12, 55, 18 }, roll)
        assert(chosen ~= nil, "somebody")
        counts[chosen] += 1
    end
    assert(counts[2] > 600 and counts[2] < 720, `the nearest: {counts[2]}`)
    for _, i in { 1, 3, 4 } do
        assert(counts[i] > 80 and counts[i] < 150, `number {i}: {counts[i]}`)
    end
end)

test("Distances and shares", function()
    assert(Party.Near > Dungeon.DoorReach, "whoever waits needn't stand at the door itself")
    assert(Party.HelpShare > 0 and Party.HelpShare < 1, "up again, and not as if nothing had been")
end)

TestHelpers.finish("Party")
