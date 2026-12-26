--!strict

--[[
    What a player has chosen to wear, as saved: their title (and with it, later, the look of
    their sword). A choice is only kept if it names something that exists; whether they have
    earned it is checked where it is used.
]]

local Titles = require("../Progression/Titles")

export type Wearing = {
    title: Titles.Choice?,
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
    local title = (raw :: { [any]: any }).title
    if Titles.isChoice(title) then
        clean.title = title :: Titles.Choice
    end
    return clean
end

return table.freeze(Wearing)
