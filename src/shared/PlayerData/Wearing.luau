--!strict

--[[
    What a player has chosen to wear, as saved: their title and the look of their sword. A
    choice is only kept if it names something that exists; whether they have earned it is
    checked where it is used.
]]

local SwordLooks = require("../Config/SwordLooks")
local Titles = require("../Progression/Titles")

export type Wearing = {
    title: Titles.Choice?,
    blade: SwordLooks.LookId?,
}

local Wearing = {}

function Wearing.new(): Wearing
    return {}
end

function Wearing.sanitize(raw: unknown): Wearing
    local clean: Wearing = {}
    if type(raw) ~= "table" then
        return clean
    end
    local source = raw :: { [any]: any }
    local title, blade = source.title, source.blade
    if Titles.isChoice(title) then
        clean.title = title :: Titles.Choice
    end
    if SwordLooks.isLookId(blade) then
        clean.blade = blade :: SwordLooks.LookId
    end
    return clean
end

return table.freeze(Wearing)
