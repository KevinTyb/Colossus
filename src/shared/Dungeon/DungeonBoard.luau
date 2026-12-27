--!strict

--[[
    The dungeon's boards: how a run becomes one number to sort by, and back. More rooms always
    count for more, and between two runs of the same length the faster one is higher.

    Roblox shows two boards by itself, for everybody and among friends. They read plain numbers
    from the store `Ever` (the most rooms cleared in one run), which has to be registered once in
    the Creator Hub. The stone in the Camp shows the ten best of the week from `Week`, which has
    a new, empty board every Monday. Pure: tested in Lune.
]]

export type Entry = { name: string, rooms: number, seconds: number }

local DungeonBoard = {}

DungeonBoard.Ever, DungeonBoard.Week = "DungeonRooms", "DungeonWeek"
-- How many the stone has room for.
DungeonBoard.Places = 10
-- Set on the stone for every screen to draw: the ten, written with `write`.
DungeonBoard.Attribute = "Board"

-- Longer runs than this count as this long (a little over a day).
local MOST_SECONDS = 99999

function DungeonBoard.score(rooms: number, seconds: number): number
    local fast = MOST_SECONDS - math.clamp(math.floor(seconds), 0, MOST_SECONDS)
    return rooms * (MOST_SECONDS + 1) + fast
end

-- The rooms and the seconds of a score.
function DungeonBoard.read(score: number): (number, number)
    return score // (MOST_SECONDS + 1), MOST_SECONDS - score % (MOST_SECONDS + 1)
end

-- The ten in one line of text, and back. (Names on Roblox have no tabs or line breaks.)
function DungeonBoard.write(entries: { Entry }): string
    local lines: { string } = {}
    for _, entry in entries do
        table.insert(lines, `{entry.name}\t{entry.rooms}\t{entry.seconds}`)
    end
    return table.concat(lines, "\n")
end

function DungeonBoard.parse(text: unknown): { Entry }
    local entries: { Entry } = {}
    if type(text) ~= "string" or text == "" then
        return entries
    end
    for _, line in string.split(text, "\n") do
        local parts = string.split(line, "\t")
        local rooms, seconds = tonumber(parts[2]), tonumber(parts[3])
        if rooms ~= nil and seconds ~= nil then
            table.insert(entries, { name = parts[1], rooms = rooms, seconds = seconds })
        end
    end
    return entries
end

return table.freeze(DungeonBoard)
