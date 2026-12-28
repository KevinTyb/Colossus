--!strict

local Dungeon = require("../src/shared/Dungeon/Dungeon")
local TestHelpers = require("./TestHelpers")
local Ways = require("../src/shared/Dungeon/Ways")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function rolls(seed: number): () -> number
    local state = seed
    return function()
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end
end

test("Two ways lead out of the first two rooms of a floor, and one out of the others", function()
    for room = 1, 12 do
        local place = Dungeon.placeAt(room)
        for heading = -1, 1 do
            for roll = 0, 0.99, 0.11 do
                local turns = Ways.turns(room, heading, roll)
                assertEqual(#turns, if place <= 2 then 2 else 1, `room {room}`)
                assertEqual(#turns == 2, Ways.isFork(room), `room {room}`)
                for _, turn in turns do
                    assert(math.abs(heading + turn) <= 1, `room {room}: the path turns back`)
                end
                assert(turns[#turns] ~= 0, `room {room}: one of them is at a side`)
            end
        end
    end
end)

test("Behind the two gates wait two different things, each often enough", function()
    local seen: { [string]: number } = {}
    for seed = 1, 400 do
        local offered = Ways.offer(false, rolls(seed * 7919))
        assertEqual(#offered, 2, "two")
        assert(offered[1] ~= offered[2], `seed {seed}`)
        for _, id in offered do
            seen[id] = (seen[id] or 0) + 1
        end
        assert(table.find(Ways.offer(true, rolls(seed * 7919)), "Quiet") == nil, "one quiet room a floor")
    end
    for _, way in Ways.list do
        assert((seen[way.id] or 0) > 80, `{way.id}: {seen[way.id] or 0}`)
    end
    assertEqual(#Ways.offer(false, function()
        return 0.9999999
    end), 2, "the last of them")
end)

test("A swarm is small ones, many of them, and never too many at once", function()
    for floor = 1, 9 do
        local waves = Ways.waves("Swarm", floor * 4 - 2, 0.5)
        assert(#waves == 3, "three waves")
        for _, wave in waves do
            assert(#wave >= 6 and #wave <= Dungeon.MostAtOnce, `floor {floor}: {#wave}`)
            for _, one in wave do
                assertEqual(one.variant :: any, "Small", "small ones")
            end
        end
    end
    assertEqual(#Ways.waves("Machines", 2, 0.3), #Dungeon.waves(2, 0.3), "the usual")
    assertEqual(#Ways.waves("Quiet", 2, 0.3), 0, "nothing")
    assertEqual(#Ways.waves("Champion", 2, 0.3), 0, "only itself")
end)

test("A quiet room has more further down, up to the third floor", function()
    local first, third = Ways.found(1) :: any, Ways.found(3) :: any
    assert(third.Iron > first.Iron, "more")
    assertEqual((Ways.found(8) :: any).Iron, third.Iron, "not without end")
    assertEqual(Ways.isWay("Quiet"), true, "a way")
    assertEqual(Ways.isWay("Boss"), false, "no such way")
    assertEqual(Ways.isWay(3), false, "nonsense")
end)

TestHelpers.finish("Ways")
