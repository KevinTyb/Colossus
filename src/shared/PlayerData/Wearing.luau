--!strict

--[[
    What a player has chosen to wear, as saved: their title, the look of their sword and the
    colour of its light. A choice is only kept if it names something that exists; whether it is
    theirs is checked where it is used.
]]

local BladeColours = require("../Config/BladeColours")
local SwordLooks = require("../Config/SwordLooks")
local Titles = require("../Progression/Titles")

export type Wearing = {
    title: Titles.Choice?,
    blade: SwordLooks.LookId?,
    colour: BladeColours.Choice?,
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
    local title, blade, colour = source.title, source.blade, source.colour
    if Titles.isChoice(title) then
        clean.title = title :: Titles.Choice
    end
    if SwordLooks.isLookId(blade) then
        clean.blade = blade :: SwordLooks.LookId
    end
    if BladeColours.isChoice(colour) then
        clean.colour = colour :: BladeColours.Choice
    end
    return clean
end

return table.freeze(Wearing)
