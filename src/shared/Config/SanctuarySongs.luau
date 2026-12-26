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
    -- Its colour as it sounds, and when it is quiet.
    color: string,
    rest: string,
    sign: { Stroke },
    -- Where it stands on the crystal's steps (studs to the right of the middle), how tall and
    -- how wide it is, how far it leans and how far it is turned (degrees).
    x: number,
    height: number,
    width: number,
    lean: number,
    turn: number,
    -- Where its sign is: on a small stone in front of it.
    signX: number,
}

local function blade(color: string, rest: string, shape: { number }, signX: number, sign: { Stroke }): Blade
    for _, stroke in sign do
        table.freeze(stroke)
    end
    return {
        pitch = 1,
        color = color,
        rest = rest,
        sign = table.freeze(sign),
        x = shape[1],
        height = shape[2],
        width = shape[3],
        lean = shape[4],
        turn = shape[5],
        signX = signX,
    }
end

-- Their signs are the valley's: what grows there, the Quarry, the Caverns, the ruins and the
-- water. Measured from the crystal in Blender.
local blades: { Blade } = {
    -- A sprout.
    blade("#4A5FE0", "#2F3C86", { -5.76, 7.6, 2.3, 17, -8 }, -7.06, {
        { 0, -1, 0, 0.9 },
        { 0, -0.2, -0.76, 0.5 },
        { 0, -0.2, 0.76, 0.5 },
    }),
    -- The steps of the Quarry.
    blade("#FF6A45", "#CC5136", { -2.96, 10.2, 2.6, 8, 6 }, -3.63, {
        { -0.9, -0.7, 0, 0 },
        { 0, 0, 0.9, -0.7 },
        { -0.9, 0.2, 0, 0.9 },
        { 0, 0.9, 0.9, 0.2 },
    }),
    -- A stone hanging in the Caverns.
    blade("#35A6FF", "#62A6D6", { 0, 11.94, 2.9, 0, 0 }, 0, {
        { -0.84, 0.9, 0.84, 0.9 },
        { -0.5, 0.9, 0, -0.9 },
        { 0, -0.9, 0.5, 0.9 },
    }),
    -- A door in the ruins.
    blade("#FFB01E", "#EFB637", { 2.96, 9.3, 2.5, -9, -7 }, 3.63, {
        { -0.72, -0.9, -0.72, 0.9 },
        { -0.72, 0.9, 0.72, 0.9 },
        { 0.72, 0.9, 0.72, -0.9 },
        { 0, -0.9, 0, 0.2 },
    }),
    -- Water.
    blade("#FFF8EC", "#FCF4E6", { 5.6, 6.3, 2.1, -19, 9 }, 6.86, {
        { -0.9, 0.4, -0.3, 0.84 },
        { -0.3, 0.84, 0.3, 0.4 },
        { 0.3, 0.4, 0.9, 0.84 },
        { -0.9, -0.5, -0.3, -0.06 },
        { -0.3, -0.06, 0.3, -0.5 },
        { 0.3, -0.5, 0.9, -0.06 },
    }),
}
for i, pitch in { 1, 9 / 8, 5 / 4, 3 / 2, 5 / 3 } do
    blades[i].pitch = pitch
    table.freeze(blades[i])
end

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
-- How high above the floor the blades' feet are; and where the signs are (y, z), how far they are
-- tipped back (degrees), and half as big as one is.
SanctuarySongs.BladeFoot = 1.06
SanctuarySongs.Sign = table.freeze({ y = 1.14, z = 2.02, tilt = -35.5, half = 0.6 })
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
