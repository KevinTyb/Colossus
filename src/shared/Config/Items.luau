--!strict

export type ItemId =
    "Iron"
    | "Copper"
    | "MechanicalScrap"
    | "EnergyCrystal"
    | "CircuitFragment"
    | "AncientAlloy"
    | "ReinforcedFrame"
    | "MechanicalActuator"
    | "ConductiveWiring"
    | "EnergyConduit"
    | "AdvancedCircuit"

export type Category = "Resource" | "Component"
export type Rarity = "Common" | "Uncommon" | "Rare"

export type ItemDefinition = {
    id: ItemId,
    displayName: string,
    category: Category,
    rarity: Rarity,
}

local function define(definition: ItemDefinition): ItemDefinition
    return table.freeze(definition)
end

local definitions: { [ItemId]: ItemDefinition } = {
    Iron = define({
        id = "Iron",
        displayName = "Iron",
        category = "Resource",
        rarity = "Common",
    }),

    Copper = define({
        id = "Copper",
        displayName = "Copper",
        category = "Resource",
        rarity = "Common",
    }),

    MechanicalScrap = define({
        id = "MechanicalScrap",
        displayName = "Mechanical Scrap",
        category = "Resource",
        rarity = "Common",
    }),

    EnergyCrystal = define({
        id = "EnergyCrystal",
        displayName = "Energy Crystal",
        category = "Resource",
        rarity = "Uncommon",
    }),

    CircuitFragment = define({
        id = "CircuitFragment",
        displayName = "Circuit Fragment",
        category = "Resource",
        rarity = "Rare",
    }),

    AncientAlloy = define({
        id = "AncientAlloy",
        displayName = "Ancient Alloy",
        category = "Resource",
        rarity = "Rare",
    }),

    ReinforcedFrame = define({
        id = "ReinforcedFrame",
        displayName = "Reinforced Frame",
        category = "Component",
        rarity = "Common",
    }),

    MechanicalActuator = define({
        id = "MechanicalActuator",
        displayName = "Mechanical Actuator",
        category = "Component",
        rarity = "Common",
    }),

    ConductiveWiring = define({
        id = "ConductiveWiring",
        displayName = "Conductive Wiring",
        category = "Component",
        rarity = "Common",
    }),

    EnergyConduit = define({
        id = "EnergyConduit",
        displayName = "Energy Conduit",
        category = "Component",
        rarity = "Uncommon",
    }),

    AdvancedCircuit = define({
        id = "AdvancedCircuit",
        displayName = "Advanced Circuit",
        category = "Component",
        rarity = "Rare",
    }),
}

table.freeze(definitions)

local Items = {}

Items.definitions = definitions

local order: { ItemId } = {
    "Iron",
    "Copper",
    "MechanicalScrap",
    "EnergyCrystal",
    "CircuitFragment",
    "AncientAlloy",
    "ReinforcedFrame",
    "MechanicalActuator",
    "ConductiveWiring",
    "EnergyConduit",
    "AdvancedCircuit",
}

table.freeze(order)
Items.order = order

function Items.isItemId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: ItemId] ~= nil
end

function Items.get(id: ItemId): ItemDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown item id: {id}`, 2)
    end
    return definition
end

return table.freeze(Items)
