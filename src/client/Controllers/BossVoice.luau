--!strict

--[[
    Speaks the boss fight's lines aloud on this screen, with Roblox's text-to-speech run
    through a chain of audio effects per speaker (Config/Voices):

        speech ─┬──────────────────────┐
                └─ pitched under ─ fader ─┴─ distortion ─ chorus ─ tone ─ echo ─ hall ─ speakers

    Each line is made once and kept, and made a few seconds before it is needed
    (BossVoice.prepare), because Roblox only makes so many a minute. A line with timed
    pauses ("What... [0.9] are you?") is made as one piece per part, said one after
    another with the pauses between.

    While a line is being said the music and the other sounds dip under it (and a
    little during any cutscene), then come back.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))
local Voices = require(Shared:WaitForChild("Config"):WaitForChild("Voices"))

local Cinematic = require(script.Parent.Cinematic)

-- Seconds between asking for one line and the next.
local REQUEST_GAP = 0.35
-- The music's and the other sounds' volume while a line is said, and during a
-- cutscene otherwise.
local MUSIC_UNDER_VOICE = 0.3
local EFFECTS_UNDER_VOICE = 0.5
local MUSIC_IN_SCENE = 0.7
local EFFECTS_IN_SCENE = 0.85

local BossVoice = {}

type Chain = { dry: Instance, low: Instance }

local folder: Folder? = nil
local output: AudioDeviceOutput? = nil
local chains: { [string]: Chain? } = {}
local lines: { [string]: AudioTextToSpeech? } = {}
local queue: { AudioTextToSpeech } = {}
local loading = false

local function holder(): Folder
    local existing = folder
    if existing ~= nil then
        return existing
    end
    local made = Instance.new("Folder")
    made.Name = "BossVoices"
    made.Parent = SoundService
    folder = made
    return made
end

local function wire(from: Instance, to: Instance)
    local link = Instance.new("Wire")
    link.SourceInstance = from
    link.TargetInstance = to
    link.Parent = to
end

local function speakers(): AudioDeviceOutput
    local existing = output
    if existing ~= nil then
        return existing
    end
    local made = Instance.new("AudioDeviceOutput")
    made.Name = "Speakers"
    made.Parent = holder()
    output = made
    return made
end

-- The effects for one speaker, built once.
local function chainFor(speaker: string, style: string?): Chain
    local key = speaker .. (style or "")
    local existing = chains[key]
    if existing ~= nil then
        return existing
    end
    local voice = Voices.forSpeaker(speaker, style)
    local group = Instance.new("Folder")
    group.Name = key
    group.Parent = holder()

    local mix = Instance.new("AudioFader")
    mix.Name = "Mix"
    mix.Parent = group
    local dry = Instance.new("AudioFader")
    dry.Name = "Voice"
    dry.Parent = group
    wire(dry, mix)
    local shifter = Instance.new("AudioPitchShifter")
    shifter.Name = "Under"
    shifter.Pitch = math.clamp(voice.under, 0.5, 2)
    shifter.Parent = group
    local low = Instance.new("AudioFader")
    low.Name = "Octave"
    low.Volume = voice.octave
    low.Parent = group
    wire(shifter, low)
    wire(low, mix)

    local distortion = Instance.new("AudioDistortion")
    distortion.Level = voice.distortion
    distortion.Bypass = voice.distortion <= 0
    distortion.Parent = group
    local chorus = Instance.new("AudioChorus")
    chorus.Mix = voice.warble
    chorus.Depth = 0.45
    chorus.Rate = 0.6
    chorus.Bypass = voice.warble <= 0
    chorus.Parent = group
    local equalizer = Instance.new("AudioEqualizer")
    equalizer.LowGain = voice.lows
    equalizer.MidGain = voice.mids
    equalizer.HighGain = voice.highs
    equalizer.Parent = group
    local echo = Instance.new("AudioEcho")
    echo.DelayTime = 0.24
    echo.Feedback = 0.35
    echo.DryLevel = 0
    echo.WetLevel = -24 + 18 * voice.echo
    echo.Bypass = voice.echo <= 0
    echo.Parent = group
    local reverb = Instance.new("AudioReverb")
    reverb.DecayTime = 1.5 + 2.5 * voice.reverb
    reverb.DryLevel = 0
    reverb.WetLevel = -30 + 26 * voice.reverb
    reverb.Bypass = voice.reverb <= 0
    reverb.Parent = group

    wire(mix, distortion)
    wire(distortion, chorus)
    wire(chorus, equalizer)
    wire(equalizer, echo)
    wire(echo, reverb)
    wire(reverb, speakers())

    local made: Chain = { dry = dry :: Instance, low = shifter :: Instance }
    chains[key] = made
    return made
end

-- The voice to use: Studio can try another with a Workspace attribute (VoiceLion...).
local function voiceIdFor(speaker: string): string
    if RunService:IsStudio() then
        local chosen = workspace:GetAttribute(`Voice{speaker}`)
        if type(chosen) == "string" and chosen ~= "" then
            return chosen
        elseif type(chosen) == "number" then
            return tostring(math.floor(chosen))
        end
    end
    return Voices.forSpeaker(speaker).voiceId
end

local function lineFor(text: string, speaker: string, style: string?): AudioTextToSpeech
    local voiceId = voiceIdFor(speaker)
    local key = `{speaker}|{style or ""}|{voiceId}|{text}`
    local existing = lines[key]
    if existing ~= nil then
        return existing
    end
    local voice = Voices.forSpeaker(speaker, style)
    local chain = chainFor(speaker, style)
    local speech = Instance.new("AudioTextToSpeech")
    speech.Name = string.sub(text, 1, 40)
    speech.AutoLocalize = false
    speech.Text = string.sub(text, 1, 300)
    speech.VoiceId = voiceId
    speech.Pitch = voice.pitch
    speech.Speed = voice.speed
    speech.Volume = voice.volume
    speech.Parent = holder()
    wire(speech, chain.dry)
    if voice.octave > 0 then
        wire(speech, chain.low)
    end
    lines[key] = speech
    return speech
end

local function load(speech: AudioTextToSpeech): boolean
    if speech.IsLoaded then
        return true
    end
    local ok, status = pcall(function()
        return speech:LoadAsync()
    end)
    if not ok then
        warn(`[BossVoice] Couldn't make the line "{speech.Text}": {status}`)
        return false
    end
    return speech.IsLoaded
end

-- Makes the lines waiting in the queue, one at a time, spaced out.
local function drain()
    if loading then
        return
    end
    loading = true
    task.spawn(function()
        while #queue > 0 do
            local speech = table.remove(queue, 1)
            if speech ~= nil and not speech.IsLoaded then
                load(speech)
                task.wait(REQUEST_GAP)
            end
        end
        loading = false
    end)
end

-- Whether lines are said aloud (Voices.Spoken, or SpeakBossLines in Studio).
local function speakingAloud(): boolean
    if RunService:IsStudio() and workspace:GetAttribute("SpeakBossLines") == true then
        return true
    end
    return Voices.Spoken
end

-- Gets these lines ready to speak (a scene's, a few seconds before it plays).
function BossVoice.prepare(toSay: { Bosses.Line })
    if not speakingAloud() then
        return
    end
    for _, line in toSay do
        for _, part in Voices.parts(line.text) do
            local speech = lineFor(part.text, line.speaker, line.style)
            if not speech.IsLoaded and not table.find(queue, speech) then
                table.insert(queue, speech)
            end
        end
    end
    drain()
end

-- The music and the other sounds, dipped under the voices.
local speaking = 0
local ducking = false

local function duckTo(name: string, volume: number)
    local group = SoundService:FindFirstChild(name)
    if group ~= nil and group:IsA("SoundGroup") and math.abs(group.Volume - volume) > 0.01 then
        TweenService:Create(group, TweenInfo.new(0.4, Enum.EasingStyle.Sine), { Volume = volume }):Play()
    end
end

local function duck()
    if ducking then
        return
    end
    ducking = true
    task.spawn(function()
        while true do
            local inScene = Cinematic.isPlaying()
            if speaking > 0 then
                duckTo("Music", MUSIC_UNDER_VOICE)
                duckTo("Effects", EFFECTS_UNDER_VOICE)
            elseif inScene then
                duckTo("Music", MUSIC_IN_SCENE)
                duckTo("Effects", EFFECTS_IN_SCENE)
            else
                duckTo("Music", 1)
                duckTo("Effects", 1)
                ducking = false
                return
            end
            task.wait(0.2)
        end
    end)
end

-- Dips the music and other sounds for a cutscene (and under its voices) until it ends.
function BossVoice.duckForScene()
    duck()
end

-- Speaks a line now, part by part with its pauses (each part made on the spot if it
-- wasn't prepared, so a little late). `onPart(index, seconds)` is told as each part
-- starts and how long it lasts, so the subtitles can keep up; if the voice can't be
-- made it is told on the estimated timing instead.
function BossVoice.say(text: string, speaker: string, style: string?, onPart: ((number, number) -> ())?)
    local parts = Voices.parts(text)
    task.spawn(function()
        local asked = os.clock()
        speaking += 1
        duck()
        local silent = not speakingAloud()
        for index, part in parts do
            if part.pause > 0 then
                task.wait(part.pause)
            end
            local estimate = Voices.partSeconds(part.text, speaker, style)
            local speech = lineFor(part.text, speaker, style)
            -- Too late to match its subtitle, or not to be had: the rest goes unsaid.
            if not silent and (not load(speech) or (index == 1 and os.clock() - asked > 3)) then
                silent = true
            end
            if silent then
                if onPart ~= nil then
                    onPart(index, estimate)
                end
                task.wait(estimate)
                continue
            end
            local length = if speech.TimeLength > 0
                then speech.TimeLength / math.max(speech.PlaybackSpeed, 0.05)
                else estimate
            if onPart ~= nil then
                onPart(index, length)
            end
            speech.TimePosition = 0
            speech:Play()
            local finished = false
            local connection = speech.Ended:Connect(function()
                finished = true
            end)
            local started = os.clock()
            while not finished and os.clock() - started < length + 0.5 do
                task.wait()
            end
            connection:Disconnect()
        end
        speaking -= 1
    end)
end

return BossVoice
