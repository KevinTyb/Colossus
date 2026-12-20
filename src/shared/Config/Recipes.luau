--!strict

--[[
    Crafting recipes (GDD v2, "Crafting recipes", provisional numbers).

    M2 has the recipes for levels 1 to 3. M4 adds Ancient Alloy (level 5), the Advanced
    Circuit (level 6) and the Empowered Blade (level 7), which makes no item: it reforges
    the Restorer's Blade to weapon tier 3 (`weaponTier`).
    Crafting happens at a workbench (a part tagged "Workbench") and is checked on the server.
]]

local Items = require("./Items")

export type RecipeId =
    "ReinforcedFrame"
    | "MechanicalActuator"
    | "ConductiveWiring"
    | "EnergyConduit"
    | "AncientAlloy"
    | "AdvancedCircuit"
    | "EmpoweredBlade"

-- The workbench's tabs: everyday repair parts, rare materials, and the forge.
export type RecipeTab = "Parts" | "Materials" | "Forge"

export type RecipeDefinition = {
    id: RecipeId,
    displayName: string,
    cost: { [Items.ItemId]: number },
    -- The item made, or nil for a weapon upgrade.
    output: Items.ItemId?,
    outputAmount: number,
    -- A weapon upgrade: crafting it raises the player's weapon tier to this. Needs the
    -- tier just below it, and can only be made once.
    weaponTier: number?,
    -- One line under the name in the workbench panel.
    note: string?,
    -- Which workbench tab lists it ("Parts" if left out).
    tab: RecipeTab?,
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
    AncientAlloy = define({
        id = "AncientAlloy",
        displayName = "Ancient Alloy",
        cost = { Iron = 10, MechanicalScrap = 5, EnergyCrystal = 2 },
        output = "AncientAlloy",
        outputAmount = 1,
        unlockLevel = 5,
        xp = 18,
        note = "The Restorers' metal, for the Guardian's limbs.",
        tab = "Materials",
    }),
    AdvancedCircuit = define({
        id = "AdvancedCircuit",
        displayName = "Advanced Circuit",
        cost = { CircuitFragment = 3, Copper = 5 },
        output = "AdvancedCircuit",
        outputAmount = 1,
        unlockLevel = 6,
        xp = 20,
        note = "Rebuilt from Sentinel circuits, for the Guardian's eyes.",
        tab = "Materials",
    }),
    EmpoweredBlade = define({
        id = "EmpoweredBlade",
        displayName = "Empowered Blade",
        cost = { AncientAlloy = 4, AdvancedCircuit = 2, Copper = 20 },
        output = nil,
        outputAmount = 1,
        weaponTier = 3,
        unlockLevel = 7,
        xp = 60,
        note = "Reforge the Restorer's Blade: more damage, faster mining, and it breaks the Vault seal.",
        tab = "Forge",
    }),
}
table.freeze(definitions)

-- Display order in the crafting panel: by unlock level, then as listed here.
local order: { RecipeId } = {
    "ReinforcedFrame",
    "MechanicalActuator",
    "ConductiveWiring",
    "EnergyConduit",
    "AncientAlloy",
    "AdvancedCircuit",
    "EmpoweredBlade",
}
table.freeze(order)

local Recipes = {}

-- The workbench's tabs in order, with their titles.
Recipes.tabs = table.freeze({
    table.freeze({ id = "Parts" :: RecipeTab, title = "Parts" }),
    table.freeze({ id = "Materials" :: RecipeTab, title = "Materials" }),
    table.freeze({ id = "Forge" :: RecipeTab, title = "Forge" }),
})

function Recipes.tabOf(recipe: RecipeDefinition): RecipeTab
    return recipe.tab or "Parts"
end

-- The recipes on one tab, in panel order.
function Recipes.onTab(tab: RecipeTab): { RecipeDefinition }
    local shown = {}
    for _, id: RecipeId in order do
        local recipe = definitions[id]
        if Recipes.tabOf(recipe) == tab then
            table.insert(shown, recipe)
        end
    end
    return shown
end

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
