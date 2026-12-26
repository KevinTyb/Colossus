--!strict

--[[
    Titles a player has earned, and which one they wear: other players see it over their name
    (client TitleTags), and it stands in the Journal. Pure: tested in Lune.

    What is earned is always worked out from the save, so a title can't be faked or lost. Only
    the choice of which to wear is saved: until they choose, they wear the rarest.
]]

local Discoveries = require("../Config/Discoveries")
local Journal = require("../Discoveries/Journal")
local PlayerFlags = require("../Config/PlayerFlags")

export type TitleId = "LostKnowledge" | "Memories"
-- What they have chosen: a title, or "None" for no title at all.
export type Choice = TitleId | "None"

export type Title = {
    id: TitleId,
    name: string,
    earnedBy: string,
}

local OWL_FLAG: PlayerFlags.FlagId = "EchoAwake"

-- The rarest first.
local titles: { Title } = {
    table.freeze({
        id = "LostKnowledge" :: TitleId,
        name = "Keeper of Lost Knowledge",
        earnedBy = "You found Echo, and woke it.",
    }),
    table.freeze({
        id = "Memories" :: TitleId,
        name = Discoveries.CollectionTitle,
        earnedBy = "You found every discovery in the valley.",
    }),
}
table.freeze(titles)

local Titles = {}

Titles.all = titles

function Titles.isEarned(id: TitleId, flags: PlayerFlags.Flags, found: Journal.Found): boolean
    if id == "LostKnowledge" then
        return flags[OWL_FLAG] == true
    end
    return Journal.isComplete(found)
end

function Titles.earned(flags: PlayerFlags.Flags, found: Journal.Found): { Title }
    local list: { Title } = {}
    for _, title in titles do
        if Titles.isEarned(title.id, flags, found) then
            table.insert(list, title)
        end
    end
    return list
end

function Titles.isChoice(value: unknown): boolean
    if value == "None" then
        return true
    end
    for _, title in titles do
        if title.id == value then
            return true
        end
    end
    return false
end

-- The title they wear, or nil for none.
function Titles.worn(choice: Choice?, flags: PlayerFlags.Flags, found: Journal.Found): Title?
    if choice == "None" then
        return nil
    end
    local earned = Titles.earned(flags, found)
    for _, title in earned do
        if title.id == choice then
            return title
        end
    end
    return earned[1]
end

return table.freeze(Titles)
