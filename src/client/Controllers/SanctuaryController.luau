--!strict

--[[
    The sanctuary on this screen (M4, docs 18-Echo.md): its own morning instead of the valley's
    sky, the clouds under it, the crystal, the wall that shifts, and Echo asleep behind it.

    Everything that depends on what you have done is built here and not on the server, because
    each player has their own: the wall stands as far open as the songs you have played back.
    The songs are played on CrystalSong; the server (SanctuaryService) takes you here behind a
    black screen, and says which songs are done.

    Being here at all is what turns it on, so leaving in any way brings the valley back.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Sanctuary = require(Shared:WaitForChild("World"):WaitForChild("Sanctuary"))
local SanctuarySongs = require(Shared:WaitForChild("Config"):WaitForChild("SanctuarySongs"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local BlackScreen = require(script.Parent.BlackScreen)
local Cinematic = require(script.Parent.Cinematic)
local CrystalSong = require(script.Parent.CrystalSong)
local EchoAsleep = require(script.Parent.EchoAsleep)
local MusicController = require(script.Parent.MusicController)
local PlayerControls = require(script.Parent.PlayerControls)
local SanctuaryCrystal = require(script.Parent.SanctuaryCrystal)
local SanctuarySky = require(script.Parent.SanctuarySky)
local SanctuaryWall = require(script.Parent.SanctuaryWall)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)
local WeatherController = require(script.Parent.WeatherController)

local hex = Color3.fromHex
local SONG_FLAGS: { PlayerFlags.FlagId } = { "SanctuarySong1", "SanctuarySong2", "SanctuarySong3" }

-- The first hour of a morning that never gets any later.
local MORNING: WeatherController.Look = {
    brightness = 2.5,
    exposure = 0.12,
    ambient = hex("#93849A"),
    outdoor = hex("#C8B4BA"),
    atmosphereColor = hex("#FFE3C8"),
    decay = hex("#E9A89C"),
    density = 0.3,
    haze = 2,
    clock = 6.7,
}
-- How long a song's stones take to turn, and the doorway to open.
local TURN_SECONDS, OPEN_SECONDS = 5, 4.5
-- The crystal hums its next song to itself when you are this near, this often.
local HUM_DISTANCE, HUM_SECONDS = 34, 16
local PLAY_DISTANCE = 15
-- How loud the music is while you play.
local HUSHED = 0.2
-- How long to wait for the place to be there, for the server to agree about a song, and how
-- long the look round it takes.
local ARRIVE_SECONDS, ANSWER_SECONDS = 6, 3
local LOOK_SECONDS = 7.5

local SanctuaryController = {}

type Here = {
    floor: CFrame,
    sky: SanctuarySky.Sky,
    crystal: SanctuaryCrystal.Crystal,
    wall: SanctuaryWall.Wall,
    echo: EchoAsleep.Echo,
    prompt: ProximityPrompt,
    -- How far each song has worked on the wall, and how far the doorway is open.
    played: { number },
    opened: number,
    reverb: Enum.ReverbType,
    humAt: number,
}

local here: Here? = nil
local songRemote: RemoteEvent? = nil
local playing = false
-- Whether this player has looked round it since they joined.
local seen = false

local function tagged(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

local function songsPlayed(): number
    local state = StateController.get()
    local count = 0
    for _, flag: PlayerFlags.FlagId in SONG_FLAGS do
        if state == nil or state.flags[flag] ~= true then
            break
        end
        count += 1
    end
    return count
end

local function nextSong(): number?
    local index = songsPlayed() + 1
    if index > #SanctuarySongs.songs then
        return nil
    end
    return index
end

local function settled(place: Here): boolean
    local count = songsPlayed()
    for i, share in place.played do
        if i <= count and share < 1 then
            return false
        end
    end
    return count < #SONG_FLAGS or place.opened > 0.35
end

local function look(): WeatherController.Look
    return MORNING
end

local function enter(floor: CFrame): Here
    local sky = SanctuarySky.build(floor)
    local crystal = SanctuaryCrystal.build(floor, sky.folder)
    local wall = SanctuaryWall.build(floor, sky.folder)
    -- Facing the doorway.
    local perch = floor * CFrame.new(0, 0, Sanctuary.EchoZ) * CFrame.Angles(0, math.pi, 0)
    local echo = EchoAsleep.build(perch, sky.folder)
    local holder = Instance.new("Part")
    holder.Name = "CrystalPrompt"
    holder.Anchored = true
    holder.CanCollide = false
    holder.CanTouch = false
    holder.CanQuery = false
    holder.Transparency = 1
    holder.Size = Vector3.one
    holder.CFrame = floor * CFrame.new(0, 4.5, 2)
    holder.Parent = sky.folder
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Play the crystal"
    prompt.ObjectText = "The song crystal"
    prompt.MaxActivationDistance = PLAY_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.Parent = holder
    -- As you left it.
    local count = songsPlayed()
    local played: { number } = {}
    for i in SONG_FLAGS do
        played[i] = if i <= count then 1 else 0
    end
    local opened = if count == #SONG_FLAGS then 1 else 0
    SanctuaryWall.update(wall, played, opened, true)
    local reverb = SoundService.AmbientReverb
    SoundService.AmbientReverb = Enum.ReverbType.Auditorium
    WeatherController.setRealm(look)
    MusicController.override("Sanctuary")
    MusicController.level(1, 1)
    local place: Here = {
        floor = floor,
        sky = sky,
        crystal = crystal,
        wall = wall,
        echo = echo,
        prompt = prompt,
        played = played,
        opened = opened,
        reverb = reverb,
        humAt = os.clock() + LOOK_SECONDS,
    }
    prompt.Triggered:Connect(function()
        local remote = songRemote
        if playing or remote == nil then
            return
        end
        playing = true
        prompt.Enabled = false
        MusicController.level(HUSHED, 1.2)
        CrystalSong.play({
            crystal = crystal,
            floor = floor,
            next = nextSong,
            send = function(index: number, notes: { number }): boolean
                remote:FireServer(index, notes)
                local deadline = os.clock() + ANSWER_SECONDS
                while songsPlayed() < index and os.clock() < deadline do
                    task.wait()
                end
                return songsPlayed() >= index
            end,
            settled = function(): boolean
                return settled(place)
            end,
        })
        playing = false
        prompt.Enabled = true
        if here == place then
            MusicController.level(1, 3)
            place.humAt = os.clock() + HUM_SECONDS
        end
    end)
    return place
end

local function leave(place: Here)
    WeatherController.setRealm(nil)
    MusicController.override(nil)
    SoundService.AmbientReverb = place.reverb
    SanctuarySky.destroy(place.sky)
end

-- The stones follow the songs, one song after another, and then the doorway opens.
local function updateWall(place: Here, dt: number)
    local count = songsPlayed()
    local moved = false
    for i in SONG_FLAGS do
        local share = place.played[i]
        if i <= count and share < 1 then
            if share == 0 then
                SoundPlayer.play(Sfx.sanctuary.shift, place.wall.origin.Position)
            end
            place.played[i] = math.min(share + dt / TURN_SECONDS, 1)
            moved = true
            break
        end
    end
    if not moved and count == #SONG_FLAGS and place.opened < 1 then
        if place.opened == 0 then
            SoundPlayer.play(Sfx.sanctuary.opened, place.wall.origin.Position)
            SoundPlayer.play(Sfx.sanctuary.shift, place.wall.origin.Position)
        end
        place.opened = math.min(place.opened + dt / OPEN_SECONDS, 1)
        moved = true
    end
    if moved then
        SanctuaryWall.update(place.wall, place.played, place.opened)
    end
end

-- When you come near it, it plays you what it wants to hear.
local function hum(place: Here, root: BasePart)
    local index = nextSong()
    if index == nil or playing or Cinematic.isPlaying() or os.clock() < place.humAt then
        return
    end
    if (root.Position - place.floor.Position).Magnitude > HUM_DISTANCE then
        return
    end
    place.humAt = os.clock() + HUM_SECONDS
    local song = SanctuarySongs.songs[index]
    task.spawn(function()
        local began = os.clock()
        for i, note in song.notes do
            SanctuaryCrystal.strike(place.crystal, note, 0.55)
            while os.clock() < began + i * song.beat do
                task.wait()
                if here ~= place or playing then
                    return
                end
            end
        end
    end)
end

local function offerEcho(there: boolean)
    local mark = tagged("SanctuaryEcho")
    local prompt = if mark ~= nil then mark:FindFirstChildOfClass("ProximityPrompt") else nil
    if prompt ~= nil and prompt.Enabled ~= there then
        prompt.Enabled = there
    end
end

local function update(dt: number)
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local floor = tagged("SanctuaryFloor")
    local on = false
    if floor ~= nil and root ~= nil and root:IsA("BasePart") then
        local at = root.Position
        on = Sanctuary.contains(at.X, at.Y, at.Z)
    end
    if not on or floor == nil or root == nil or not root:IsA("BasePart") then
        local place = here
        if place ~= nil then
            here = nil
            leave(place)
        end
        return
    end
    local place = here or enter(floor.CFrame)
    here = place
    updateWall(place, dt)
    SanctuaryCrystal.update(place.crystal, dt)
    EchoAsleep.update(place.echo)
    hum(place, root)
    offerEcho(place.opened >= 1)
    local camera = workspace.CurrentCamera
    if camera ~= nil then
        SanctuarySky.follow(place.sky, camera.CFrame.Position, floor.Position.Y)
    end
end

-- From high over the arch, down behind you: all of it, once.
local function lookRound(floor: CFrame, root: BasePart)
    local shot = Cinematic.begin()
    if shot == nil then
        BlackScreen.fade(false)
        return
    end
    local feet = floor:PointToObjectSpace(root.Position)
    local function smooth(from: number, to: number, x: number): number
        local k = math.clamp((x - from) / (to - from), 0, 1)
        return k * k * (3 - 2 * k)
    end
    shot:follow(function(elapsed: number): CFrame
        local t = elapsed / LOOK_SECONDS
        local on, down = smooth(0, 0.85, t), smooth(0.3, 1, t)
        local eye = Vector3.new(feet.X * down, 50 - 41 * down, 122 - (122 - feet.Z - 12.5) * on)
        local at = Vector3.new(0, 20 - 15 * down, -40)
        return CFrame.lookAt(floor * eye, floor * at)
    end)
    BlackScreen.fade(false)
    shot:wait(LOOK_SECONDS)
    shot:finish()
end

local function arrive()
    local deadline = os.clock() + ARRIVE_SECONDS
    while here == nil and os.clock() < deadline do
        task.wait(0.05)
    end
    -- A moment more in the dark, for the last of the storm to be out of your ears.
    task.wait(0.8)
    local place = here
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if seen or place == nil or root == nil or not root:IsA("BasePart") then
        BlackScreen.fade(false)
        return
    end
    seen = true
    lookRound(place.floor, root)
end

function SanctuaryController.start(remotes: Folder)
    songRemote = remotes:WaitForChild(Remotes.SanctuarySong) :: RemoteEvent
    local event = remotes:WaitForChild(Remotes.Sanctuary) :: RemoteEvent
    event.OnClientEvent:Connect(function(kind: unknown)
        if kind == "Enter" or kind == "Leave" then
            PlayerControls.setEnabled(false)
            BlackScreen.fade(true)
        elseif kind == "Arrived" then
            arrive()
            PlayerControls.setEnabled(true)
        elseif kind == "Left" then
            -- A moment for the valley's sky to be back.
            task.wait(0.4)
            BlackScreen.fade(false)
            PlayerControls.setEnabled(true)
        end
    end)
    RunService.Heartbeat:Connect(update)
end

return SanctuaryController
