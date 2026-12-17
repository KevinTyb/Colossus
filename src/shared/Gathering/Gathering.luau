--!strict

--[[
    Pure gathering rules. The server measures the distance and reads the clock,
    then asks these functions what happens. Time is passed in, like Cooldown.
]]

local Cooldown = require("../Util/Cooldown")
local Gauntlets = require("../Config/Gauntlets")
local Inventory = require("../Inventory/Inventory")
local ResourceNodes = require("../Config/ResourceNodes")

export type GatherFailReason = "TooFar" | "Cooldown" | "TierTooLow" | "Full"

local Gathering = {}

-- Whether a player at this level can see the deposit at all.
function Gathering.isVisibleAt(nodeType: ResourceNodes.NodeTypeDefinition, level: number): boolean
    return level >= nodeType.revealLevel
end

function Gathering.canMine(
    nodeType: ResourceNodes.NodeTypeDefinition,
    gauntletTier: number,
    lastMinedAt: number?,
    now: number,
    distance: number
): (boolean, GatherFailReason?)
    if distance ~= distance or distance > nodeType.maxDistance then
        return false, "TooFar"
    end
    if gauntletTier < nodeType.requiredTier then
        return false, "TierTooLow"
    end
    if not Cooldown.isReady(lastMinedAt, now, nodeType.cooldownSeconds) then
        return false, "Cooldown"
    end
    return true, nil
end

--[[
    Mines the node into the inventory. A stronger gauntlet gives more per mine.
    Returns ok, a reason on failure, and the amount added.
    A full stack fails with "Full" and starts no cooldown, so the caller should only
    record the mining time when ok is true.
]]
function Gathering.mine(
    items: Inventory.Items,
    nodeType: ResourceNodes.NodeTypeDefinition,
    gauntletTier: number,
    lastMinedAt: number?,
    now: number,
    distance: number,
    capacity: number
): (boolean, GatherFailReason?, number)
    local ok: boolean, reason: GatherFailReason? = Gathering.canMine(nodeType, gauntletTier, lastMinedAt, now, distance)
    if not ok then
        return false, reason, 0
    end
    local added = Inventory.add(items, nodeType.item, Gauntlets.yieldFor(nodeType.yield, gauntletTier), capacity)
    if added == 0 then
        return false, "Full", 0
    end
    return true, nil, added
end

return table.freeze(Gathering)
