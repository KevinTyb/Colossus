--!strict

local BladeColours = require("../src/shared/Config/BladeColours")
local Inventory = require("../src/shared/Inventory/Inventory")
local InventoryConfig = require("../src/shared/Config/InventoryConfig")
local Items = require("../src/shared/Config/Items")
local PlayerDataSchema = require("../src/shared/PlayerData/PlayerDataSchema")
local TestHelpers = require("./TestHelpers")
local WeeklyGoods = require("../src/shared/Expeditions/WeeklyGoods")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local DAY = 86400
-- Monday 28 December 2026, and the week it begins.
local MONDAY = 20815
local WEEK = WeeklyGoods.weekOf(MONDAY)

-- A storage filled to the top.
local function full(): Inventory.Items
    local items = Inventory.new()
    for _, item: Items.ItemId in Items.order do
        items[item] = InventoryConfig.BaseStackCapacity
    end
    return items
end

test("Every colour is sold in one week, at a price that fits into a storage", function()
    local sold: { [string]: boolean } = {}
    for _, goods in WeeklyGoods.weeks do
        assertEqual(#goods, 5, "five a week")
        for _, good in goods do
            assert(BladeColours.isColourId(good.colour), good.colour)
            assert(not sold[good.colour], `{good.colour} is there twice`)
            sold[good.colour] = true
            assert(next(good.cost) ~= nil, `{good.colour} costs something`)
            for item, amount in good.cost do
                assert(Items.isItemId(item), `{good.colour}: {item}`)
                assert(amount <= InventoryConfig.BaseStackCapacity, `{good.colour}: too much {item}`)
            end
        end
    end
    for _, colour in BladeColours.all do
        assert(sold[colour.id], `{colour.id} is never sold`)
        for _, hex in { colour.aura, colour.glow, colour.second } do
            assert(string.match(hex, "^#%x%x%x%x%x%x$") ~= nil, `{colour.id}: {hex}`)
        end
    end
end)

test("The goods change on Monday, for everybody", function()
    assertEqual(os.date("!%A", MONDAY * DAY), "Monday", "a Monday")
    assertEqual(WeeklyGoods.weekOf(MONDAY - 1), WEEK - 1, "Sunday")
    assertEqual(WeeklyGoods.weekOf(MONDAY + 6), WEEK, "the next Sunday")
    assertEqual(WeeklyGoods.weekOf(MONDAY + 7), WEEK + 1, "the next Monday")
    assert(WeeklyGoods.inWeek(WEEK) ~= WeeklyGoods.inWeek(WEEK + 1), "other goods")
    assertEqual(WeeklyGoods.inWeek(WEEK) :: any, WeeklyGoods.inWeek(WEEK + 3) :: any, "they come round")
    assertEqual(WeeklyGoods.secondsLeft(MONDAY, MONDAY * DAY), 7 * DAY, "a whole week")
    assertEqual(WeeklyGoods.secondsLeft(MONDAY + 6, (MONDAY + 7) * DAY - 60), 60, "the last minute")
end)

test("Buying takes the price and is for good", function()
    local state, items = WeeklyGoods.new(), full()
    local good = WeeklyGoods.inWeek(WEEK)[5]
    assertEqual(WeeklyGoods.buy(state, items, WEEK, good.colour), nil, "bought")
    assert(WeeklyGoods.owns(state, good.colour), "owned")
    for item: Items.ItemId, amount: number in good.cost do
        assertEqual(Inventory.get(items, item), InventoryConfig.BaseStackCapacity - amount, item :: string)
    end
    assertEqual(WeeklyGoods.buy(state, items, WEEK, good.colour), "Owned", "not twice")
    assertEqual(#WeeklyGoods.ownedColours(state), 1, "one colour")
end)

test("What isn't there or can't be paid isn't sold", function()
    local state = WeeklyGoods.new()
    local here, later = WeeklyGoods.inWeek(WEEK)[1].colour, WeeklyGoods.inWeek(WEEK + 1)[1].colour
    assertEqual(WeeklyGoods.buy(state, full(), WEEK, later), "NotHere", "another week's")
    assertEqual(WeeklyGoods.buy(state, full(), WEEK, "Gold"), "NotHere", "no such colour")
    assertEqual(WeeklyGoods.buy(state, Inventory.new(), WEEK, here), "NotEnough", "too poor")
    assertEqual(next(state.owned), nil, "nothing bought")
end)

test("Only a colour of your own can be worn", function()
    local state = WeeklyGoods.new()
    assertEqual(WeeklyGoods.worn(state, "Moss"), nil, "not owned")
    state.owned["Moss" :: BladeColours.ColourId] = true
    assertEqual((WeeklyGoods.worn(state, "Moss") :: any).id, "Moss", "owned")
    assertEqual(WeeklyGoods.worn(state, "Own"), nil, "the sword's own")
    assertEqual(WeeklyGoods.worn(state, nil), nil, "nothing chosen")
end)

test("The save keeps what was bought and throws away what isn't a colour", function()
    local raw: any = { SchemaVersion = 9, Goods = { owned = { Moss = true, Gold = true, Rust = 1 } } }
    raw.Wearing = { colour = "Moss" }
    local data = PlayerDataSchema.sanitize(raw)
    assertEqual((data.Goods.owned :: any).Moss, true, "kept")
    assertEqual((data.Goods.owned :: any).Gold, nil, "no such colour")
    assertEqual((data.Goods.owned :: any).Rust, nil, "not true")
    assertEqual(data.Wearing.colour :: any, "Moss", "their choice")
    assertEqual(PlayerDataSchema.sanitize({ Wearing = { colour = "Gold" } }).Wearing.colour, nil, "no such choice")
    assertEqual(next(PlayerDataSchema.sanitize({ SchemaVersion = 8 }).Goods.owned), nil, "an older save has none")
end)

test("A second mending costs the same every week, and three are as many as you can have", function()
    local state, items = WeeklyGoods.new(), full()
    assertEqual(WeeklyGoods.useMending(state), false, "none to use")
    assertEqual(WeeklyGoods.buyMending(state, Inventory.new()), "NotEnough", "too poor")
    assertEqual(WeeklyGoods.buyMending(state, items), nil, "bought")
    local iron = InventoryConfig.BaseStackCapacity - (WeeklyGoods.MendingCost :: any).Iron
    assertEqual(Inventory.get(items, "Iron"), iron, "paid")
    assertEqual(WeeklyGoods.buyMending(state, full()), nil, "two")
    assertEqual(WeeklyGoods.buyMending(state, full()), nil, "three")
    local rich = full()
    assertEqual(WeeklyGoods.buyMending(state, rich), "Full", "no more")
    assertEqual(Inventory.get(rich, "Iron"), InventoryConfig.BaseStackCapacity, "nothing paid for it")
    assertEqual(WeeklyGoods.useMending(state), true, "used")
    assertEqual(state.mendings, 2, "one less")
end)

test("The save keeps the mendings", function()
    local function kept(mendings: unknown): number
        return PlayerDataSchema.sanitize({ Goods = { owned = {}, mendings = mendings } }).Goods.mendings
    end
    assertEqual(kept(2), 2, "kept")
    assertEqual(kept(nil), 0, "an older save has none")
    assertEqual(kept(99), WeeklyGoods.MostMendings, "never more than you can have")
    assertEqual(kept(-4), 0, "nor less than none")
    assertEqual(kept(0 / 0), 0, "nonsense")
end)

TestHelpers.finish("WeeklyGoods")
