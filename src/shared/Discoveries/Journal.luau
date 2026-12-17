--!strict

--[[
    The player's found discoveries, as saved: { [DiscoveryId]: true }.
    Pure rules for recording a find and the collection reward, tested in Lune.
]]

local Discoveries = require("../Config/Discoveries")

export type Found = { [Discoveries.DiscoveryId]: boolean }

export type RecordResult = {
    -- False if the player had already found it (nothing changes).
    isNew: boolean,
    -- XP to award: the discovery's own, plus the collection bonus on the last one.
    xp: number,
    -- True only for the find that completes the collection.
    completed: boolean,
}

local Journal = {}

function Journal.new(): Found
    return {}
end

-- Keeps only known discoveries marked true.
function Journal.sanitize(raw: unknown): Found
    local clean: Found = {}
    if type(raw) ~= "table" then
        return clean
    end
    for key, value in raw :: { [any]: any } do
        if Discoveries.isDiscoveryId(key) and value == true then
            clean[key :: Discoveries.DiscoveryId] = true
        end
    end
    return clean
end

function Journal.has(found: Found, id: Discoveries.DiscoveryId): boolean
    return found[id] == true
end

function Journal.count(found: Found): number
    local count = 0
    for _, id: Discoveries.DiscoveryId in Discoveries.order do
        if found[id] == true then
            count += 1
        end
    end
    return count
end

function Journal.total(): number
    return #Discoveries.order
end

function Journal.isComplete(found: Found): boolean
    return Journal.count(found) == Journal.total()
end

-- The title earned by the collection, or nil.
function Journal.title(found: Found): string?
    return if Journal.isComplete(found) then Discoveries.CollectionTitle else nil
end

-- Records a find. Changes `found` only if it's new.
function Journal.record(found: Found, id: Discoveries.DiscoveryId): RecordResult
    if not Discoveries.isDiscoveryId(id) then
        error(`Unknown discovery: {id}`, 2)
    end
    if found[id] == true then
        return { isNew = false, xp = 0, completed = false }
    end
    found[id] = true
    local completed = Journal.isComplete(found)
    local xp = Discoveries.get(id).xp + (if completed then Discoveries.CollectionXp else 0)
    return { isNew = true, xp = xp, completed = completed }
end

function Journal.snapshot(found: Found): Found
    return table.clone(found)
end

return table.freeze(Journal)
