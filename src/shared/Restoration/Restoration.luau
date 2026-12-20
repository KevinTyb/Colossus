--!strict

--[[
    Pure restoration rules. No Roblox services, no yielding.

    State shape (saved per player):
        { [ColossusId]: { restored: { [ComponentId]: true }, awakened: boolean } }

    A Colossus with no entry has nothing restored and is not awakened.

    Invariants:
    1. A component is restored only after its full requirement was paid in one step.
    2. Restoring never half-pays: resources and the quest item are taken together or not at all.
    3. A Colossus is awakened only once, and only when every component is restored.
]]

local Colossi = require("../Config/Colossi")
local Inventory = require("../Inventory/Inventory")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Items = require("../Config/Items")
local QuestItems = require("../Config/QuestItems")

type ColossusId = Colossi.ColossusId
type ComponentId = Colossi.ComponentId

export type ColossusProgress = {
    restored: { [ComponentId]: boolean },
    awakened: boolean,
}

export type RestorationState = { [ColossusId]: ColossusProgress }

export type RestoreFailReason =
    "UnknownComponent"
    | "AlreadyRestored"
    | "NotEnough"
    | "MissingQuestItem"
    | "AlreadyAwakened"
    | "OthersFirst"

export type AwakenFailReason = "AlreadyAwakened" | "NotAllRestored"

local Restoration = {}

local function assertColossusId(colossusId: ColossusId)
    if not Colossi.isColossusId(colossusId) then
        error(`Unknown colossus id: {tostring(colossusId)}`, 3)
    end
end

-- Returns the progress entry, creating it if needed.
local function progressFor(state: RestorationState, colossusId: ColossusId): ColossusProgress
    local progress = state[colossusId]
    if progress == nil then
        local created: ColossusProgress = { restored = {}, awakened = false }
        state[colossusId] = created
        return created
    end
    return progress
end

function Restoration.new(): RestorationState
    return {}
end

function Restoration.isRestored(state: RestorationState, colossusId: ColossusId, componentId: ComponentId): boolean
    assertColossusId(colossusId)
    local progress = state[colossusId]
    return progress ~= nil and progress.restored[componentId] == true
end

function Restoration.isAwakened(state: RestorationState, colossusId: ColossusId): boolean
    assertColossusId(colossusId)
    local progress = state[colossusId]
    return progress ~= nil and progress.awakened
end

function Restoration.restoredCount(state: RestorationState, colossusId: ColossusId): number
    assertColossusId(colossusId)
    local progress = state[colossusId]
    if progress == nil then
        return 0
    end
    local count = 0
    for _, component in Colossi.get(colossusId).components do
        if progress.restored[component.id] == true then
            count += 1
        end
    end
    return count
end

function Restoration.canRestore(
    state: RestorationState,
    items: Inventory.Items,
    questItems: QuestItemSet.QuestItemSet,
    colossusId: ColossusId,
    componentId: string
): (boolean, RestoreFailReason?)
    assertColossusId(colossusId)

    local component = Colossi.findComponent(colossusId, componentId)
    if component == nil then
        return false, "UnknownComponent"
    end
    if Restoration.isAwakened(state, colossusId) then
        return false, "AlreadyAwakened"
    end
    if Restoration.isRestored(state, colossusId, component.id) then
        return false, "AlreadyRestored"
    end
    if
        component.last == true
        and Restoration.restoredCount(state, colossusId) < #Colossi.get(colossusId).components - 1
    then
        return false, "OthersFirst"
    end
    local questItem: QuestItems.QuestItemId? = component.questItem
    if questItem ~= nil and not QuestItemSet.has(questItems, questItem) then
        return false, "MissingQuestItem"
    end
    if next(component.cost) ~= nil and not Inventory.canAfford(items, component.cost) then
        return false, "NotEnough"
    end
    return true, nil
end

-- Pays the component's requirement and marks it restored, or changes nothing.
function Restoration.restore(
    state: RestorationState,
    items: Inventory.Items,
    questItems: QuestItemSet.QuestItemSet,
    colossusId: ColossusId,
    componentId: string
): (boolean, RestoreFailReason?)
    local ok: boolean, reason: RestoreFailReason? =
        Restoration.canRestore(state, items, questItems, colossusId, componentId)
    if not ok then
        return false, reason
    end

    -- canRestore succeeded, so the component exists and every check below passes.
    local component = Colossi.findComponent(colossusId, componentId) :: Colossi.ComponentDefinition
    if next(component.cost) ~= nil then
        Inventory.spend(items, component.cost)
    end
    local questItem: QuestItems.QuestItemId? = component.questItem
    if questItem ~= nil then
        QuestItemSet.take(questItems, questItem)
    end
    progressFor(state, colossusId).restored[component.id] = true
    return true, nil
end

function Restoration.canAwaken(state: RestorationState, colossusId: ColossusId): (boolean, AwakenFailReason?)
    assertColossusId(colossusId)
    if Restoration.isAwakened(state, colossusId) then
        return false, "AlreadyAwakened"
    end
    if Restoration.restoredCount(state, colossusId) < #Colossi.get(colossusId).components then
        return false, "NotAllRestored"
    end
    return true, nil
end

--[[
    Awakens the Colossus and adds its reward to the inventory.
    Returns the amounts actually added (a full stack keeps its overflow out, as with any add).
]]
function Restoration.awaken(
    state: RestorationState,
    items: Inventory.Items,
    colossusId: ColossusId,
    capacity: number
): (boolean, AwakenFailReason?, Inventory.Items?)
    local ok: boolean, reason: AwakenFailReason? = Restoration.canAwaken(state, colossusId)
    if not ok then
        return false, reason, nil
    end

    progressFor(state, colossusId).awakened = true

    local granted: Inventory.Items = {}
    for _, id: Items.ItemId in Items.order do
        local amount = Colossi.get(colossusId).awakeningReward[id]
        if amount ~= nil then
            local added = Inventory.add(items, id, amount, capacity)
            if added > 0 then
                granted[id] = added
            end
        end
    end
    return true, nil, granted
end

-- True if any component of any Colossus takes this quest item.
function Restoration.usesQuestItem(questItemId: QuestItems.QuestItemId): boolean
    for _, colossus in Colossi.definitions do
        for _, component in colossus.components do
            if component.questItem == questItemId then
                return true
            end
        end
    end
    return false
end

--[[
    Whether a pickup of this quest item should be offered: a part's item while some
    component still needs it, or a keepsake no repair uses (the Ancient Access Key,
    kept for Echo) while the player doesn't hold it.
]]
function Restoration.offersQuestItem(
    state: RestorationState,
    held: QuestItemSet.QuestItemSet,
    questItemId: QuestItems.QuestItemId
): boolean
    if QuestItemSet.has(held, questItemId) then
        return false
    end
    if Restoration.usesQuestItem(questItemId) then
        return Restoration.needsQuestItem(state, questItemId)
    end
    return true
end

-- True if some component that is not yet restored still needs this quest item.
-- Used so a pickup can't hand out a core that has already been installed.
function Restoration.needsQuestItem(state: RestorationState, questItemId: QuestItems.QuestItemId): boolean
    for colossusId: ColossusId, colossus in Colossi.definitions do
        for _, component in colossus.components do
            if component.questItem == questItemId and not Restoration.isRestored(state, colossusId, component.id) then
                return true
            end
        end
    end
    return false
end

-- Deep copy, safe to send to a client.
function Restoration.snapshot(state: RestorationState): RestorationState
    local copy: RestorationState = {}
    for colossusId: ColossusId, progress: ColossusProgress in state do
        copy[colossusId] = { restored = table.clone(progress.restored), awakened = progress.awakened }
    end
    return copy
end

-- Cleans data loaded from a save. Unknown colossi and components are dropped.
function Restoration.sanitize(raw: unknown): RestorationState
    local clean: RestorationState = {}
    if type(raw) ~= "table" then
        return clean
    end
    for colossusKey, rawProgress in raw :: { [any]: any } do
        if Colossi.isColossusId(colossusKey) and type(rawProgress) == "table" then
            local colossusId: ColossusId = colossusKey :: ColossusId
            local progress: ColossusProgress = { restored = {}, awakened = false }
            if type(rawProgress.restored) == "table" then
                for componentKey, value in rawProgress.restored :: { [any]: any } do
                    if type(componentKey) == "string" and value == true then
                        local component = Colossi.findComponent(colossusId, componentKey)
                        if component ~= nil then
                            progress.restored[component.id] = true
                        end
                    end
                end
            end
            -- Only trust "awakened" if every component is restored, so a bad save can't skip restoration.
            local allRestored = true
            for _, component in Colossi.get(colossusId).components do
                if progress.restored[component.id] ~= true then
                    allRestored = false
                end
            end
            progress.awakened = rawProgress.awakened == true and allRestored
            clean[colossusId] = progress
        end
    end
    return clean
end

return table.freeze(Restoration)
