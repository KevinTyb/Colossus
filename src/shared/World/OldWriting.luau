--!strict

--[[
    How the old writing looks that only Echo can read (Config/Writings): a small owl, and under
    it rows of the Restorers' letters, all in straight strokes of light. Pure: tested in Lune.

    Five of the letters are the signs on the sanctuary's crystal (Config/SanctuarySongs), so
    whoever has played its songs has seen them before. It can't be deciphered: Echo reads it.

    x is to the right and y up, in studs from the middle of the writing. The strokes come in the
    order they were written: the owl last, as she signed it.
]]

local SanctuarySongs = require("../Config/SanctuarySongs")

export type Stroke = { x1: number, y1: number, x2: number, y2: number }

-- Letters across, rows, how far apart they are, and half as big as one is.
local COLUMNS, ROWS = 7, 3
local ACROSS, DOWN = 0.74, 0.98
local HALF_WIDE, HALF_HIGH = 0.26, 0.36
-- The middle of the owl, and of the first row.
local OWL_Y, FIRST_Y = 1.72, 0.62

-- More letters, drawn like the signs: each line from one point to another, from -1 to 1.
local LETTERS: { { { number } } } = {
    { { -0.8, -0.9, -0.8, 0.9 }, { -0.8, 0.9, 0.8, 0.3 }, { 0.8, 0.3, -0.8, -0.1 } },
    { { 0, -0.9, 0, 0.9 }, { -0.8, 0.5, 0.8, -0.5 } },
    { { -0.8, 0.9, 0, 0 }, { 0.8, 0.9, 0, 0 }, { 0, 0, 0, -0.9 } },
    { { -0.7, -0.9, 0.7, 0.9 }, { -0.7, 0.9, -0.1, 0.1 }, { 0.1, -0.1, 0.7, -0.9 } },
    { { -0.8, -0.9, 0, 0.9 }, { 0, 0.9, 0.8, -0.9 }, { -0.4, -0.3, 0.4, -0.3 } },
    { { 0.7, 0.9, -0.7, 0.4 }, { -0.7, 0.4, 0.7, -0.2 }, { 0.7, -0.2, -0.7, -0.9 } },
    { { -0.6, -0.9, -0.6, 0.9 }, { 0.6, -0.9, 0.6, 0.9 }, { -0.6, 0.2, 0.6, -0.2 } },
}

local letters: { { { number } } } = {}
for _, letter in LETTERS do
    table.insert(letters, letter)
end
for _, blade in SanctuarySongs.blades do
    table.insert(letters, blade.sign)
end

-- The small owl she drew under everything (as on the last page of the Restorers' notebooks).
local OWL: { { number } } = {
    { -0.3, -0.46, -0.42, 0.02 },
    { -0.42, 0.02, -0.4, 0.5 },
    { -0.4, 0.5, 0, 0.3 },
    { 0, 0.3, 0.4, 0.5 },
    { 0.4, 0.5, 0.42, 0.02 },
    { 0.42, 0.02, 0.3, -0.46 },
    { 0.3, -0.46, -0.3, -0.46 },
    { -0.26, 0.14, -0.1, 0.14 },
    { 0.1, 0.14, 0.26, 0.14 },
    { -0.06, 0, 0, -0.1 },
    { 0, -0.1, 0.06, 0 },
}

local OldWriting = {}

-- Half as wide and half as deep as the whole of it is.
OldWriting.HalfWide = (COLUMNS - 1) / 2 * ACROSS + HALF_WIDE
OldWriting.HalfDeep = OWL_Y + 0.5

-- 0 to 1, always the same for the same two numbers.
local function chance(seed: number, index: number): number
    local x = math.sin(seed * 12.9898 + index * 78.233) * 43758.5453
    return x - math.floor(x)
end

-- The strokes of one piece of writing. Another `seed` gives other letters.
function OldWriting.strokes(seed: number): { Stroke }
    local page: { Stroke } = {}
    local last = 0
    for row = 1, ROWS do
        -- The last row stops short, as handwriting does.
        local count = if row == ROWS then COLUMNS - 2 - math.floor(chance(seed, 99) * 2) else COLUMNS
        for column = 1, count do
            local index = (row - 1) * COLUMNS + column
            local pick = 1 + math.floor(chance(seed, index) * #letters)
            if pick == last then
                pick = pick % #letters + 1
            end
            last = pick
            local x = (column - (COLUMNS + 1) / 2) * ACROSS
            -- (Written by hand: no two letters stand quite level.)
            local y = FIRST_Y - (row - 1) * DOWN + 0.07 * (chance(seed, index + 40) - 0.5)
            for _, line in letters[pick] do
                table.insert(page, {
                    x1 = x + line[1] * HALF_WIDE,
                    y1 = y + line[2] * HALF_HIGH,
                    x2 = x + line[3] * HALF_WIDE,
                    y2 = y + line[4] * HALF_HIGH,
                })
            end
        end
    end
    for _, line in OWL do
        table.insert(page, { x1 = line[1], y1 = OWL_Y + line[2], x2 = line[3], y2 = OWL_Y + line[4] })
    end
    return page
end

return table.freeze(OldWriting)
