--!strict

--[[
    The voices of the boss fight's spoken lines. They are made by Roblox's built-in
    text-to-speech (AudioTextToSpeech) and twisted in code (client BossVoice), so nothing
    has to be recorded or uploaded.

    The Lion and the knight share one voice, because they are the same man. The Lion's
    is slow, deep and bestial, a gravelly growl under clear words (Kevin's reference:
    Gurranq, the Beast Clergyman of Elden Ring); the knight's is his own, soft and far
    away. The Warden is someone else entirely: a cold, villainous whisper close in
    your ear, with something many-voiced under it.

    VoiceId values (Roblox docs, Audio objects): 1 British male, 2 British female,
    3 US male, 4 US female, 5 US male 2, 6 US female 2, 7 Australian male,
    8 Australian female, 9 and 10 retro, 11 host. To try another by ear in Studio, add a
    string attribute to Workspace named VoiceLion, VoiceWarden or VoiceGatekeeper with
    the number you want; it is used for the next line spoken.
]]

export type Voice = {
    voiceId: string,
    -- Semitones up or down (-12 to 12), and how fast he speaks (0.5 to 2).
    pitch: number,
    speed: number,
    -- 0 to 3.
    volume: number,
    -- A second copy under the voice, pitched by `under` (0.5 is an octave down):
    -- `octave` is how loud it is, 0 none, 1 as loud as the voice.
    octave: number,
    under: number,
    -- 0 to 1: roughness (a growl or a rasp), a wavering doubled voice, an echo, and how
    -- much of the stone hall.
    distortion: number,
    warble: number,
    echo: number,
    reverb: number,
    -- Decibels added to (or taken off) the lows, the middle and the highs. A whisper is
    -- all air: no lows, bright highs.
    lows: number,
    mids: number,
    highs: number,
}

local Voices = {}

-- Roughly how fast the voices speak at Speed 1 (letters a second, spaces included),
-- and the breath each pause takes. On the slow side, so a line is never cut short.
local LETTERS_PER_SECOND = 14
local ELLIPSIS_PAUSE = 0.45
local STOP_PAUSE = 0.25

local speakers: { [string]: Voice } = {
    -- The beast: slow, deep and gravelly, a growl under the words, but every word clear.
    Lion = table.freeze({
        voiceId = "1",
        pitch = -7,
        speed = 0.82,
        volume = 2.4,
        octave = 0.28,
        under = 0.5,
        distortion = 0.12,
        warble = 0,
        echo = 0.06,
        reverb = 0.4,
        lows = 4,
        mids = 1,
        highs = -5,
    } :: Voice),
    -- The Warden: a villain's whisper, airy and rasping, close in your ear, with a
    -- lower voice moving under it.
    Warden = table.freeze({
        voiceId = "3",
        pitch = -4,
        speed = 0.75,
        volume = 2.6,
        octave = 0.22,
        under = 0.6,
        distortion = 0.4,
        warble = 0.25,
        echo = 0.18,
        reverb = 0.5,
        lows = -16,
        mids = -3,
        highs = 6,
    } :: Voice),
    -- The knight he was: his own voice, faint and far away.
    Gatekeeper = table.freeze({
        voiceId = "1",
        pitch = -2,
        speed = 0.78,
        volume = 1.4,
        octave = 0,
        under = 0.5,
        distortion = 0,
        warble = 0.15,
        echo = 0.35,
        reverb = 0.85,
        lows = 1,
        mids = 0,
        highs = -2,
    } :: Voice),
}
Voices.speakers = table.freeze(speakers)

-- The voice for a speaker (the Warden's for anyone unknown).
function Voices.forSpeaker(speaker: string): Voice
    local found: Voice? = speakers[speaker]
    return found or speakers.Warden
end

-- About how long a line takes to say in this speaker's voice, pauses included.
function Voices.spokenSeconds(text: string, speaker: string): number
    local voice = Voices.forSpeaker(speaker)
    local _, ellipses = string.gsub(text, "%.%.%.", "")
    local plain = string.gsub(text, "%.%.%.", "")
    local _, stops = string.gsub(plain, "[%.,%?!;:]", "")
    return #text / (LETTERS_PER_SECOND * voice.speed) + ellipses * ELLIPSIS_PAUSE + stops * STOP_PAUSE
end

return table.freeze(Voices)
