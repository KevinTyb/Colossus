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

local MusicController = {}

local group: SoundGroup? = nil
local sounds: { [string]: Sound } = {}
local current: Music.PlaylistId? = nil
local playing: Sound? = nil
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
    if #playlist.tracks == 0 or not waitWhile(Music.StartDelaySeconds, mine) then
        return
    end
    local last: number? = nil
    while generation == mine do
        local index = Music.pickNext(#playlist.tracks, last, rng:NextNumber())
        last = index
        local sound = soundFor(playlist.tracks[index])
        local loadStart = os.clock()
        while not sound.IsLoaded and os.clock() - loadStart < LOAD_TIMEOUT and generation == mine do
            task.wait(0.25)
        end
        if generation ~= mine then
            return
        end
        if sound.IsLoaded and sound.TimeLength > 0 then
            playing = sound
            sound.TimePosition = 0
            sound.Volume = 0
            sound:Play()
            TweenService:Create(sound, TweenInfo.new(Music.FadeInSeconds), { Volume = playlist.volume }):Play()
            -- Fade out just before the end, so tracks never stop abruptly.
            if not waitWhile(math.max(0, sound.TimeLength - Music.FadeOutSeconds), mine) then
                return
            end
            playing = nil
            fadeOut(sound)
        else
            warn(`[MusicController] Couldn't load "{sound.Name}" ({sound.SoundId}); skipping it.`)
        end
        if not waitWhile(Music.gap(rng:NextNumber()), mine) then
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

function MusicController.start()
    local soundGroup = Instance.new("SoundGroup")
    soundGroup.Name = "Music"
    soundGroup.Volume = 1
    soundGroup.Parent = SoundService
    group = soundGroup
    local area: Areas.AreaId? = nil
    local night = false
    local function refresh()
        local depth = DayCycle.nightAt(DayCycle.clockAt(workspace:GetServerTimeNow()))
        local playlistId: Music.PlaylistId, isNight: boolean = Music.choose(area, depth, night)
        night = isNight
        switchTo(playlistId)
    end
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
