--!strict

--[[
    Speaks the boss fight's lines aloud on this screen, with Roblox's text-to-speech run
    through a chain of audio effects per speaker (Config/Voices):

        speech ─┬──────────────────────┐
                └─ pitched under ─ fader ─┴─ distortion ─ chorus ─ tone ─ echo ─ hall ─ speakers

    Each line is made once and kept, and made a few seconds before it is needed
    (BossVoice.prepare), because Roblox only makes so many a minute.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))
local Voices = require(Shared:WaitForChild("Config"):WaitForChild("Voices"))

-- Seconds between asking for one line and the next.
local REQUEST_GAP = 0.35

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
local function chainFor(speaker: string): Chain
    local existing = chains[speaker]
    if existing ~= nil then
        return existing
    end
    local voice = Voices.forSpeaker(speaker)
    local group = Instance.new("Folder")
    group.Name = speaker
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
    chains[speaker] = made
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

local function lineFor(text: string, speaker: string): AudioTextToSpeech
    local voiceId = voiceIdFor(speaker)
    local key = `{speaker}|{voiceId}|{text}`
    local existing = lines[key]
    if existing ~= nil then
        return existing
    end
    local voice = Voices.forSpeaker(speaker)
    local chain = chainFor(speaker)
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

-- Gets these lines ready to speak (a scene's, a few seconds before it plays).
function BossVoice.prepare(toSay: { Bosses.Line })
    for _, line in toSay do
        local speech = lineFor(line.text, line.speaker)
        if not speech.IsLoaded and not table.find(queue, speech) then
            table.insert(queue, speech)
        end
    end
    drain()
end

-- Speaks a line now (made on the spot if it wasn't prepared, so a little late).
function BossVoice.say(text: string, speaker: string)
    local speech = lineFor(text, speaker)
    task.spawn(function()
        local asked = os.clock()
        if not load(speech) then
            return
        end
        -- Too late to match its subtitle: better unsaid.
        if os.clock() - asked > 3 then
            return
        end
        speech.TimePosition = 0
        speech:Play()
    end)
end

return BossVoice
