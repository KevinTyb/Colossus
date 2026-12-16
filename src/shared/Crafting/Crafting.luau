--!strict

--[[
    Pure crafting rules. No Roblox services.

    Crafting swaps a recipe's cost for its output in one step, using Inventory.exchange,
    so it never half-pays: either everything changes or nothing does.
]]

local Inventory = require("../Inventory/Inventory")
local Recipes = require("../Config/Recipes")

export type CraftFailReason = "UnknownRecipe" | "LevelTooLow" | "NotEnough" | "Full"

local Crafting = {}

function Crafting.canCraft(
    items: Inventory.Items,
    level: number,
    recipeId: unknown,
    capacity: number
): (boolean, CraftFailReason?)
    if not Recipes.isRecipeId(recipeId) then
        return false, "UnknownRecipe"
    end
    local recipe = Recipes.get(recipeId :: Recipes.RecipeId)
    if level < recipe.unlockLevel then
        return false, "LevelTooLow"
    end
    local ok: boolean, reason: Inventory.FailReason? =
        Inventory.canExchange(items, recipe.cost, { [recipe.output] = recipe.outputAmount }, capacity)
    if not ok then
        return false, reason :: CraftFailReason?
    end
    return true, nil
end

-- Crafts one batch of the recipe, or changes nothing.
function Crafting.craft(
    items: Inventory.Items,
    level: number,
    recipeId: unknown,
    capacity: number
): (boolean, CraftFailReason?)
    local ok: boolean, reason: CraftFailReason? = Crafting.canCraft(items, level, recipeId, capacity)
    if not ok then
        return false, reason
    end
    local recipe = Recipes.get(recipeId :: Recipes.RecipeId)
    Inventory.exchange(items, recipe.cost, { [recipe.output] = recipe.outputAmount }, capacity)
    return true, nil
end

return table.freeze(Crafting)
