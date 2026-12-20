--!strict

local Crafting = require("../src/shared/Crafting/Crafting")
local Inventory = require("../src/shared/Inventory/Inventory")
local Items = require("../src/shared/Config/Items")
local Recipes = require("../src/shared/Config/Recipes")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local CAPACITY = 500

test("Crafting swaps the cost for the output", function()
    local items: Inventory.Items = { Iron = 20, MechanicalScrap = 5 }
    local ok = Crafting.craft(items, 1, "ReinforcedFrame", CAPACITY)
    assert(ok, "Should craft")
    assertEqual(Inventory.get(items, "ReinforcedFrame"), 1, "Frame made")
    assertEqual(Inventory.get(items, "Iron"), 5, "Iron left")
    assertEqual(Inventory.get(items, "MechanicalScrap"), 0, "Scrap used up")
end)

test("Not enough materials changes nothing", function()
    local items: Inventory.Items = { Iron = 14, MechanicalScrap = 5 }
    local ok, reason = Crafting.craft(items, 1, "ReinforcedFrame", CAPACITY)
    assert(not ok, "Should fail")
    assertEqual(reason, "NotEnough" :: Crafting.CraftFailReason?, "reason")
    assertEqual(Inventory.get(items, "Iron"), 14, "Iron untouched")
    assertEqual(Inventory.get(items, "ReinforcedFrame"), 0, "Nothing made")
end)

test("A recipe above the player's level can't be crafted", function()
    local items: Inventory.Items = { Copper = 50 }
    local ok, reason = Crafting.craft(items, 2, "ConductiveWiring", CAPACITY)
    assert(not ok, "Level 2 can't make wiring")
    assertEqual(reason, "LevelTooLow" :: Crafting.CraftFailReason?, "reason")
    assertEqual(Inventory.get(items, "Copper"), 50, "Copper untouched")
    assert(Crafting.craft(items, 3, "ConductiveWiring", CAPACITY), "Level 3 can")
end)

test("Unknown or malformed recipe ids fail without erroring", function()
    local items: Inventory.Items = { Iron = 50 }
    for _, bad in { "Dragon", 42, nil, {}, "" } :: { any } do
        local ok, reason = Crafting.craft(items, 10, bad, CAPACITY)
        assert(not ok, `{tostring(bad)} should fail`)
        assertEqual(reason, "UnknownRecipe" :: Crafting.CraftFailReason?, `reason for {tostring(bad)}`)
    end
    assertEqual(Inventory.get(items, "Iron"), 50, "Iron untouched")
end)

test("A full output stack blocks crafting", function()
    local items: Inventory.Items = { Iron = 15, MechanicalScrap = 5, ReinforcedFrame = 3 }
    local ok, reason = Crafting.craft(items, 1, "ReinforcedFrame", 3)
    assert(not ok, "Should fail")
    assertEqual(reason, "Full" :: Crafting.CraftFailReason?, "reason")
    assertEqual(Inventory.get(items, "Iron"), 15, "Iron untouched")
end)

test("canCraft matches craft and changes nothing", function()
    local items: Inventory.Items = { EnergyCrystal = 5, Copper = 5 }
    assert(Crafting.canCraft(items, 3, "EnergyConduit", CAPACITY), "Should be possible")
    assertEqual(Inventory.get(items, "Copper"), 5, "canCraft spends nothing")
    assert(Crafting.craft(items, 3, "EnergyConduit", CAPACITY), "craft agrees")
    assertEqual(Inventory.get(items, "EnergyConduit"), 1, "Conduit made")
end)

test("Every recipe can be crafted from exactly its cost", function()
    for _, id: Recipes.RecipeId in Recipes.order do
        local recipe = Recipes.get(id)
        local items: Inventory.Items = table.clone(recipe.cost) :: Inventory.Items
        local tier = if recipe.weaponTier ~= nil then recipe.weaponTier - 1 else 1
        local ok, reason = Crafting.craft(items, recipe.unlockLevel, id, CAPACITY, tier)
        assert(ok, `{id} failed: {reason}`)
        local output: Items.ItemId? = recipe.output
        if output ~= nil then
            assertEqual(Inventory.get(items, output), recipe.outputAmount, `{id} output`)
        end
        for itemId: Items.ItemId in recipe.cost do
            assertEqual(Inventory.get(items, itemId), 0, `{id} used all {itemId}`)
        end
    end
end)

test("The Empowered Blade reforges the Restorer's Blade once", function()
    local function stock(): Inventory.Items
        return { AncientAlloy = 4, AdvancedCircuit = 2, Copper = 20 }
    end
    local _, bare = Crafting.canCraft(stock(), 7, "EmpoweredBlade", CAPACITY, 1)
    assertEqual(bare, "NeedsWeapon", "bare hands can't be reforged")
    local _, owned = Crafting.canCraft(stock(), 7, "EmpoweredBlade", CAPACITY, 3)
    assertEqual(owned, "AlreadyOwned", "only once")
    local _, early = Crafting.canCraft(stock(), 6, "EmpoweredBlade", CAPACITY, 2)
    assertEqual(early, "LevelTooLow", "level 7")
    local items = stock()
    assert(Crafting.craft(items, 7, "EmpoweredBlade", CAPACITY, 2), "the blade can be reforged")
    assertEqual(Inventory.get(items, "AncientAlloy"), 0, "alloy spent")
    assertEqual(Inventory.get(items, "Copper"), 0, "copper spent")
end)

test("Ancient Alloy and Advanced Circuits unlock at levels 5 and 6", function()
    assertEqual(Recipes.get("AncientAlloy").unlockLevel, 5, "alloy")
    assertEqual(Recipes.get("AdvancedCircuit").unlockLevel, 6, "circuit")
    assertEqual(Recipes.get("EmpoweredBlade").unlockLevel, 7, "blade")
end)

test("Every recipe sits on one workbench tab", function()
    local seen: { [string]: number } = {}
    for _, tab in Recipes.tabs do
        for _, recipe in Recipes.onTab(tab.id) do
            seen[recipe.id] = (seen[recipe.id] or 0) + 1
        end
    end
    for id in Recipes.definitions do
        assertEqual(seen[id], 1, `{id} on exactly one tab`)
    end
    assertEqual(Recipes.tabOf(Recipes.get("AncientAlloy")), "Materials", "alloy with the materials")
    assertEqual(Recipes.tabOf(Recipes.get("EmpoweredBlade")), "Forge", "the blade at the forge")
end)

test("unlockedAt lists the recipes for a level", function()
    assertEqual(table.concat(Recipes.unlockedAt(3), ", "), "Conductive Wiring, Energy Conduit", "level 3")
    assertEqual(#Recipes.unlockedAt(4), 0, "nothing new at 4 in M2")
end)

test("describeCost lists costs in item order", function()
    assertEqual(Recipes.describeCost(Recipes.get("ReinforcedFrame")), "15 Iron, 5 Mechanical Scrap", "frame")
end)

TestHelpers.finish("Crafting")
