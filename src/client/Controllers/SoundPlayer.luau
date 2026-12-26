--!strict

--[[
    Plays one-off sound effects from Config/Sfx in the world, on this client only.

    A sound follows the part it is played on (an enemy's body, a player's arm), or
    stays at a point, unless it is one that is heard everywhere. If it has more than one
    recording, no two plays in a row use the same one. Each play gets its own Sound, which is cleaned up when it ends,
    so overlapping plays never cut each other off. Sounds far from the camera are
    skipped. All of them go through an "Effects" SoundGroup, so one volume controls
    them all.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Recordings = require(Shared:WaitForChild("Config"):WaitForChild("Recordings"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = {}

-- A sound that is cut short fades over its last fifth, within these (seconds).
local FADE_LEAST, FADE_MOST = 0.12, 0.7

local group: SoundGroup? = nil
local rng = Random.new()
-- Which recording of each sound was played last.
local lastPlayed: { [Sfx.Sound]: number } = {}

local function effectsGroup(): SoundGroup
    local existing = group
    if existing ~= nil then
        return existing
    end
    local created = Instance.new("SoundGroup")
    created.Name = "Effects"
    created.Volume = 1
    created.Parent = SoundService
    group = created
    return created
end

local function heardFrom(position: Vector3, s: Sfx.Sound): boolean
    local camera = workspace.CurrentCamera
    return camera == nil or (camera.CFrame.Position - position).Magnitude <= s.maxDistance
end

-- Plays `s` on `at`: a part (the sound follows it) or a point in the world.
-- `volumeScale` makes it louder or quieter, and `pitchScale` higher or lower, for this play only.
function SoundPlayer.play(s: Sfx.Sound, at: BasePart | Vector3, volumeScale: number?, pitchScale: number?): Sound?
    local position = if typeof(at) == "Vector3" then at else (at :: BasePart).Position
    if not s.everywhere and not heardFrom(position, s) then
        return nil
    end
    local id, which = Sfx.recordingFor(s, lastPlayed[s], rng:NextNumber())
    lastPlayed[s] = which
    local sound = Instance.new("Sound")
    sound.SoundId = id
    local volume, from = Sfx.playing(s, id, rng:NextNumber())
    sound.Volume = volume * (volumeScale or 1)
    sound.TimePosition = from
    sound.PlaybackSpeed = Sfx.pitchFor(s, rng:NextNumber()) * (pitchScale or 1)
    sound.RollOffMode = Enum.RollOffMode.InverseTapered
    sound.RollOffMinDistance = s.minDistance
    sound.RollOffMaxDistance = s.maxDistance
    sound.SoundGroup = effectsGroup()

    local holder: Instance
    if s.everywhere then
        sound.Parent = SoundService
        holder = sound
    elseif typeof(at) == "Vector3" then
        local attachment = Instance.new("Attachment")
        attachment.WorldPosition = at
        attachment.Parent = workspace.Terrain
        sound.Parent = attachment
        holder = attachment
    else
        sound.Parent = at :: BasePart
        holder = sound
    end
    sound:Play()

    -- Played length in real seconds, so a higher pitch ends sooner.
    local cut = s.cut
    if cut ~= nil then
        local fadeAt = cut / sound.PlaybackSpeed
        local fade = math.clamp(fadeAt * 0.2, FADE_LEAST, FADE_MOST)
        task.delay(math.max(fadeAt - fade, 0), function()
            if sound.Parent ~= nil then
                TweenService:Create(sound, TweenInfo.new(fade), { Volume = 0 }):Play()
            end
        end)
        Debris:AddItem(holder, fadeAt + 0.2)
    else
        sound.Ended:Connect(function()
            holder:Destroy()
        end)
        -- In case the sound never loads or never reports its end.
        Debris:AddItem(holder, 20)
    end
    return sound
end

-- Lets a sound die away over this many seconds, if it is still playing.
function SoundPlayer.fade(sound: Sound, seconds: number)
    if sound.Parent ~= nil then
        TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 }):Play()
    end
end

-- Water that runs for as long as the part it is heard from is there. It starts anywhere in the
-- recording, so that two of the same don't run in step.
function SoundPlayer.water(water: Sfx.Water, from: BasePart)
    local sound = Instance.new("Sound")
    sound.SoundId = water.id
    sound.Volume = water.volume * Recordings.gain(Sfx.numberOf(water.id))
    sound.PlaybackSpeed = water.pitch
    sound.RollOffMode = Enum.RollOffMode.InverseTapered
    sound.RollOffMinDistance = water.minDistance
    sound.RollOffMaxDistance = water.maxDistance
    sound.SoundGroup = effectsGroup()
    sound.PlaybackRegionsEnabled = true
    sound.LoopRegion = NumberRange.new(water.from, water.to)
    sound.Looped = true
    sound.TimePosition = rng:NextNumber(water.from, water.to)
    sound.Parent = from
    sound:Play()
end

-- Loads recordings ahead of time, so that the first play of each comes on the moment.
function SoundPlayer.prepare(ids: { string })
    local held = SoundService:FindFirstChild("Prepared") or Instance.new("Folder")
    held.Name = "Prepared"
    held.Parent = SoundService
    for _, id in ids do
        local number = tostring(Sfx.numberOf(id))
        if held:FindFirstChild(number) == nil then
            local sound = Instance.new("Sound")
            sound.Name = number
            sound.SoundId = id
            sound.Parent = held
        end
    end
end

-- A loop heard at the same volume everywhere, silent until its Volume is raised. The caller
-- sets its volume and destroys it.
function SoundPlayer.loop(id: string, pitch: number, parent: Instance): Sound
    local sound = Instance.new("Sound")
    sound.SoundId = id
    sound.PlaybackSpeed = pitch
    sound.Looped = true
    sound.Volume = 0
    sound.SoundGroup = effectsGroup()
    sound.Parent = parent
    sound:Play()
    return sound
end

return SoundPlayer
