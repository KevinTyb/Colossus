--!strict

--[[
    The Guardian's daily gift: pure rules, shared by the server and the client (what is in it:
    Config/GuardianGifts).

    Once he is awake, one gift waits in the bowl at his feet every day. Days are those of the
    expedition board (they turn at midnight UTC). Days you don't come are simply days without a
    gift: what comes next only counts the gifts you took, so nothing is ever lost by staying away.
]]

local Colossi = require("../Config/Colossi")
local GuardianGifts = require("../Config/GuardianGifts")
local Inventory = require("../Inventory/Inventory")
local Items = require("../Config/Items")
local Restoration = require("./Restoration")

export type State = {
    -- The day the last one was taken (0 for never), and how many so far.
    day: number,
    taken: number,
}
export type Gift = { items: GuardianGifts.Contents, line: string, isSpecial: boolean }

local GIVER: Colossi.ColossusId = "Guardian"

local GuardianGift = {}

function GuardianGift.new(): State
    return { day = 0, taken = 0 }
end

-- Whether one waits for this player today.
function GuardianGift.isWaiting(state: State, restoration: Restoration.RestorationState, today: number): boolean
    return Restoration.isAwakened(restoration, GIVER) and state.day ~= today
end

-- What the next one holds.
function GuardianGift.next(state: State): Gift
    local number = state.taken + 1
    local items: GuardianGifts.Contents = table.clone(GuardianGifts.Rounds[(number - 1) % #GuardianGifts.Rounds + 1])
    local isSpecial = number % GuardianGifts.SpecialEvery == 0
    if isSpecial then
        for id: Items.ItemId, amount in GuardianGifts.Special do
            items[id] = (items[id] or 0) + amount
        end
    end
    local line = if isSpecial
        then GuardianGifts.SpecialLine
        else GuardianGifts.Lines[(number - 1) % #GuardianGifts.Lines + 1]
    return { items = items, line = line, isSpecial = isSpecial }
end

-- Whether at least something of it can be carried. If not, it waits.
function GuardianGift.fits(gift: Gift, inventory: Inventory.Items, capacity: number): boolean
    for id: Items.ItemId in gift.items do
        if Inventory.get(inventory, id) < capacity then
            return true
        end
    end
    return false
end

-- Takes today's, and says what was in it, so the caller can give it. Nil if none waits.
function GuardianGift.take(state: State, restoration: Restoration.RestorationState, today: number): Gift?
    if not GuardianGift.isWaiting(state, restoration, today) then
        return nil
    end
    local gift = GuardianGift.next(state)
    state.day = today
    state.taken += 1
    return gift
end

local function whole(value: unknown): number
    if type(value) ~= "number" or value ~= value or value < 0 then
        return 0
    end
    return math.floor(math.min(value, 1e9))
end

-- A clean state from whatever was loaded. Never errors.
function GuardianGift.sanitize(raw: unknown): State
    if type(raw) ~= "table" then
        return GuardianGift.new()
    end
    local source = raw :: { [any]: any }
    return { day = whole(source.day), taken = whole(source.taken) }
end

return table.freeze(GuardianGift)
