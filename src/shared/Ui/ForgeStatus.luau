--!strict

--[[
    What the Forge says about each recipe: whether you can make it now and, if not, what is
    in the way. The rules are Crafting's; this only puts them into words.
]]

local Crafting = require("../Crafting/Crafting")
local Items = require("../Config/Items")
local Recipes = require("../Config/Recipes")

export type Kind = "Ready" | "Short" | "Locked" | "Owned" | "Full"
export type Status = { kind: Kind, text: string }
export type Need = { id: Items.ItemId, have: number, need: number }

local ForgeStatus = {}

-- What a recipe takes and how much of it the player holds, in item order.
function ForgeStatus.needs(recipe: Recipes.RecipeDefinition, inventory: { [Items.ItemId]: number }): { Need }
    local needs: { Need } = {}
    for _, id: Items.ItemId in Items.order do
        local need = recipe.cost[id]
        if need ~= nil then
            table.insert(needs, { id = id, have = inventory[id] or 0, need = need })
        end
    end
    return needs
end

-- How many pieces are missing in all.
function ForgeStatus.missing(recipe: Recipes.RecipeDefinition, inventory: { [Items.ItemId]: number }): number
    local missing = 0
    for _, need in ForgeStatus.needs(recipe, inventory) do
        missing += math.max(need.need - need.have, 0)
    end
    return missing
end

function ForgeStatus.of(
    recipe: Recipes.RecipeDefinition,
    inventory: { [Items.ItemId]: number },
    level: number,
    capacity: number,
    weaponTier: number
): Status
    local ok, reason = Crafting.canCraft(inventory, level, recipe.id, capacity, weaponTier)
    if ok then
        return { kind = "Ready", text = "Ready" }
    elseif reason == "LevelTooLow" then
        return { kind = "Locked", text = `Level {recipe.unlockLevel}` }
    elseif reason == "NeedsWeapon" then
        return { kind = "Locked", text = "Needs your blade" }
    elseif reason == "AlreadyOwned" then
        return { kind = "Owned", text = "Yours" }
    elseif reason == "Full" then
        return { kind = "Full", text = "Full" }
    end
    return { kind = "Short", text = `{ForgeStatus.missing(recipe, inventory)} short` }
end

-- What stands on the button while the recipe can't be made.
function ForgeStatus.inTheWay(recipe: Recipes.RecipeDefinition, status: Status): string
    if status.kind == "Owned" then
        return "Yours already"
    elseif status.kind == "Full" then
        return "No room for more"
    elseif status.kind == "Short" then
        return "Not enough yet"
    elseif status.text == `Level {recipe.unlockLevel}` then
        return `From level {recipe.unlockLevel}`
    end
    return status.text
end

return table.freeze(ForgeStatus)
