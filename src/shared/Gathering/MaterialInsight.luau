--!strict

--[[
    Echo's ability "Material Insight" (GDD v2): 10% more from ordinary gathering. Pure: tested
    in Lune.

    - Only what is gathered after Echo is awake counts, and only raw materials: never a quest
      item, and never something that can also be crafted (Ancient Alloy).
    - It is worked out on the server as the player gathers, after the normal checks, so it can't
      get anything out of a deposit they couldn't mine anyway.
    - A small yield has no tenth to give, so the tenths are saved up for each material: every
      ten gathered give one more, exactly, with no luck in it.
]]

local Items = require("../Config/Items")
local PlayerFlags = require("../Config/PlayerFlags")
local Recipes = require("../Config/Recipes")

-- What a player has gathered of each material towards the next one.
export type Saved = { [Items.ItemId]: number }

local FLAG: PlayerFlags.FlagId = "EchoAwake"
-- This many gathered give one more.
local EVERY = 10

local crafted: { [Items.ItemId]: boolean } = {}
for _, recipe in Recipes.definitions do
    local output: Items.ItemId? = recipe.output
    if output ~= nil then
        crafted[output] = true
    end
end
table.freeze(crafted)

local MaterialInsight = {}

MaterialInsight.Every = EVERY

function MaterialInsight.isEligible(item: Items.ItemId): boolean
    return Items.get(item).category == "Resource" and crafted[item] ~= true
end

-- How many more of `item` they get for having just gathered `amount`. Keeps count in `saved`.
function MaterialInsight.extra(saved: Saved, flags: PlayerFlags.Flags, item: Items.ItemId, amount: number): number
    if flags[FLAG] ~= true or amount <= 0 or not MaterialInsight.isEligible(item) then
        return 0
    end
    local total = (saved[item] or 0) + amount
    local more = math.floor(total / EVERY)
    saved[item] = total - more * EVERY
    return more
end

return table.freeze(MaterialInsight)
