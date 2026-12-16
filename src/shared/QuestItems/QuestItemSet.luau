--!strict

--[[
    Pure rules for the set of quest items a player holds.
    Shape: { [QuestItemId]: true }. A missing key means "not held".
]]

local QuestItems = require("../Config/QuestItems")

type QuestItemId = QuestItems.QuestItemId

export type QuestItemSet = { [QuestItemId]: boolean }

local QuestItemSet = {}

local function assertQuestItemId(id: QuestItemId)
    if not QuestItems.isQuestItemId(id) then
        error(`Unknown quest item id: {tostring(id)}`, 3)
    end
end

function QuestItemSet.new(): QuestItemSet
    return {}
end

function QuestItemSet.has(set: QuestItemSet, id: QuestItemId): boolean
    assertQuestItemId(id)
    return set[id] == true
end

-- Gives the item. Returns false if the player already holds it (quest items never stack).
function QuestItemSet.grant(set: QuestItemSet, id: QuestItemId): boolean
    assertQuestItemId(id)
    if set[id] == true then
        return false
    end
    set[id] = true
    return true
end

-- Takes the item away. Returns false if the player did not hold it.
function QuestItemSet.take(set: QuestItemSet, id: QuestItemId): boolean
    assertQuestItemId(id)
    if set[id] ~= true then
        return false
    end
    set[id] = nil
    return true
end

function QuestItemSet.snapshot(set: QuestItemSet): QuestItemSet
    return table.clone(set)
end

-- Cleans data loaded from a save: keeps only known ids whose value is exactly true.
function QuestItemSet.sanitize(raw: unknown): QuestItemSet
    local clean: QuestItemSet = {}
    if type(raw) ~= "table" then
        return clean
    end
    for key, value in raw :: { [any]: any } do
        if QuestItems.isQuestItemId(key) and value == true then
            clean[key :: QuestItemId] = true
        end
    end
    return clean
end

return table.freeze(QuestItemSet)
