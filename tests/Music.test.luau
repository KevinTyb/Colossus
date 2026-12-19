--!strict

local Music = require("../src/shared/Config/Music")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Every area has a playlist, and the open valley has its own", function()
    for _, id in { "Camp", "Grove", "Quarry", "Caverns", "Basin", "Ruins", "Complex" } do
        local playlistId: Music.PlaylistId = Music.forArea(id :: any)
        assert(Music.playlists[playlistId] ~= nil, `{id} has music`)
    end
    assertEqual(Music.forArea(nil), "Valley", "between areas")
    assertEqual((Music.choose(nil, 1, false)), "ValleyNight", "the open valley at night")
    assertEqual((Music.choose("Camp", 1, false)), "Camp", "areas keep their own music at night")
    assertEqual((Music.choose(nil, 0.5, true)), "ValleyNight", "stays on through the edge of dusk")
    assertEqual((Music.choose(nil, 0.5, false)), "Valley", "not on yet at the edge of dusk")
    assertEqual(Music.forArea("Caverns"), "Caverns", "the Caverns have their own")
end)

test("Playlists hold valid tracks and volumes", function()
    for id, playlist in Music.playlists do
        assert(playlist.volume > 0 and playlist.volume <= 1, `{id} volume`)
        for _, track in playlist.tracks do
            assert(string.match(track.id, "^rbxassetid://%d+$") ~= nil, `{id}: bad id {track.id}`)
            assert(track.name ~= "", `{id}: track needs a name`)
        end
    end
end)

test("The next track never repeats the last one when there's a choice", function()
    for last = 1, 3 do
        for i = 0, 99 do
            local index = Music.pickNext(3, last, i / 100)
            assert(index >= 1 and index <= 3, "in range")
            assert(index ~= last, `repeated {last}`)
        end
    end
    assertEqual(Music.pickNext(1, 1, 0.5), 1, "one track repeats")
    local seen: { [number]: boolean } = {}
    for i = 0, 99 do
        seen[Music.pickNext(3, nil, i / 100)] = true
    end
    assert(seen[1] and seen[2] and seen[3], "every track can come first")
end)

test("Gaps between tracks stay in range", function()
    assertEqual(Music.gap(0), Music.GapMinSeconds, "shortest")
    assertEqual(Music.gap(1), Music.GapMaxSeconds, "longest")
    assert(Music.gap(0.5) > Music.GapMinSeconds and Music.gap(0.5) < Music.GapMaxSeconds, "between")
end)

TestHelpers.finish("Music")
