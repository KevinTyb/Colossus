--!strict

--[[
    Colossus definitions for Verdant Valley.

    A Colossus is an ordered list of components. Each component has a requirement:
    a resource cost, a quest item, or both. When every component is restored the
    Colossus can be awakened, which grants its rewards.

    Numbers are provisional (GDD v2). The Guardian is added in M4.
]]

local Items = require("./Items")
local QuestItems = require("./QuestItems")

export type ColossusId = "Groundskeeper"
export type ComponentId = "Frame" | "Actuator" | "EnergySystem" | "Core"

export type ComponentDefinition = {
    id: ComponentId,
    displayName: string,
    cost: { [Items.ItemId]: number },
    questItem: QuestItems.QuestItemId?,
    -- XP for repairing it.
    xp: number,
}

export type ColossusDefinition = {
    id: ColossusId,
    displayName: string,
    components: { ComponentDefinition },
    awakeningReward: { [Items.ItemId]: number },
    awakeningXp: number,
    -- The gauntlet tier awakening grants, if any. Awakening never lowers a player's tier.
    awakeningGauntletTier: number?,
}

local function defineComponent(definition: ComponentDefinition): ComponentDefinition
    table.freeze(definition.cost)
    return table.freeze(definition)
end

local groundskeeperComponents: { ComponentDefinition } = {
    defineComponent({
        id = "Frame",
        displayName = "Structural Frame",
        -- Crafted at the Camp workbench, so the first awakening teaches crafting (Kevin, 16 Dec 2026).
        cost = { ReinforcedFrame = 1 },
        xp = 15,
    }),
    defineComponent({
        id = "Actuator",
        displayName = "Damaged Actuator",
        cost = { Copper = 5, Iron = 5 },
        xp = 15,
    }),
    defineComponent({
        id = "EnergySystem",
        displayName = "Energy System",
        cost = { EnergyCrystal = 5 },
        xp = 15,
    }),
    defineComponent({
        id = "Core",
        displayName = "Central Core",
        cost = {},
        questItem = "GroundskeeperCore",
        xp = 15,
    }),
}
table.freeze(groundskeeperComponents)

local groundskeeperReward: { [Items.ItemId]: number } = { Iron = 10, Copper = 10, MechanicalScrap = 10 }
table.freeze(groundskeeperReward)

local definitions: { [ColossusId]: ColossusDefinition } = {
    Groundskeeper = table.freeze({
        id = "Groundskeeper" :: ColossusId,
        displayName = "The Groundskeeper",
        components = groundskeeperComponents,
        awakeningReward = groundskeeperReward,
        awakeningXp = 50,
        awakeningGauntletTier = 2,
    }),
}
table.freeze(definitions)

local Colossi = {}

Colossi.definitions = definitions

function Colossi.isColossusId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: ColossusId] ~= nil
end

function Colossi.get(id: ColossusId): ColossusDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown colossus id: {id}`, 2)
    end
    return definition
end

-- Returns the component definition, or nil if the colossus has no such component.
function Colossi.findComponent(colossusId: ColossusId, componentId: string): ComponentDefinition?
    local colossus = definitions[colossusId]
    if colossus == nil then
        return nil
    end
    for _, definition in colossus.components do
        if definition.id == componentId then
            return definition
        end
    end
    return nil
end

-- A short, readable requirement such as "10 Iron, 5 Mechanical Scrap".
function Colossi.describeRequirement(component: ComponentDefinition): string
    local parts: { string } = {}
    for _, itemId: Items.ItemId in Items.order do
        local amount = component.cost[itemId]
        if amount ~= nil then
            table.insert(parts, `{amount} {Items.get(itemId).displayName}`)
        end
    end
    local questItem: QuestItems.QuestItemId? = component.questItem
    if questItem ~= nil then
        table.insert(parts, QuestItems.get(questItem).displayName)
    end
    return table.concat(parts, ", ")
end

return table.freeze(Colossi)
