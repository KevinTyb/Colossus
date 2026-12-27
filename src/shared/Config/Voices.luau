--!strict

--[[
    The voices of the boss fight's spoken lines. They are made by Roblox's built-in
    text-to-speech (AudioTextToSpeech) and twisted in code (client BossVoice), so nothing
    has to be recorded or uploaded.

    The Lion and the knight share one voice, because they are the same man. The Lion's
    is slow, deep and bestial, a gravelly growl under clear words (Kevin's reference:
    Gurranq, the Beast Clergyman of Elden Ring); the knight's is his own, soft and far
    away. A line can be bellowed (style "Bellow": louder, rawer, ringing round the
    hall). The Warden is someone else entirely, at his own natural pitch: a slow, cold,
    villainous whisper close in your ear.

    A line can hold timed pauses, written in square brackets in seconds: "Hm...? [1.1]
    What... [0.9] are you?" says "Hm...?", waits 1.1 s, says "What...", waits 0.9 s,
    then "are you?". The subtitles show the words without the brackets, appearing as
    each part is said.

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

--[[
    Whether the lines are spoken aloud at all. Kevin's call (24 Dec): text-to-speech
    can't match real voice acting, so for now the lines are subtitles only, each part
    carried by a sound of the speaker instead (the Lion's growl, the bellow's roar, the
    Warden's low rumble). The voices stay set up here for a recorded voice later. In
    Studio, tick the Workspace attribute SpeakBossLines to hear them again.
]]
Voices.Spoken = false

-- One part of a line: its words, and the pause before them (seconds).
export type Part = { text: string, pause: number }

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
    -- The beast bellowing: louder, higher with the strain, raw, ringing round the hall.
    LionBellow = table.freeze({
        voiceId = "1",
        pitch = -4,
        speed = 0.9,
        volume = 3,
        octave = 0.4,
        under = 0.5,
        distortion = 0.35,
        warble = 0,
        echo = 0.3,
        reverb = 0.7,
        lows = 5,
        mids = 3,
        highs = -2,
    } :: Voice),
    -- The Warden: nothing like the beast. His own pitch, slow and deliberate, a cold
    -- rasping whisper close in your ear.
    Warden = table.freeze({
        voiceId = "3",
        pitch = 0,
        speed = 0.68,
        volume = 2.6,
        octave = 0,
        under = 1,
        distortion = 0.35,
        warble = 0.12,
        echo = 0.15,
        reverb = 0.45,
        lows = -16,
        mids = -2,
        highs = 6,
    } :: Voice),
    -- The swordswoman of the dungeon: quiet and clear, in an empty hall.
    Daughter = table.freeze({
        voiceId = "2",
        pitch = -1,
        speed = 0.8,
        volume = 2,
        octave = 0,
        under = 0.5,
        distortion = 0,
        warble = 0.05,
        echo = 0.2,
        reverb = 0.7,
        lows = 0,
        mids = 0,
        highs = 1,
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

-- The voice for a speaker (the Warden's for anyone unknown), in a style if it has one
-- ("Bellow").
function Voices.forSpeaker(speaker: string, style: string?): Voice
    if style ~= nil then
        local styled: Voice? = speakers[speaker .. style]
        if styled ~= nil then
            return styled
        end
    end
    local found: Voice? = speakers[speaker]
    return found or speakers.Warden
end

-- A line's parts: its words between the timed pauses ("[1.2]").
function Voices.parts(text: string): { Part }
    local parts: { Part } = {}
    local pause = 0
    local rest = text
    while true do
        local first, last, seconds = string.find(rest, "%[(%d*%.?%d+)%]")
        local words = if first ~= nil then string.sub(rest, 1, first - 1) else rest
        words = string.gsub(string.gsub(words, "^%s+", ""), "%s+$", "")
        if words ~= "" then
            table.insert(parts, { text = words, pause = pause })
            pause = 0
        end
        if first == nil or last == nil then
            break
        end
        pause += tonumber(seconds) or 0
        rest = string.sub(rest, last + 1)
    end
    return parts
end

-- The words of a line as shown, without the pauses.
function Voices.plain(text: string): string
    local words: { string } = {}
    for _, part in Voices.parts(text) do
        table.insert(words, part.text)
    end
    return table.concat(words, " ")
end

-- About how long words take to say in this voice (no timed pauses).
function Voices.partSeconds(words: string, speaker: string, style: string?): number
    local voice = Voices.forSpeaker(speaker, style)
    local _, ellipses = string.gsub(words, "%.%.%.", "")
    local plain = string.gsub(words, "%.%.%.", "")
    local _, stops = string.gsub(plain, "[%.,%?!;:]", "")
    return #words / (LETTERS_PER_SECOND * voice.speed) + ellipses * ELLIPSIS_PAUSE + stops * STOP_PAUSE
end

-- About how long a line takes to say in this speaker's voice, pauses included.
function Voices.spokenSeconds(text: string, speaker: string, style: string?): number
    local total = 0
    for _, part in Voices.parts(text) do
        total += part.pause + Voices.partSeconds(part.text, speaker, style)
    end
    return total
end

return table.freeze(Voices)
