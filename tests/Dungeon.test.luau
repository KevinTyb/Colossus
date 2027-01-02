--!strict

local Dungeon = require("../src/shared/Dungeon/Dungeon")
local PlayerDataSchema = require("../src/shared/PlayerData/PlayerDataSchema")
local RoomPlan = require("../src/shared/Dungeon/RoomPlan")
local TestHelpers = require("./TestHelpers")
local Twists = require("../src/shared/Dungeon/Twists")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("A floor is three rooms and a boss, and then comes the next", function()
    assertEqual(Dungeon.floorAt(1), 1, "the first room")
    assertEqual(Dungeon.isBossRoom(3), false, "still machines")
    assertEqual(Dungeon.isBossRoom(4), true, "the boss")
    assertEqual(Dungeon.floorAt(4), 1, "on the first floor")
    assertEqual(Dungeon.floorAt(5), 2, "the second")
    assertEqual(Dungeon.placeAt(5), 1, "from the start again")
    assertEqual(Dungeon.levelAt(1), 8, "as strong as the Lion")
    assertEqual(Dungeon.levelAt(3), 12, "stronger than any player")
    assert(Dungeon.bossOf(1).id ~= Dungeon.bossOf(2).id, "another boss each floor")
    assertEqual(Dungeon.bossOf(#Dungeon.bosses + 1).id, Dungeon.bossOf(1).id, "then the first again")
end)

test("Every room has its waves, never too many at once", function()
    for room = 1, 60 do
        for roll = 0, 0.99, 0.09 do
            local waves = Dungeon.waves(room, roll)
            assertEqual(#waves == 0, Dungeon.isBossRoom(room), `room {room}`)
            for _, wave in waves do
                assert(#wave >= 1 and #wave <= Dungeon.MostAtOnce, `room {room}: {#wave}`)
            end
        end
    end
    local first, deeper = Dungeon.waves(1, 0), Dungeon.waves(5, 0)
    assertEqual(#deeper[1], #first[1] + 1, "one more on the next floor")
end)

test("The swordswoman knows whether you have met", function()
    local boss = Dungeon.bossOf(3)
    local words = boss.words
    assert(words ~= nil, "she can speak")
    assertEqual(Dungeon.greeting(boss, 12, 0), words.first, "nobody has come this far")
    assertEqual(Dungeon.greeting(boss, 12, 10), words.first, "they fell before her door")
    assertEqual(Dungeon.greeting(boss, 12, 11), words.again, "they fell to her")
    assertEqual(Dungeon.greeting(boss, 12, 12), words.beaten, "they have beaten her")
    assertEqual(Dungeon.greeting(boss, 24, 11), words.beaten, "further down in the same run")
    assertEqual(Dungeon.greeting(Dungeon.bossOf(1), 4, 4), nil, "a machine says nothing")
end)

test("Further down they last longer and hit harder", function()
    for floor = 1, 8 do
        local now, later = Dungeon.strength(floor), Dungeon.strength(floor + 1)
        assert(later.health > now.health and later.damage > now.damage, `floor {floor}`)
        local small = Dungeon.machine({ type = "Scavenger", variant = "Small" }, floor)
        local next = Dungeon.machine({ type = "Scavenger", variant = "Small" }, floor + 1)
        assert(next.health > small.health and next.level > small.level, `floor {floor}`)
        assert(small.detectRange > 200 and small.leashRange > 200, "they come for you")
        local boss = Dungeon.bossOf(1)
        local body, moves = Dungeon.bossBody(boss, floor)
        local harder, stronger = Dungeon.bossBody(boss, floor + 1)
        assert(harder.health > body.health and stronger[1].damage > moves[1].damage, `boss on {floor}`)
    end
    local first, moves = Dungeon.bossBody(Dungeon.bossOf(1), 1)
    assertEqual(first.health, Dungeon.bossOf(1).health, "as written down")
    assertEqual(moves[1].damage, Dungeon.bossOf(1).moves[1].damage, "its moves too")
    local far = Dungeon.strength(10000)
    assert(far.health <= 12 and far.damage <= 4, "never without end")
end)

test("The path never turns back on itself", function()
    for heading = -1, 1 do
        local seen: { [number]: boolean } = {}
        for roll = 0, 0.999, 0.01 do
            local turn = Dungeon.turn(heading, roll, false)
            assert(turn >= -1 and turn <= 1, "left, on, or right")
            assert(math.abs(heading + turn) <= 1, `heading {heading} turned {turn}`)
            seen[turn] = true
            local after = Dungeon.turn(heading, roll, true)
            assert(after ~= 0 and math.abs(heading + after) <= 1, `heading {heading} left a boss by {after}`)
        end
        assert(seen[0], "straight on is always possible")
        assert(seen[1] or seen[-1], "and so is a turn")
    end
end)

test("More rooms count first, then the time", function()
    local best = Dungeon.new()
    assertEqual(Dungeon.record(best, { rooms = 0, seconds = 0 }), false, "nothing cleared is no best")
    assertEqual(Dungeon.record(best, { rooms = 4, seconds = 300 }), true, "the first")
    assertEqual(Dungeon.record(best, { rooms = 4, seconds = 310 }), false, "slower")
    assertEqual(Dungeon.record(best, { rooms = 4, seconds = 250.7 }), true, "faster")
    assertEqual(Dungeon.record(best, { rooms = 3, seconds = 10 }), false, "fewer")
    assertEqual(Dungeon.record(best, { rooms = 5, seconds = 900 }), true, "more")
    assertEqual(best.rooms, 5, "written down")
    assertEqual(best.seconds, 900, "with its time")
end)

test("Rests, times and counts", function()
    assertEqual(Dungeon.rested(20, 100, 0.5), 60, "half of what is lost")
    assertEqual(Dungeon.rested(100, 100, 0.5), 100, "nothing lost")
    assertEqual(Dungeon.time(0), "0:00", "nothing")
    assertEqual(Dungeon.time(462.8), "7:42", "minutes")
    assertEqual(Dungeon.time(3729), "1:02:09", "hours")
    assertEqual(Dungeon.time(-3), "0:00", "never less")
    assertEqual(Dungeon.count(1), "1 room", "one")
    assertEqual(Dungeon.count(12), "12 rooms", "twelve")
end)

test("The best run is saved, and nonsense isn't", function()
    local data = PlayerDataSchema.sanitize({ SchemaVersion = 7 })
    assertEqual(data.Dungeon.rooms, 0, "an older save has made none")
    local kept = PlayerDataSchema.sanitize({ Dungeon = { rooms = 9, seconds = 512.6, runs = 3 } })
    assertEqual(kept.Dungeon.rooms, 9, "kept")
    assertEqual(kept.Dungeon.seconds, 512, "whole seconds")
    assertEqual(kept.Dungeon.runs, 3, "kept")
    assertEqual(kept.Dungeon.day, 0, "an older save has its first double pay to come")
    local bad = PlayerDataSchema.sanitize({ Dungeon = { rooms = -1, seconds = "x", runs = 0 / 0 } })
    assertEqual(bad.Dungeon.rooms + bad.Dungeon.seconds + bad.Dungeon.runs, 0, "thrown away")
end)

test("The first run of a day pays double", function()
    local best = Dungeon.new()
    assertEqual(Dungeon.paysDouble(best, 20815), true, "never been down")
    best.day = 20815
    assertEqual(Dungeon.paysDouble(best, 20815), false, "had it today")
    assertEqual(Dungeon.paysDouble(best, 20816), true, "tomorrow again")
end)

test("Champions are weaker than any boss, and have what they need", function()
    for _, champion in Dungeon.champions do
        assert(champion.health < Dungeon.bossOf(1).health, champion.name)
        assert(string.find(champion.twisted, "%%s") ~= nil, champion.name)
        assert(#champion.moves > 0 and champion.count == 1, champion.name)
        local size = RoomPlan.size(false)
        for _, move in champion.moves do
            assert(move.radius * 4 <= size.free + 1, `{champion.name}: {move.kind} reaches too far`)
            assert(move.speed * move.activeSeconds < size.free, `{champion.name}: runs into the wall`)
            local tall = champion.scale * (if champion.body == "Sentinel" then 11 else 4)
            assert(move.height + tall < size.high, `{champion.name}: jumps through the roof`)
        end
        for roll = 0, 0.99, 0.09 do
            local twist: Twists.TwistId? = Twists.draw(champion, {}, roll)
            assert(twist ~= nil and Twists.called(twist, champion) ~= champion.name, champion.name)
        end
    end
    assertEqual(Dungeon.champion(0).id, Dungeon.champions[1].id, "the first")
    assertEqual(Dungeon.champion(0.999).id, Dungeon.champions[#Dungeon.champions].id, "the last")
end)

TestHelpers.finish("Dungeon")
