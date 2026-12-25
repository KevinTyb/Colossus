--!strict

--[[
    Plays each area's music (Config/Music): a track, a stretch of silence, another
    track, Skyrim-style. Moving into an area with a different playlist fades the
    current track out and starts the new area's music after a short pause.
    Sounds play only on this player's client, in a "Music" SoundGroup.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local DayCycle = require(Shared:WaitForChild("World"):WaitForChild("DayCycle"))
local Music = require(Shared:WaitForChild("Config"):WaitForChild("Music"))

local AreaController = require(script.Parent.AreaController)

-- How long to wait for a track to load before skipping it.
local LOAD_TIMEOUT = 10
-- How long to wait for it before playing another of the playlist that has loaded.
local LOAD_PATIENCE = 1.5

local MusicController = {}

local group: SoundGroup? = nil
local sounds: { [string]: Sound } = {}
local current: Music.PlaylistId? = nil
local playing: Sound? = nil
-- How much of its playlist's volume the music plays at now (see MusicController.level).
local level = 1
local generation = 0
local rng = Random.new()

local function soundFor(track: Music.Track): Sound
    local existing: Sound? = sounds[track.id]
    if existing ~= nil then
        return existing
    end
    local sound = Instance.new("Sound")
    sound.Name = track.name
    sound.SoundId = track.id
    sound.Volume = 0
    sound.Looped = false
    sound.SoundGroup = group
    sound.Parent = SoundService
    sounds[track.id] = sound
    return sound
end

local function fadeOut(sound: Sound)
    local tween = TweenService:Create(sound, TweenInfo.new(Music.FadeOutSeconds), { Volume = 0 })
    tween.Completed:Connect(function()
        if sound ~= playing then
            sound:Stop()
        end
    end)
    tween:Play()
end

-- Any track of a playlist that can be played now.
local function loadedOf(playlist: Music.Playlist): Sound?
    for _, track in playlist.tracks do
        local sound: Sound? = sounds[track.id]
        if sound ~= nil and sound.IsLoaded and sound.TimeLength > 0 then
            return sound
        end
    end
    return nil
end

-- Waits `seconds`, returning false early if the playlist changed meanwhile.
local function waitWhile(seconds: number, mine: number): boolean
    local deadline = os.clock() + seconds
    while os.clock() < deadline do
        if generation ~= mine then
            return false
        end
        task.wait(0.25)
    end
    return generation == mine
end

local function run(playlistId: Music.PlaylistId, mine: number)
    local playlist = Music.playlists[playlistId]
    local delay = if playlist.continuous then 0 else Music.StartDelaySeconds
    if #playlist.tracks == 0 or not waitWhile(delay, mine) then
        return
    end
    local last: number? = nil
    while generation == mine do
        local index = Music.pickNext(#playlist.tracks, last, rng:NextNumber())
        local track = playlist.tracks[index]
        local from = if last == nil then track.from or 0 else 0
        last = index
        local sound = soundFor(track)
        local loadStart = os.clock()
        while not sound.IsLoaded and os.clock() - loadStart < LOAD_TIMEOUT and generation == mine do
            task.wait(0.25)
            local ready = if os.clock() - loadStart > LOAD_PATIENCE then loadedOf(playlist) else nil
            if ready ~= nil then
                sound, from = ready, 0
            end
        end
        if generation ~= mine then
            return
        end
        if sound.IsLoaded and sound.TimeLength > 0 then
            playing = sound
            sound.TimePosition = from
            sound.Volume = 0
            sound:Play()
            sound.TimePosition = from
            local fade = playlist.fadeIn or Music.FadeInSeconds
            TweenService:Create(sound, TweenInfo.new(fade), { Volume = playlist.volume * level }):Play()
            -- Fade out just before the end, so tracks never stop abruptly.
            if not waitWhile(math.max(0, sound.TimeLength - from - Music.FadeOutSeconds), mine) then
                return
            end
            playing = nil
            fadeOut(sound)
        else
            warn(`[MusicController] Couldn't load "{sound.Name}" ({sound.SoundId}); skipping it.`)
        end
        local gap = if playlist.continuous then 0.1 else Music.gap(rng:NextNumber())
        if not waitWhile(gap, mine) then
            return
        end
    end
end

local function switchTo(playlistId: Music.PlaylistId)
    if playlistId == current then
        return
    end
    current = playlistId
    generation += 1
    local old = playing
    playing = nil
    if old ~= nil then
        fadeOut(old)
    end
    task.spawn(run, playlistId, generation)
end

local area: Areas.AreaId? = nil
local night = false
local override: Music.PlaylistId? = nil

local function refresh()
    local depth = DayCycle.nightAt(DayCycle.clockAt(workspace:GetServerTimeNow()))
    local playlistId: Music.PlaylistId, isNight: boolean = Music.choose(area, depth, night)
    night = isNight
    switchTo(override or playlistId)
end

-- Plays `playlistId` instead of the area's music (a boss fight), or goes back to the
-- area's music when nil. With `startLevel` (0 to 1) it starts at only that much of its
-- volume (see MusicController.level).
function MusicController.override(playlistId: Music.PlaylistId?, startLevel: number?)
    if playlistId == override then
        return
    end
    override = playlistId
    level = startLevel or 1
    refresh()
end

-- Swells or sinks the overriding music to `share` (0 to 1) of its volume over `seconds`.
function MusicController.level(share: number, seconds: number)
    if share == level or override == nil or #Music.playlists[override].tracks == 0 then
        return
    end
    level = share
    local sound = playing
    if sound ~= nil then
        local volume = Music.playlists[override].volume * share
        TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = volume }):Play()
    end
end

-- Loads a playlist's tracks ahead of time, so that a scene's music starts on the moment.
function MusicController.prepare(playlistId: Music.PlaylistId)
    for _, track in Music.playlists[playlistId].tracks do
        soundFor(track)
    end
end

function MusicController.start()
    local soundGroup = Instance.new("SoundGroup")
    soundGroup.Name = "Music"
    soundGroup.Volume = 1
    soundGroup.Parent = SoundService
    group = soundGroup
    AreaController.onChanged(function(areaId)
        area = areaId
        refresh()
    end)
    -- Night falls (or the sun comes up) while you stand in the open valley.
    task.spawn(function()
        while true do
            task.wait(10)
            refresh()
        end
    end)
end

return MusicController
