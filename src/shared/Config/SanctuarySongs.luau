--!strict

--[[
    The crystal in the sanctuary (M4, docs 18-Echo.md): its five blades, the three songs it
    plays, and playing them back. Pure: tested in Lune.

    Kevin's call (26 Dec 2026): songs play, and you must play them back on a crystal; when
    you do, a wall shifts and shows where Echo lies.

    Each blade has a note, a colour and a sign, and lights up as it sounds, so a song can be
    followed by ear or by eye. A wrong note costs nothing: the crystal plays the song again.
    The third song is the old one the Tinker hums. The first is how it begins, and the second
    how it ends, so whoever plays the first two already knows the third.
]]

-- A line of a sign, from one point to another: each from -1 to 1, with y going up.
export type Stroke = { number }

export type Blade = {
    -- How high its note is, against the lowest one. Five notes that never clash.
    pitch: number,
    color: string,
    sign: { Stroke },
    -- How tall it stands (studs), and how far it leans out from the middle one (degrees).
    height: number,
    lean: number,
}

local function blade(pitch: number, color: string, height: number, lean: number, sign: { Stroke }): Blade
    for _, stroke in sign do
        table.freeze(stroke)
    end
    return table.freeze({ pitch = pitch, color = color, height = height, lean = lean, sign = table.freeze(sign) })
end

local blades: { Blade } = {
    -- A gate.
    blade(1, "#5B86FF", 8.5, -30, { { -0.6, -0.8, -0.6, 0.6 }, { 0.6, -0.8, 0.6, 0.6 }, { -0.6, 0.6, 0.6, 0.6 } }),
    -- A feather.
    blade(9 / 8, "#35E3C2", 10.5, -15, {
        { 0, -0.9, 0, 0.9 },
        { 0, 0.15, 0.5, 0.65 },
        { 0, 0.15, -0.5, 0.65 },
        { 0, -0.4, 0.5, 0.1 },
        { 0, -0.4, -0.5, 0.1 },
    }),
    -- An eye.
    blade(5 / 4, "#FFC94D", 12, 0, {
        { -0.9, 0, 0, 0.55 },
        { 0, 0.55, 0.9, 0 },
        { 0.9, 0, 0, -0.55 },
        { 0, -0.55, -0.9, 0 },
        { 0, -0.18, 0, 0.18 },
    }),
    -- A mountain.
    blade(3 / 2, "#FF8357", 10.5, 15, { { -0.8, -0.6, 0, 0.7 }, { 0, 0.7, 0.8, -0.6 } }),
    -- A star.
    blade(5 / 3, "#E59BFF", 8.5, 30, {
        { 0, -0.85, 0, 0.85 },
        { -0.74, -0.42, 0.74, 0.42 },
        { -0.74, 0.42, 0.74, -0.42 },
    }),
}

export type Song = {
    -- Which blades, in order.
    notes: { number },
    -- Seconds from one note to the next as the crystal plays it.
    beat: number,
}

local function song(beat: number, notes: { number }): Song
    return table.freeze({ beat = beat, notes = table.freeze(notes) })
end

local songs: { Song } = {
    song(0.72, { 3, 5, 4, 3 }),
    song(0.66, { 4, 3, 1, 2, 1 }),
    song(0.6, { 3, 5, 4, 3, 1, 2, 1 }),
}

local SanctuarySongs = {}

SanctuarySongs.blades = table.freeze(blades)
SanctuarySongs.songs = table.freeze(songs)

-- What one note did: not the right one, right with more to come, or the last of them.
export type Answer = "Wrong" | "Right" | "Done"

-- Plays `note` when `played` notes of this song have already been right.
function SanctuarySongs.answer(index: number, played: number, note: number): Answer
    local notes = songs[index].notes
    if notes[played + 1] ~= note then
        return "Wrong"
    end
    return if played + 1 == #notes then "Done" else "Right"
end

-- Whether what a player says they played (from their screen, so it can be anything) really
-- is this song.
function SanctuarySongs.matches(index: unknown, notes: unknown): boolean
    local wanted: Song? = if type(index) == "number" then songs[index] else nil
    if wanted == nil or type(notes) ~= "table" then
        return false
    end
    local given = notes :: { [any]: any }
    if #given ~= #wanted.notes then
        return false
    end
    for i, note in wanted.notes do
        if given[i] ~= note then
            return false
        end
    end
    return true
end

return table.freeze(SanctuarySongs)
