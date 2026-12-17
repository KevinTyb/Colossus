--!strict

--[[
    Area music, in the spirit of Skyrim: each area has a small playlist of calm tracks
    that fits its mood. A track plays, then a stretch of silence, then another track,
    so the music comes and goes instead of looping. Moving into another area fades the
    current track out and the new area's music in.

    Tracks must be audio this game may use: Roblox's own licensed music from the
    Creator Store, or audio uploaded under Kevin's account. An empty playlist is silent.
    `id` is a "rbxassetid://<number>" content id.
]]

local Areas = require("../World/Areas")

export type PlaylistId = "Valley" | "Camp" | "Grove" | "Quarry" | "Caverns" | "Basin" | "Ruins"

export type Track = { id: string, name: string }

export type Playlist = {
    -- 0 to 1, before the player's own volume.
    volume: number,
    tracks: { Track },
}

local function playlist(volume: number, tracks: { Track }): Playlist
    for _, track in tracks do
        table.freeze(track)
    end
    return table.freeze({ volume = volume, tracks = table.freeze(tracks) })
end

local playlists: { [PlaylistId]: Playlist } = {
    -- Open valley between areas: calm travel.
    Valley = playlist(0.35, {}),
    -- Restorer's Camp: warm and safe.
    Camp = playlist(0.35, {}),
    -- Forgotten Grove: gentle and magical.
    Grove = playlist(0.35, {}),
    -- Ironwood Quarry: earthy, a little tense.
    Quarry = playlist(0.35, {}),
    -- Luminous Caverns: deep, mysterious, crystalline.
    Caverns = playlist(0.4, {}),
    -- Guardian's Basin: vast and ancient.
    Basin = playlist(0.35, {}),
    -- Sentinel Ruins: ancient danger.
    Ruins = playlist(0.35, {}),
}
table.freeze(playlists)

local byArea: { [Areas.AreaId]: PlaylistId } = {
    Camp = "Camp",
    Grove = "Grove",
    Quarry = "Quarry",
    Caverns = "Caverns",
    Basin = "Basin",
    Ruins = "Ruins",
    -- The sealed Archive shares the open valley's music until it opens in M4.
    Complex = "Valley",
}
table.freeze(byArea)

local Music = {
    FadeOutSeconds = 3,
    FadeInSeconds = 4,
    -- Silence between tracks, picked at random in this range.
    GapMinSeconds = 25,
    GapMaxSeconds = 60,
    -- Silence before the first track after arriving somewhere new.
    StartDelaySeconds = 2,
}

Music.playlists = playlists

-- The playlist for an area, or the open valley's when the player is between areas.
function Music.forArea(areaId: Areas.AreaId?): PlaylistId
    if areaId == nil then
        return "Valley"
    end
    return byArea[areaId] or "Valley"
end

-- The next track's index (1..count) from a roll in [0, 1), never repeating `last` when there's a choice.
function Music.pickNext(count: number, last: number?, roll: number): number
    if count <= 1 then
        return 1
    end
    if last == nil then
        return math.clamp(math.floor(roll * count) + 1, 1, count)
    end
    -- Choose among the other count - 1 tracks.
    local index = math.clamp(math.floor(roll * (count - 1)) + 1, 1, count - 1)
    return if index >= last then index + 1 else index
end

-- Seconds of silence after a track, from a roll in [0, 1).
function Music.gap(roll: number): number
    return Music.GapMinSeconds + (Music.GapMaxSeconds - Music.GapMinSeconds) * math.clamp(roll, 0, 1)
end

return table.freeze(Music)
