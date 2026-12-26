--!strict

--[[
    The old writing that only Echo can read (GDD v2, Echo's ability "Lost Knowledge").

    The last of the Restorers wrote it in light on the ground on her last night in the valley,
    in seven places, and nobody but Echo's keeper can see it. Echo was hers. Each piece has a
    line or two; once all seven are read, her letter shows where Echo slept, and that is the
    hidden entry of the Journal.

    What the Tinker and the Groundskeeper say about her (Config/Dialogue) has to stay true:
    supper was on the table, she left the blade at the Groundskeeper's feet the night before
    she went, her shoulder was empty, the Restorers sewed three over and one under, and a spoon
    is part of Echo's wing.

    The places in the world are parts tagged "EchoWriting" with a "WritingId" attribute
    (server World/EchoWritings). Pure: tested in Lune.
]]

local PlayerFlags = require("./PlayerFlags")

export type WritingId = "Camp" | "Grove" | "Quarry" | "Caverns" | "Ruins" | "Basin" | "Temple" | "Letter"

export type Writing = {
    id: WritingId,
    flag: PlayerFlags.FlagId,
    -- Its name and where it is, in the Journal and on its card.
    title: string,
    place: string,
    -- Shown in the Journal until it is read.
    hint: string,
    lines: { string },
    xp: number,
}

local function define(writing: Writing): Writing
    table.freeze(writing.lines)
    return table.freeze(writing)
end

local writings: { Writing } = {
    define({
        id = "Camp",
        flag = "WritingCamp",
        title = "The supper",
        place = "Restorer's Camp",
        hint = "Before a door where nobody came home to eat.",
        lines = {
            "They went at dusk, all of them, north, after the light. Nobody said that it was for good.",
            "The table is laid. I have let the soup go cold. Somebody has to put out the lamps.",
        },
        xp = 40,
    }),
    define({
        id = "Grove",
        flag = "WritingGrove",
        title = "The blade",
        place = "Forgotten Grove",
        hint = "On the garden path, before the one who was given something to keep.",
        lines = {
            "I put the blade at his feet, and told him who it is for: whoever comes. He cannot hear me.",
            "I told him about the weather as well. He always liked to know.",
        },
        xp = 40,
    }),
    define({
        id = "Quarry",
        flag = "WritingQuarry",
        title = "The iron",
        place = "Ironwood Quarry",
        hint = "By the old rails, where the stone was cut.",
        lines = {
            "My grandfather cut stone here, before the giants fell still. He swore that the iron hummed.",
            "He would hold a piece of it to my ear. I always told him that I could hear it.",
        },
        xp = 40,
    }),
    define({
        id = "Caverns",
        flag = "WritingCaverns",
        title = "The slow beat",
        place = "Luminous Caverns",
        hint = "Beside the heart that every crystal keeps time with.",
        lines = {
            "The crystals beat down here, all of them together, as slow as breathing.",
            "A stone does not do that by itself. Something is still keeping time.",
        },
        xp = 40,
    }),
    define({
        id = "Ruins",
        flag = "WritingRuins",
        title = "The guards",
        place = "Sentinel Ruins",
        hint = "Before the altar that the Sentinels will not leave.",
        lines = {
            "The Sentinels turn their heads when I go by. We told them to stand guard until we come home.",
            "Nobody thought to teach them the word for never.",
        },
        xp = 40,
    }),
    define({
        id = "Basin",
        flag = "WritingBasin",
        title = "The question",
        place = "Guardian's Basin",
        hint = "On the boards in front of his feet.",
        lines = {
            "A hundred years we stood here and asked him to wake.",
            "Not one of us ever asked him what he saw.",
        },
        xp = 40,
    }),
    define({
        id = "Temple",
        flag = "WritingTemple",
        title = "The one who watches",
        place = "Temple of the Restorers",
        hint = "At the top of the spiral stair, before the door.",
        lines = {
            "There is a man inside that armour. My grandmother sewed the hood: three over, one under.",
            "I call through the door every evening that supper is ready. He has never come out. I call all the same.",
        },
        xp = 40,
    }),
    define({
        id = "Letter",
        flag = "WritingLetter",
        title = "The last Restorer's letter",
        place = "The Sanctuary",
        hint = "Where Echo slept. It shows itself to whoever has read the rest.",
        lines = {
            "Little one. I have mended you as well as I can. The wing will stick. I am sorry about the spoon.",
            "If the other hand closes too, somebody must remember that it was ever open. That is you. So I am going after them, and you are staying here, where it cannot reach.",
            "Sleep until somebody kind winds you up. Then tip your head at them. People cannot help it. They tip theirs back.",
            "And you, whoever you are: I went north. Bring Echo, if you come. I would so like to know whether it worked.",
        },
        xp = 150,
    }),
}
table.freeze(writings)

local byId: { [string]: Writing } = {}
for _, writing in writings do
    byId[writing.id] = writing
end
table.freeze(byId)

local OWL_FLAG: PlayerFlags.FlagId = "EchoAwake"
local LAST: WritingId = "Letter"

local Writings = {}

Writings.all = writings
Writings.total = #writings
Writings.Last = LAST

function Writings.isWritingId(value: unknown): boolean
    return type(value) == "string" and byId[value] ~= nil
end

function Writings.get(id: WritingId): Writing
    local writing = byId[id]
    if writing == nil then
        error(`Unknown writing: {id}`, 2)
    end
    return writing
end

function Writings.isRead(flags: PlayerFlags.Flags, id: WritingId): boolean
    return flags[Writings.get(id).flag] == true
end

function Writings.count(flags: PlayerFlags.Flags): number
    local count = 0
    for _, writing in writings do
        if flags[writing.flag] == true then
            count += 1
        end
    end
    return count
end

-- Whether everything but the letter is read.
function Writings.isLetterOpen(flags: PlayerFlags.Flags): boolean
    for _, writing in writings do
        if writing.id ~= LAST and flags[writing.flag] ~= true then
            return false
        end
    end
    return true
end

-- Whether this player can see it at all: only with Echo, and the letter only at the end.
function Writings.isShown(flags: PlayerFlags.Flags, id: WritingId): boolean
    if flags[OWL_FLAG] ~= true then
        return false
    end
    return id ~= LAST or Writings.isLetterOpen(flags)
end

return table.freeze(Writings)
