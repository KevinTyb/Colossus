--!strict

--[[
    Rolls an enemy's drops. The random source is passed in (a function returning
    0 <= x < 1), so tests can fix it. Each player who helped gets their own roll.
]]

local Enemies = require("../Config/Enemies")
local Items = require("../Config/Items")

local Drops = {}

function Drops.roll(drops: { Enemies.Drop }, random: () -> number): { [Items.ItemId]: number }
    local result: { [Items.ItemId]: number } = {}
    for _, drop in drops do
        if random() < drop.chance then
            local span = drop.max - drop.min + 1
            local amount = drop.min + math.min(span - 1, math.floor(random() * span))
            if amount > 0 then
                result[drop.item] = (result[drop.item] or 0) + amount
            end
        end
    end
    return result
end

return table.freeze(Drops)
