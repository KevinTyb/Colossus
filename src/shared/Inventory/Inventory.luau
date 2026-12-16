--!strict

local Items = require("../Config/Items")

type ItemId = Items.ItemId

export type Items = { [ItemId]: number }
export type Cost = { [ItemId]: number }
export type FailReason = "NotEnough" | "Full"

local Inventory = {}

local function assertValidAmount(amount: number)
    if
        type(amount) ~= "number"
        or amount ~= amount -- NaN is the only value not equal to itself
        or amount == math.huge
        or math.floor(amount) ~= amount
        or amount < 1
    then
        error(`Invalid amount: {tostring(amount)}`, 3)
    end
end

local function assertItemId(id: ItemId)
    if not Items.isItemId(id) then
        error(`Unknown item id: {tostring(id)}`, 3)
    end
end

local function assertValidCost(cost: Cost)
    for id: ItemId, amount: number in cost do
        assertItemId(id)
        assertValidAmount(amount)
    end
end

function Inventory.new(): Items
    return {}
end

function Inventory.get(items: Items, id: ItemId): number
    return items[id] or 0
end

function Inventory.add(items: Items, id: ItemId, amount: number, capacity: number): (number, number)
    assertItemId(id)
    assertValidAmount(amount)
    local current = items[id] or 0
    local space = math.max(capacity - current, 0)
    local added = math.min(amount, space)
    if added > 0 then
        items[id] = current + added
    end
    return added, amount - added
end

function Inventory.remove(items: Items, id: ItemId, amount: number): (boolean, FailReason?)
    assertItemId(id)
    assertValidAmount(amount)
    local current = items[id] or 0
    if current < amount then
        return false, "NotEnough"
    end
    local remaining = current - amount
    if remaining == 0 then
        items[id] = nil
    else
        items[id] = remaining
    end
    return true, nil
end

function Inventory.has(items: Items, id: ItemId, amount: number): boolean
    assertItemId(id)
    assertValidAmount(amount)
    return (items[id] or 0) >= amount
end

function Inventory.canAfford(items: Items, cost: Cost): boolean
    assertValidCost(cost)
    for id: ItemId, amount: number in cost do
        if (items[id] or 0) < amount then
            return false
        end
    end
    return true
end

function Inventory.spend(items: Items, cost: Cost): (boolean, FailReason?)
    if not Inventory.canAfford(items, cost) then
        return false, "NotEnough"
    end
    for id: ItemId, amount: number in cost do
        local remaining = (items[id] or 0) - amount
        if remaining == 0 then
            items[id] = nil
        else
            items[id] = remaining
        end
    end
    return true, nil
end

local function planExchange(items: Items, cost: Cost, gain: Cost, capacity: number): (Items?, FailReason?)
    assertValidCost(cost)
    assertValidCost(gain)
    local final: Items = {}
    for id: ItemId, amount: number in cost do
        final[id] = (final[id] or (items[id] or 0)) - amount
    end
    for id: ItemId, amount: number in gain do
        final[id] = (final[id] or (items[id] or 0)) + amount
    end
    for _, count in final do
        if count < 0 then
            return nil, "NotEnough"
        end
    end
    for id: ItemId, count: number in final do
        local before = items[id] or 0
        if count > before and count > capacity then
            return nil, "Full"
        end
    end
    return final, nil
end

function Inventory.canExchange(items: Items, cost: Cost, gain: Cost, capacity: number): (boolean, FailReason?)
    local plan: Items?, reason: FailReason? = planExchange(items, cost, gain, capacity)
    return plan ~= nil, reason
end

function Inventory.exchange(items: Items, cost: Cost, gain: Cost, capacity: number): (boolean, FailReason?)
    local plan: Items?, reason: FailReason? = planExchange(items, cost, gain, capacity)
    if plan == nil then
        return false, reason
    end
    for id: ItemId, count: number in plan do
        if count == 0 then
            items[id] = nil
        else
            items[id] = count
        end
    end
    return true, nil
end

function Inventory.snapshot(items: Items): Items
    return table.clone(items)
end

function Inventory.sanitize(raw: unknown): Items
    local clean: Items = {}
    if type(raw) ~= "table" then
        return clean
    end
    for key, value in raw :: { [any]: any } do
        if Items.isItemId(key) and type(value) == "number" and value == value and value ~= math.huge then
            local whole = math.floor(value)
            if whole >= 1 then
                clean[key :: ItemId] = whole
            end
        end
    end
    return clean
end

return table.freeze(Inventory)
