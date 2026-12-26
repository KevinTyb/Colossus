--!strict

local Colossi = require("../src/shared/Config/Colossi")
local GuardianGift = require("../src/shared/Restoration/GuardianGift")
local GuardianGifts = require("../src/shared/Config/GuardianGifts")
local Inventory = require("../src/shared/Inventory/Inventory")
local Items = require("../src/shared/Config/Items")
local PlayerDataSchema = require("../src/shared/PlayerData/PlayerDataSchema")
local Restoration = require("../src/shared/Restoration/Restoration")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local TODAY = 20800
local CAPACITY = 500
local ALLOY: Items.ItemId = "AncientAlloy"
local NAN: number = tonumber("nan") :: any

local function awake(): Restoration.RestorationState
    local restored: { [string]: boolean } = {}
    for _, component in Colossi.get("Guardian").components do
        restored[component.id] = true
    end
    return Restoration.sanitize({ Guardian = { restored = restored, awakened = true } })
end

test("Every gift makes sense", function()
    for i, items in GuardianGifts.Rounds do
        assert(next(items) ~= nil, `gift {i} is empty`)
        for id, amount in items do
            assert(Items.isItemId(id), `{id} is no item`)
            assert(amount > 0 and amount <= 20 and amount % 1 == 0, `{id}: {amount}`)
        end
    end
    for _, line in GuardianGifts.Lines do
        assert(#line > 0 and #line <= 110, `too long for one line: {line}`)
    end
end)

test("Nothing waits while he sleeps", function()
    local state = GuardianGift.new()
    assert(not GuardianGift.isWaiting(state, Restoration.new(), TODAY), "asleep")
    assertEqual(GuardianGift.take(state, Restoration.new(), TODAY), nil, "nothing to take")
    assertEqual(state.taken, 0, "not counted")
end)

test("One gift a day, from the day he wakes", function()
    local state, world = GuardianGift.new(), awake()
    assert(GuardianGift.isWaiting(state, world, TODAY), "the first waits at once")
    assert(GuardianGift.take(state, world, TODAY) ~= nil, "taken")
    assert(not GuardianGift.isWaiting(state, world, TODAY), "no second one")
    assertEqual(GuardianGift.take(state, world, TODAY), nil, "not twice")
    assert(GuardianGift.isWaiting(state, world, TODAY + 1), "another tomorrow")
end)

test("The next gift is the one shown, and comes round", function()
    local state, world = GuardianGift.new(), awake()
    local special = 0
    for i = 1, 40 do
        local shown = GuardianGift.next(state)
        local taken = GuardianGift.take(state, world, TODAY + i) :: GuardianGift.Gift
        assertEqual(taken.line, shown.line, "the same line")
        for id: Items.ItemId, amount in shown.items do
            assertEqual(taken.items[id] :: any, amount, `gift {i}: {id}`)
        end
        assertEqual(taken.isSpecial, i % GuardianGifts.SpecialEvery == 0, `gift {i} special`)
        assertEqual(taken.items[ALLOY] :: any, if taken.isSpecial then 1 else nil, `gift {i} alloy`)
        special += if taken.isSpecial then 1 else 0
    end
    assertEqual(special, 5, "special gifts")
    assertEqual(GuardianGifts.Rounds[1][ALLOY] :: any, nil, "the list itself never changes")
end)

test("Staying away costs nothing", function()
    local daily, seldom, world = GuardianGift.new(), GuardianGift.new(), awake()
    for i = 1, 14 do
        local one = GuardianGift.take(daily, world, TODAY + i) :: GuardianGift.Gift
        local other = GuardianGift.take(seldom, world, TODAY + i * 9) :: GuardianGift.Gift
        assertEqual(other.line, one.line, `gift {i}`)
        assertEqual(other.isSpecial, one.isSpecial, `gift {i} special`)
    end
end)

test("A gift waits when nothing of it can be carried", function()
    local gift = GuardianGift.next(GuardianGift.new())
    local inventory = Inventory.new()
    assert(GuardianGift.fits(gift, inventory, CAPACITY), "room for all")
    for id: Items.ItemId in gift.items do
        assert(GuardianGift.fits(gift, inventory, CAPACITY), "room for some")
        Inventory.add(inventory, id, CAPACITY, CAPACITY)
    end
    assert(not GuardianGift.fits(gift, inventory, CAPACITY), "no room")
end)

test("What was saved comes back, and nonsense doesn't", function()
    local state = GuardianGift.sanitize({ day = TODAY, taken = 12 })
    assertEqual(state.day, TODAY, "day")
    assertEqual(state.taken, 12, "taken")
    for _, raw in { false, "x", { day = "x", taken = NAN }, { day = -4, taken = -1 } } :: { any } do
        local clean = GuardianGift.sanitize(raw)
        assertEqual(clean.day, 0, "no day")
        assertEqual(clean.taken, 0, "none")
    end
    assertEqual(PlayerDataSchema.sanitize({ SchemaVersion = 6 }).GuardianGift.taken, 0, "older save")
    local kept = PlayerDataSchema.sanitize({ SchemaVersion = 7, GuardianGift = { day = TODAY, taken = 3 } })
    assertEqual(kept.GuardianGift.taken, 3, "kept")
end)

TestHelpers.finish("GuardianGift")
