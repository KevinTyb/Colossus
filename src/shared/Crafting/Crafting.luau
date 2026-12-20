--!strict

--[[
    Pure crafting rules. No Roblox services.

    Crafting swaps a recipe's cost for its output in one step, using Inventory.exchange,
    so it never half-pays: either everything changes or nothing does.
]]

local Inventory = require("../Inventory/Inventory")
local Recipes = require("../Config/Recipes")

export type CraftFailReason = "UnknownRecipe" | "LevelTooLow" | "NotEnough" | "Full" | "AlreadyOwned" | "NeedsWeapon"

local Crafting = {}

-- What a recipe adds to the inventory (nothing for a weapon upgrade).
local function gainOf(recipe: Recipes.RecipeDefinition): { [any]: number }
    local output = recipe.output
    return if output ~= nil then { [output] = recipe.outputAmount } else {}
end

--[[
    `weaponTier` is the player's weapon tier (1 if left out). A weapon upgrade needs the
    tier just below it, and can't be made again once owned.
]]

function Crafting.canCraft(
    items: Inventory.Items,
    level: number,
    recipeId: unknown,
    capacity: number,
    weaponTier: number?
): (boolean, CraftFailReason?)
    if not Recipes.isRecipeId(recipeId) then
        return false, "UnknownRecipe"
    end
    local recipe = Recipes.get(recipeId :: Recipes.RecipeId)
    if level < recipe.unlockLevel then
        return false, "LevelTooLow"
    end
    local upgrade = recipe.weaponTier
    if upgrade ~= nil then
        local tier = weaponTier or 1
        if tier >= upgrade then
            return false, "AlreadyOwned"
        elseif tier < upgrade - 1 then
            return false, "NeedsWeapon"
        end
    end
    local ok: boolean, reason: Inventory.FailReason? =
        Inventory.canExchange(items, recipe.cost, gainOf(recipe), capacity)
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
    capacity: number,
    weaponTier: number?
): (boolean, CraftFailReason?)
    local ok: boolean, reason: CraftFailReason? = Crafting.canCraft(items, level, recipeId, capacity, weaponTier)
    if not ok then
        return false, reason
    end
    local recipe = Recipes.get(recipeId :: Recipes.RecipeId)
    Inventory.exchange(items, recipe.cost, gainOf(recipe), capacity)
    return true, nil
end

return table.freeze(Crafting)
