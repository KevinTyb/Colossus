--!strict

local DungeonBoard = require("../src/shared/Dungeon/DungeonBoard")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("More rooms are higher, and then the faster run", function()
    local score = DungeonBoard.score
    assert(score(5, 900) > score(4, 60), "five rooms, however slow")
    assert(score(4, 60) > score(4, 61), "a second faster")
    assert(score(1, 0) > score(0, 0), "one room")
    assert(score(13, 1e7) > score(12, 0), "a run of days is still a longer one")
end)

test("A score says how far and how fast", function()
    for _, run in { { 1, 0 }, { 12, 642 }, { 400, 99999 }, { 7, 61 } } do
        local rooms, seconds = DungeonBoard.read(DungeonBoard.score(run[1], run[2]))
        assertEqual(rooms, run[1], "rooms")
        assertEqual(seconds, run[2], "seconds")
    end
    local _, seconds = DungeonBoard.read(DungeonBoard.score(3, 12.9))
    assertEqual(seconds, 12, "whole seconds")
    -- The store only takes whole numbers that fit.
    assert(DungeonBoard.score(100000, 0) < 2 ^ 53, "room for the longest run")
end)

test("The ten travel as one text", function()
    local ten = { { name = "One of them", rooms = 12, seconds = 700 }, { name = "Zoë 2", rooms = 3, seconds = 80 } }
    local back = DungeonBoard.parse(DungeonBoard.write(ten))
    assertEqual(#back, 2, "both")
    assertEqual(back[1].name, "One of them", "name")
    assertEqual(back[2].name, "Zoë 2", "another name")
    assertEqual(back[2].rooms, 3, "rooms")
    assertEqual(back[1].seconds, 700, "seconds")
    assertEqual(#DungeonBoard.parse(""), 0, "nobody yet")
    assertEqual(#DungeonBoard.parse(nil), 0, "not read yet")
    assertEqual(#DungeonBoard.parse("nonsense"), 0, "nonsense")
end)

TestHelpers.finish("DungeonBoard")
