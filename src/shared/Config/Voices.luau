--!strict

--[[
    The voices of the boss fight's spoken lines. They are made by Roblox's built-in
    text-to-speech (AudioTextToSpeech) and twisted in code (client BossVoice), so nothing
    has to be recorded or uploaded.

    The Lion and the knight share one voice, because they are the same man: the Lion's
    is pitched down, doubled an octave lower, roughened and wavering in a stone hall;
    the knight's is his own, soft and far away. The Warden is someone else entirely.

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
    -- A copy an octave lower under the voice: 0 none, 1 as loud as the voice.
    octave: number,
    -- 0 to 1: roughness, a wavering doubled voice, an echo, and how much of the room.
    distortion: number,
    warble: number,
    echo: number,
    reverb: number,
    -- Decibels taken off the highs (and half that added to the lows): a darker voice.
    dark: number,
}

local Voices = {}

local speakers: { [string]: Voice } = {
    -- Deep, slightly wrong and twisted.
    Lion = table.freeze({
        voiceId = "1",
        pitch = -8,
        speed = 0.8,
        volume = 2.2,
        octave = 0.6,
        distortion = 0.3,
        warble = 0.35,
        echo = 0.15,
        reverb = 0.55,
        dark = 6,
    } :: Voice),
    -- The Warden: cold and inhuman, many voices at once, from everywhere.
    Warden = table.freeze({
        voiceId = "2",
        pitch = -5,
        speed = 0.85,
        volume = 2,
        octave = 0.45,
        distortion = 0.1,
        warble = 0.75,
        echo = 0.45,
        reverb = 0.75,
        dark = 3,
    } :: Voice),
    -- The knight he was: his own voice, faint and far away.
    Gatekeeper = table.freeze({
        voiceId = "1",
        pitch = -2,
        speed = 0.78,
        volume = 1.4,
        octave = 0,
        distortion = 0,
        warble = 0.15,
        echo = 0.35,
        reverb = 0.85,
        dark = 2,
    } :: Voice),
}
Voices.speakers = table.freeze(speakers)

-- The voice for a speaker (the Warden's for anyone unknown).
function Voices.forSpeaker(speaker: string): Voice
    local found: Voice? = speakers[speaker]
    return found or speakers.Warden
end

return table.freeze(Voices)
