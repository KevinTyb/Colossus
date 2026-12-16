--!strict

--[[
    Crafting recipes (GDD v2, "Crafting recipes", provisional numbers).

    M2 has the recipes for levels 1 to 3. Ancient Alloy, the advanced circuit and the
    Powered Gauntlet are added in M4, when their inputs exist in the world.
    Crafting happens at a workbench (a part tagged "Workbench") and is checked on the server.
]]

local Items = require("./Items")

export type RecipeId = "ReinforcedFrame" | "MechanicalActuator" | "ConductiveWiring" | "EnergyConduit"

export type RecipeDefinition = {
    id: RecipeId,
    displayName: string,
    cost: { [Items.ItemId]: number },
    output: Items.ItemId,
    outputAmount: number,
    unlockLevel: number,
    xp: number,
}

local function define(definition: RecipeDefinition): RecipeDefinition
    table.freeze(definition.cost)
    return table.freeze(definition)
end

local definitions: { [RecipeId]: RecipeDefinition } = {
    ReinforcedFrame = define({
        id = "ReinforcedFrame",
        displayName = "Reinforced Frame",
        cost = { Iron = 15, MechanicalScrap = 5 },
        output = "ReinforcedFrame",
        outputAmount = 1,
        unlockLevel = 1,
        xp = 10,
    }),
    MechanicalActuator = define({
        id = "MechanicalActuator",
        displayName = "Mechanical Actuator",
        cost = { Iron = 10, Copper = 5, MechanicalScrap = 5 },
        output = "MechanicalActuator",
        outputAmount = 1,
        unlockLevel = 2,
        xp = 12,
    }),
    ConductiveWiring = define({
        id = "ConductiveWiring",
        displayName = "Conductive Wiring",
        cost = { Copper = 10 },
        output = "ConductiveWiring",
        outputAmount = 1,
        unlockLevel = 3,
        xp = 10,
    }),
    EnergyConduit = define({
        id = "EnergyConduit",
        displayName = "Energy Conduit",
        cost = { EnergyCrystal = 5, Copper = 5 },
        output = "EnergyConduit",
        outputAmount = 1,
        unlockLevel = 3,
        xp = 14,
    }),
}
table.freeze(definitions)

-- Display order in the crafting panel: by unlock level, then as listed here.
local order: { RecipeId } = { "ReinforcedFrame", "MechanicalActuator", "ConductiveWiring", "EnergyConduit" }
table.freeze(order)

local Recipes = {}

Recipes.definitions = definitions
Recipes.order = order

function Recipes.isRecipeId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: RecipeId] ~= nil
end

function Recipes.get(id: RecipeId): RecipeDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown recipe id: {id}`, 2)
    end
    return definition
end

-- Recipe names unlocked at exactly this level, in panel order. Used for level-up messages.
function Recipes.unlockedAt(level: number): { string }
    local names: { string } = {}
    for _, id: RecipeId in order do
        local recipe = definitions[id]
        if recipe.unlockLevel == level then
            table.insert(names, recipe.displayName)
        end
    end
    return names
end

-- A short, readable cost such as "15 Iron, 5 Mechanical Scrap".
function Recipes.describeCost(recipe: RecipeDefinition): string
    local parts: { string } = {}
    for _, itemId: Items.ItemId in Items.order do
        local amount = recipe.cost[itemId]
        if amount ~= nil then
            table.insert(parts, `{amount} {Items.get(itemId).displayName}`)
        end
    end
    return table.concat(parts, ", ")
end

return table.freeze(Recipes)
