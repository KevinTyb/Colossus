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
