--!strict

--[[
    The Sealed Archive's rules (M4 step 4). Pure: no Roblox services, tested in Lune.

    - Three dead power nodes inside the hall. Each takes one Energy Conduit, placed by
      hand. All three powered opens the inner study, which holds the Control Blueprint
      and the Ancient Access Key. Saved as flags, per player.
    - The seal over the stair down to the Warden's Vault breaks only to a strike from
      the Empowered Blade (tier 3), like the shaft rubble and Tier II. Equipment gates
      places, never level alone.
]]

local Inventory = require("../Inventory/Inventory")
local Items = require("../Config/Items")
local PlayerFlags = require("../Config/PlayerFlags")

export type NodeId = "West" | "East" | "North"
export type PlaceResult = "Powered" | "AlreadyPowered" | "NotEnough"
export type SealResult = "Broken" | "TooWeak" | "AlreadyBroken"

local NODE_FLAGS: { [NodeId]: PlayerFlags.FlagId } = {
    West = "ArchiveNodeWest",
    East = "ArchiveNodeEast",
    North = "ArchiveNodeNorth",
}
table.freeze(NODE_FLAGS)

local NODE_IDS: { NodeId } = { "West", "East", "North" }
table.freeze(NODE_IDS)

local NODE_COST: { [Items.ItemId]: number } = { EnergyConduit = 1 }
table.freeze(NODE_COST)

local SEAL_FLAG: PlayerFlags.FlagId = "VaultSealBroken"

local Archive = {
    NodeIds = NODE_IDS,
    NodeCost = NODE_COST,
    -- XP for each node, and once more for the study opening.
    NodeXp = 30,
    StudyXp = 50,
    SealFlag = SEAL_FLAG,
    SealTier = 3,
    SealXp = 40,
    -- How far from the seal a strike still reaches it, in studs.
    SealReach = 10,
}

function Archive.isNodeId(value: unknown): boolean
    return type(value) == "string" and NODE_FLAGS[value :: NodeId] ~= nil
end

function Archive.flagFor(node: NodeId): PlayerFlags.FlagId
    return NODE_FLAGS[node]
end

function Archive.isPowered(flags: PlayerFlags.Flags, node: NodeId): boolean
    return flags[NODE_FLAGS[node]] == true
end

function Archive.poweredCount(flags: PlayerFlags.Flags): number
    local count = 0
    for _, node: NodeId in NODE_IDS do
        if Archive.isPowered(flags, node) then
            count += 1
        end
    end
    return count
end

-- The inner study opens once every node is powered.
function Archive.isStudyOpen(flags: PlayerFlags.Flags): boolean
    return Archive.poweredCount(flags) == #NODE_IDS
end

-- Places an Energy Conduit in a node: spends it and sets the node's flag, or changes nothing.
function Archive.placeConduit(flags: PlayerFlags.Flags, items: Inventory.Items, node: NodeId): PlaceResult
    if Archive.isPowered(flags, node) then
        return "AlreadyPowered"
    end
    if not Inventory.canAfford(items, NODE_COST) then
        return "NotEnough"
    end
    Inventory.spend(items, NODE_COST)
    flags[NODE_FLAGS[node]] = true
    return "Powered"
end

-- What a strike on the Vault seal does for a player with this weapon tier.
function Archive.strikeSeal(tier: number, alreadyBroken: boolean): SealResult
    if alreadyBroken then
        return "AlreadyBroken"
    end
    if tier < Archive.SealTier then
        return "TooWeak"
    end
    return "Broken"
end

return table.freeze(Archive)
