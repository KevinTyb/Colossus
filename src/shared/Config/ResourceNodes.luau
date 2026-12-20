--!strict

--[[
    Resource node types. A node in the world is a Part tagged "ResourceNode"
    with a "NodeType" attribute naming one of these.

    Each player has their own cooldown per node, so players never compete for a deposit.
    Yields are tuned so the Groundskeeper can be restored in about 10 to 15 minutes.
]]

local Items = require("./Items")

export type NodeTypeId =
    "IronVein"
    | "CopperVein"
    | "ScrapPile"
    | "CrystalCluster"
    | "RichIronVein"
    | "RichCopperVein"
    | "RuinSalvage"
    | "CrystalDeposit"
    | "RichCrystalDeposit"
    | "AncientAlloyDeposit"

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
    -- Players below this level don't see the deposit at all (GDD: advanced deposits
    -- are revealed at level 4). 1 for ordinary deposits.
    revealLevel: number,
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
        revealLevel = 1,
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
        revealLevel = 1,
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
        revealLevel = 1,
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
        revealLevel = 1,
        scanInfo = "Soft energy crystals, still faintly charged. They power ancient machines.",
    }),
    -- Advanced veins (Quarry, later Caverns): appear at level 4 and need the Tier II gauntlet.
    RichIronVein = define({
        id = "RichIronVein",
        displayName = "Rich Iron Vein",
        item = "Iron",
        yield = 5,
        cooldownSeconds = 1.5,
        holdSeconds = 1,
        maxDistance = 14,
        requiredTier = 2,
        xp = 5,
        revealLevel = 4,
        scanInfo = "A thick seam of iron, too hard for bare hands.",
    }),
    RichCopperVein = define({
        id = "RichCopperVein",
        displayName = "Rich Copper Vein",
        item = "Copper",
        yield = 5,
        cooldownSeconds = 1.5,
        holdSeconds = 1,
        maxDistance = 14,
        requiredTier = 2,
        xp = 5,
        revealLevel = 4,
        scanInfo = "Bright green copper in hard rock. Needs the Restorer's Blade.",
    }),
    -- Luminous Caverns: the main source of energy crystals after the Grove.
    CrystalDeposit = define({
        id = "CrystalDeposit",
        displayName = "Energy Crystal Deposit",
        item = "EnergyCrystal",
        yield = 2,
        cooldownSeconds = 2,
        holdSeconds = 1,
        maxDistance = 14,
        requiredTier = 1,
        xp = 5,
        revealLevel = 1,
        scanInfo = "Teal crystals grown through the cave rock, humming with stored energy.",
    }),
    RichCrystalDeposit = define({
        id = "RichCrystalDeposit",
        displayName = "Luminous Crystal Seam",
        item = "EnergyCrystal",
        yield = 4,
        cooldownSeconds = 2.5,
        holdSeconds = 1.2,
        maxDistance = 14,
        requiredTier = 2,
        xp = 8,
        revealLevel = 4,
        scanInfo = "A deep, bright seam of crystal. Only the Restorer's Blade can break it out.",
    }),
    -- Sentinel Ruins: broken machines to strip for circuit fragments.
    RuinSalvage = define({
        id = "RuinSalvage",
        displayName = "Sentinel Wreckage",
        item = "CircuitFragment",
        yield = 1,
        cooldownSeconds = 4,
        holdSeconds = 1.5,
        maxDistance = 14,
        requiredTier = 1,
        xp = 6,
        revealLevel = 1,
        scanInfo = "A fallen Sentinel. Its circuits can still be salvaged.",
    }),
    -- M4: three small hidden seams of the Restorers' metal, a shortcut to crafting it.
    -- Each is hidden until the player's scanner finds it (RevealFlag), and slow to refill.
    AncientAlloyDeposit = define({
        id = "AncientAlloyDeposit",
        displayName = "Ancient Alloy Seam",
        item = "AncientAlloy",
        yield = 1,
        cooldownSeconds = 20,
        holdSeconds = 1.6,
        maxDistance = 14,
        requiredTier = 2,
        xp = 15,
        revealLevel = 5,
        scanInfo = "Dark Restorer metal, still edged with light. Worth a long walk.",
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
