--!strict

--[[
    Area music, in the spirit of Skyrim: each area has a small playlist of calm tracks
    that fits its mood. A track plays, then a stretch of silence, then another track,
    so the music comes and goes instead of looping. Moving into another area fades the
    current track out and the new area's music in.

    Tracks must be audio this game may use: Roblox's own licensed music from the
    Creator Store, or audio uploaded under Kevin's account. An empty playlist is silent.
    `id` is a "rbxassetid://<number>" content id.

    Current picks (Dec 2026) are all from APMOfficial, Roblox's licensed APM Music
    catalogue, chosen from their descriptions: listen in game and swap any that don't fit.
]]

local Areas = require("../World/Areas")

export type PlaylistId =
    "Valley"
    | "ValleyNight"
    | "Camp"
    | "Grove"
    | "Quarry"
    | "Caverns"
    | "Basin"
    | "Ruins"
    | "GateLion"
    | "GateLionRage"

export type Track = { id: string, name: string }

export type Playlist = {
    -- 0 to 1, before the player's own volume.
    volume: number,
    tracks: { Track },
    -- Boss music: starts at once and plays track after track with no silence between.
    continuous: boolean,
}

local function playlist(volume: number, tracks: { Track }, continuous: boolean?): Playlist
    for _, track in tracks do
        table.freeze(track)
    end
    return table.freeze({ volume = volume, tracks = table.freeze(tracks), continuous = continuous == true })
end

local playlists: { [PlaylistId]: Playlist } = {
    -- Open valley between areas: calm travel.
    Valley = playlist(0.35, {
        { id = "rbxassetid://9042589078", name = "Summer Dawn (Minimal Mix)" },
        { id = "rbxassetid://1842309499", name = "Eventide" },
        { id = "rbxassetid://9039607276", name = "A Break in the Clouds" },
    }),
    -- Open valley at night: slow, hushed, starlit (reuses the calmest picks; swap freely).
    ValleyNight = playlist(0.3, {
        { id = "rbxassetid://1842309499", name = "Eventide" },
        { id = "rbxassetid://1842361805", name = "Twilight Blue" },
        { id = "rbxassetid://1842288846", name = "At Peace" },
        { id = "rbxassetid://9043585156", name = "Fragility (a)" },
    }),
    -- Restorer's Camp: warm and safe.
    Camp = playlist(0.35, {
        { id = "rbxassetid://9039606996", name = "The Old Patchwork Quilt" },
        { id = "rbxassetid://9039606744", name = "Awaiting the Rose to Bloom" },
        { id = "rbxassetid://1842361805", name = "Twilight Blue" },
    }),
    -- Forgotten Grove: gentle and magical.
    Grove = playlist(0.35, {
        { id = "rbxassetid://9039607579", name = "Moss in the Church Walls" },
        { id = "rbxassetid://9039607250", name = "Two Birds in Flight" },
        { id = "rbxassetid://1839883317", name = "Mystical Nature" },
    }),
    -- Ironwood Quarry: earthy, a little tense.
    Quarry = playlist(0.35, {
        { id = "rbxassetid://9043587227", name = "The Investigation (c)" },
        { id = "rbxassetid://9043586313", name = "The Missing (b)" },
        { id = "rbxassetid://9043586295", name = "The Missing (c)" },
    }),
    -- Luminous Caverns: deep, mysterious, crystalline.
    Caverns = playlist(0.4, {
        { id = "rbxassetid://9043585156", name = "Fragility (a)" },
        { id = "rbxassetid://9040208531", name = "Majestic Power (e)" },
        { id = "rbxassetid://9039607570", name = "Driving under Rain" },
    }),
    -- Guardian's Basin: vast and ancient.
    Basin = playlist(0.35, {
        { id = "rbxassetid://9045755390", name = "Still Time to Reflect (c)" },
        { id = "rbxassetid://9039607934", name = "Remembering Your Friends" },
        { id = "rbxassetid://1842288846", name = "At Peace" },
    }),
    -- Sentinel Ruins: ancient danger.
    Ruins = playlist(0.35, {
        { id = "rbxassetid://9043585865", name = "The Monster in You (b)" },
        { id = "rbxassetid://9043585893", name = "Night Search (b)" },
        { id = "rbxassetid://9043585888", name = "Guilty (c)" },
    }),
    -- The Gate Lion fight, phase 1 and phase 2 (played over the area's music while you
    -- fight). Empty, so silent, until Kevin picks the orchestral tracks.
    GateLion = playlist(0.55, {}, true),
    GateLionRage = playlist(0.6, {}, true),
}
table.freeze(playlists)

local byArea: { [Areas.AreaId]: PlaylistId } = {
    Camp = "Camp",
    Grove = "Grove",
    Quarry = "Quarry",
    Caverns = "Caverns",
    Basin = "Basin",
    Ruins = "Ruins",
    Complex = "Valley",
    -- The stair down to the Vault: the Caverns' dark music for now.
    Vault = "Caverns",
    -- The Gate Lion's Undercroft: the Caverns' music until the fight has its own.
    Undercroft = "Caverns",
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

-- The open valley's music switches to its night playlist once night is this deep
-- (DayCycle.nightAt), and back once it falls below NightOffAt, so dusk doesn't flicker it.
Music.NightOnAt = 0.6
Music.NightOffAt = 0.35

-- The playlist to play: the area's, with the valley's night music after dark. `wasNight`
-- is whether the night music was already on.
function Music.choose(areaId: Areas.AreaId?, night: number, wasNight: boolean): (PlaylistId, boolean)
    local isNight = if wasNight then night > Music.NightOffAt else night >= Music.NightOnAt
    local playlistId: PlaylistId = Music.forArea(areaId)
    if playlistId == "Valley" and isNight then
        local nightMusic: PlaylistId = "ValleyNight"
        return nightMusic, isNight
    end
    return playlistId, isNight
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
