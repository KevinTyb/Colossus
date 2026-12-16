--!strict

--[[
    Resource node types. A node in the world is a Part tagged "ResourceNode"
    with a "NodeType" attribute naming one of these.

    Each player has their own cooldown per node, so players never compete for a deposit.
    Yields are tuned so the Groundskeeper can be restored in about 10 to 15 minutes.
]]

local Items = require("./Items")

export type NodeTypeId = "IronVein" | "CopperVein" | "ScrapPile" | "CrystalCluster"

export type NodeTypeDefinition = {
    id: NodeTypeId,
    displayName: string,
    item: Items.ItemId,
    yield: number,
    cooldownSeconds: number,
    holdSeconds: number,
    maxDistance: number,
    requiredTier: number,
    -- XP per successful mine.
    xp: number,
    -- One line shown on the scanner's info card.
    scanInfo: string,
}

local function define(definition: NodeTypeDefinition): NodeTypeDefinition
    return table.freeze(definition)
end

local definitions: { [NodeTypeId]: NodeTypeDefinition } = {
    IronVein = define({
        id = "IronVein",
        displayName = "Iron Vein",
        item = "Iron",
        yield = 3,
        cooldownSeconds = 1,
        holdSeconds = 0.75,
        maxDistance = 14,
        requiredTier = 1,
        xp = 2,
        scanInfo = "Rust-streaked ore. Used for frames and structural repairs.",
    }),
    CopperVein = define({
        id = "CopperVein",
        displayName = "Copper Vein",
        item = "Copper",
        yield = 3,
        cooldownSeconds = 1,
        holdSeconds = 0.75,
        maxDistance = 14,
        requiredTier = 1,
        xp = 2,
        scanInfo = "Green-tinged ore. Used for wiring and electrical systems.",
    }),
    ScrapPile = define({
        id = "ScrapPile",
        displayName = "Scrap Pile",
        item = "MechanicalScrap",
        yield = 2,
        cooldownSeconds = 1,
        holdSeconds = 0.5,
        maxDistance = 14,
        requiredTier = 1,
        xp = 2,
        scanInfo = "Old machine parts. Useful for repairs and equipment.",
    }),
    CrystalCluster = define({
        id = "CrystalCluster",
        displayName = "Soft Crystal Cluster",
        item = "EnergyCrystal",
        yield = 1,
        cooldownSeconds = 2,
        holdSeconds = 1,
        maxDistance = 14,
        requiredTier = 1,
        xp = 4,
        scanInfo = "Soft energy crystals, still faintly charged. They power ancient machines.",
    }),
}
table.freeze(definitions)

local ResourceNodes = {}

ResourceNodes.definitions = definitions

function ResourceNodes.isNodeTypeId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: NodeTypeId] ~= nil
end

function ResourceNodes.get(id: NodeTypeId): NodeTypeDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown node type: {id}`, 2)
    end
    return definition
end

return table.freeze(ResourceNodes)
