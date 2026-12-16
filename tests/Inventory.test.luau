--!strict

local Inventory = require("../src/shared/Inventory/Inventory")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

local CAPACITY = 100

test("A new inventory is empty", function()
    local items = Inventory.new()
    assertEqual(Inventory.get(items, "Iron"), 0, "Iron")
    assertEqual(next(items), nil, "no keys")
end)

test("add returns the amount added and no overflow when there is space", function()
    local items = Inventory.new()
    local added, overflow = Inventory.add(items, "Iron", 5, CAPACITY)
    assertEqual(added, 5, "added")
    assertEqual(overflow, 0, "overflow")
    assertEqual(Inventory.get(items, "Iron"), 5, "count")
end)

test("add stops at capacity and reports the overflow", function()
    local items = Inventory.new()
    Inventory.add(items, "Iron", 95, CAPACITY)
    local added, overflow = Inventory.add(items, "Iron", 8, CAPACITY)
    assertEqual(added, 5, "added")
    assertEqual(overflow, 3, "overflow")
end)

test("add above capacity adds nothing and keeps the existing count", function()
    local items: Inventory.Items = { Iron = 150 }
    local added, overflow = Inventory.add(items, "Iron", 5, CAPACITY)
    assertEqual(added, 0, "added")
    assertEqual(overflow, 5, "overflow")
    assertEqual(Inventory.get(items, "Iron"), 150, "kept")
end)

test("Invalid amounts error", function()
    for _, bad in { 0, -1, 2.5, 0 / 0, math.huge } do
        assertError(function()
            Inventory.add(Inventory.new(), "Iron", bad, CAPACITY)
        end, `Amount {bad} should be rejected`)
    end
end)

test("Unknown item ids error", function()
    assertError(function()
        Inventory.add(Inventory.new(), "Iorn" :: any, 1, CAPACITY)
    end)
end)

test("Removing the exact amount clears the key", function()
    local items: Inventory.Items = { Iron = 5 }
    local ok = Inventory.remove(items, "Iron", 5)
    assert(ok, "ok")
    assertEqual(Inventory.get(items, "Iron"), 0, "key cleared")
end)

test("Removing too many fails and changes nothing", function()
    local items: Inventory.Items = { Iron = 5 }
    local ok, reason = Inventory.remove(items, "Iron", 6)
    assert(not ok, "not ok")
    assertEqual(reason, "NotEnough" :: Inventory.FailReason?, "reason")
    assertEqual(Inventory.get(items, "Iron"), 5, "unchanged")
end)

test("spend with one item short removes nothing", function()
    local items: Inventory.Items = { Iron = 20, MechanicalScrap = 2 }
    local ok, reason = Inventory.spend(items, { Iron = 10, MechanicalScrap = 5 })
    assert(not ok and reason == "NotEnough", "fails")
    assertEqual(Inventory.get(items, "Iron"), 20, "iron untouched")
end)

test("An empty cost is affordable", function()
    assert(Inventory.canAfford({}, {}), "free")
end)

test("exchange crafts Ancient Alloy", function()
    local items: Inventory.Items = { Iron = 10, MechanicalScrap = 5, EnergyCrystal = 3 }
    local ok = Inventory.exchange(
        items,
        { Iron = 10, MechanicalScrap = 5, EnergyCrystal = 2 },
        { AncientAlloy = 1 },
        CAPACITY
    )
    assert(ok, "ok")
    assertEqual(Inventory.get(items, "Iron"), 0, "iron gone")
    assertEqual(Inventory.get(items, "EnergyCrystal"), 1, "crystal left")
    assertEqual(Inventory.get(items, "AncientAlloy"), 1, "alloy")
end)

test("exchange whose gain would overflow changes nothing", function()
    local items: Inventory.Items = { Iron = 10, AncientAlloy = 100 }
    local ok, reason = Inventory.exchange(items, { Iron = 10 }, { AncientAlloy = 1 }, CAPACITY)
    assert(not ok and reason == "Full", "full")
    assertEqual(Inventory.get(items, "Iron"), 10, "iron kept")
end)

test("exchange handles the same item in cost and gain", function()
    local items: Inventory.Items = { Iron = 100 }
    local ok = Inventory.exchange(items, { Iron = 10 }, { Iron = 5 }, CAPACITY)
    assert(ok, "ok")
    assertEqual(Inventory.get(items, "Iron"), 95, "net")
end)

test("snapshot is a copy", function()
    local items: Inventory.Items = { Iron = 5 }
    local copy = Inventory.snapshot(items)
    Inventory.add(copy, "Iron", 1, CAPACITY)
    assertEqual(Inventory.get(items, "Iron"), 5, "orig")
end)

test("sanitize keeps good values, floors decimals and drops bad ones", function()
    assertEqual(next(Inventory.sanitize(nil)), nil, "nil")
    assertEqual(next(Inventory.sanitize("x")), nil, "string")
    local clean =
        Inventory.sanitize({ Iron = 7.9, Copper = "5", Unobtainium = 3, MechanicalScrap = -2, EnergyCrystal = 9999 })
    assertEqual(Inventory.get(clean, "Iron"), 7, "floor")
    assertEqual(Inventory.get(clean, "Copper"), 0, "string")
    assertEqual(Inventory.get(clean, "MechanicalScrap"), 0, "negative")
    assertEqual(Inventory.get(clean, "EnergyCrystal"), 9999, "over cap kept")
    assertEqual((clean :: any).Unobtainium, nil, "unknown")
end)

TestHelpers.finish("Inventory")
