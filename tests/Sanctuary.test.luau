--!strict

local Sanctuary = require("../src/shared/World/Sanctuary")
local SanctuarySongs = require("../src/shared/Config/SanctuarySongs")
local TestHelpers = require("./TestHelpers")
local WardenArena = require("../src/shared/World/WardenArena")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("It is far from the valley, and from the Warden's field", function()
    assert(Sanctuary.contains(Sanctuary.X, Sanctuary.Y + 3, Sanctuary.Z + Sanctuary.ArriveZ), "where you arrive")
    assert(not Sanctuary.contains(0, 0, 0), "not the valley")
    assert(not Sanctuary.contains(WardenArena.X, WardenArena.Y, WardenArena.Z), "not the field")
    assert(not WardenArena.contains(Sanctuary.X, Sanctuary.Y, Sanctuary.Z), "nor the other way about")
end)

test("The wall is 24 stones, eight for each song", function()
    assertEqual(#Sanctuary.stones, 24, "stones")
    local counts = { 0, 0, 0 }
    for _, stone in Sanctuary.stones do
        counts[stone.song] += 1
    end
    for song, count in counts do
        assertEqual(count, 8, `song {song}`)
    end
end)

test("Before its song a stone is the wrong way up; after it, it is right and flush", function()
    for i, stone in Sanctuary.stones do
        local before, after = Sanctuary.pose(stone, 0, 0), Sanctuary.pose(stone, 1, 0)
        assert(math.abs(math.abs(before.roll) - math.pi / 2) < 1e-6, `stone {i} is a quarter turn out`)
        assertEqual(before.out, 0, `stone {i} lies in the wall`)
        assert(math.abs(after.roll) < 1e-6 and after.out < 1e-6 and after.along == 0, `stone {i} is back in it`)
    end
end)

test("A stone is clear of the wall while it turns, and no two neighbours turn at once", function()
    local function turning(stone: Sanctuary.Stone, played: number): boolean
        local roll = Sanctuary.pose(stone, played, 0).roll
        return math.abs(roll) > 0.001 and math.abs(math.abs(roll) - math.pi / 2) > 0.001
    end
    for step = 0, 100 do
        local played = step / 100
        for _, stone in Sanctuary.stones do
            if not turning(stone, played) then
                continue
            end
            assert(Sanctuary.pose(stone, played, 0).out > Sanctuary.StoneDepth, "out of the wall")
            for _, other in Sanctuary.stones do
                local near = math.abs(other.column - stone.column) + math.abs(other.row - stone.row) == 1
                if near and other.song == stone.song then
                    assert(not turning(other, played), "its neighbour waits")
                end
            end
        end
    end
end)

test("The doorway opens: four stones slide clear of it, and the rest stay", function()
    local wide, high = Sanctuary.door()
    local slid = 0
    for _, stone in Sanctuary.stones do
        local pose = Sanctuary.pose(stone, 1, 1)
        local x = stone.x + pose.along
        local inside = math.abs(x) < wide / 2 and stone.y < high
        assert(not inside, "nothing is left in the doorway")
        if pose.along ~= 0 then
            slid += 1
            assert(pose.out > Sanctuary.StoneDepth, "in front of the others")
            assert(math.abs(x) + Sanctuary.StoneSize / 2 <= Sanctuary.wallWidth() / 2 + 0.001, "still on the wall")
        end
    end
    assertEqual(slid, 4, "stones that slide")
end)

test("The golden lines stay on their stones and lead away from the doorway", function()
    local half = Sanctuary.StoneSize / 2
    local all = 0
    for i, stone in Sanctuary.stones do
        local lines = Sanctuary.lines(stone)
        assert(#lines >= 1, `stone {i} has a line`)
        all += #lines
        for _, line in lines do
            for _, way in { -0.5, 0.5 } do
                local x = line.x + math.cos(line.angle) * line.length * way
                local y = line.y + math.sin(line.angle) * line.length * way
                assert(math.abs(x) < half and math.abs(y) < half, `a line of stone {i} stays on it`)
            end
        end
    end
    assert(all > 48, "enough of them to be feathers")
end)

test("The three songs grow, and the last is the first two run together", function()
    local songs = SanctuarySongs.songs
    assertEqual(#songs, 3, "songs")
    assertEqual(#songs[1].notes, 4, "the first")
    assertEqual(#songs[2].notes, 5, "the second")
    assertEqual(#songs[3].notes, 7, "the third")
    for i = 1, 4 do
        assertEqual(songs[3].notes[i], songs[1].notes[i], "it begins like the first")
    end
    for i = 1, 5 do
        assertEqual(songs[3].notes[i + 2], songs[2].notes[i], "and ends like the second")
    end
    for _, song in songs do
        for _, note in song.notes do
            assert(SanctuarySongs.blades[note] ~= nil, "every note has a blade")
        end
    end
end)

test("Every blade has a note, a colour and a sign of its own", function()
    local colors: { [string]: boolean } = {}
    for i, blade in SanctuarySongs.blades do
        assert(colors[blade.color] == nil, `blade {i} has its own colour`)
        colors[blade.color] = true
        local before = SanctuarySongs.blades[i - 1]
        assert(before == nil or blade.pitch > before.pitch, "higher from left to right")
        for _, stroke in blade.sign do
            assertEqual(#stroke, 4, "a stroke goes from one point to another")
        end
    end
end)

test("Playing a song back, note by note", function()
    assertEqual(SanctuarySongs.answer(1, 0, 3), "Right", "the first note")
    assertEqual(SanctuarySongs.answer(1, 1, 4), "Wrong", "not the second")
    assertEqual(SanctuarySongs.answer(1, 3, 3), "Done", "the last")
end)

test("The server only believes the real song", function()
    assert(SanctuarySongs.matches(1, { 3, 5, 4, 3 }), "the first song")
    assert(not SanctuarySongs.matches(2, { 3, 5, 4, 3 }), "not the second")
    assert(not SanctuarySongs.matches(1, { 3, 5, 4 }), "not all of it")
    assert(not SanctuarySongs.matches(1, { 3, 5, 4, 3, 1 }), "too much")
    assert(not SanctuarySongs.matches(9, { 3 }), "no such song")
    assert(not SanctuarySongs.matches("1", { 3, 5, 4, 3 }), "not a number")
    assert(not SanctuarySongs.matches(1, "3543"), "not a list")
end)

TestHelpers.finish("Sanctuary")
