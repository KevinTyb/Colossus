--!strict

local Items = require("../src/shared/Config/Items")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

test("every definition's id matches its key", function()
    for key, definition in Items.definitions do
        assertEqual(definition.id, key, `Definition stored under {key}`)
    end
end)

test("Display names are unique", function()
    local seen: { [string]: string } = {}
    for key, definition in Items.definitions do
        local other = seen[definition.displayName]
        assert(other == nil, `{key} and {other} share the display name "{definition.displayName}"`)
        seen[definition.displayName] = key
    end
end)

test("Get errors on an unknown id", function()
    assertError(function()
        Items.get("Iorn" :: any)
    end)
end)

test("Writing to frozen definition errors", function()
    assertError(function()
        (Items.get("Iron") :: any).rarity = "Rare"
    end)
end)

test("Every display name is a non empty string", function()
    for key, definition in Items.definitions do
        assert(type(definition.displayName) == "string" and definition.displayName ~= "", `{key} has no display name`)
    end
end)

test("Categories and rarities are allowed values", function()
    local categories = { Resource = true, Component = true }
    local rarities = { Common = true, Uncommon = true, Rare = true }
    for key, definition in Items.definitions do
        assert(categories[definition.category], `{key} has bad category`)
        assert(rarities[definition.rarity], `{key} has bad rarity`)
    end
end)

test("Definitions, each definition and order are frozen", function()
    assert(table.isfrozen(Items.definitions), "definitions")
    assert(table.isfrozen(Items.order), "order")
    for key, definition in Items.definitions do
        assert(table.isfrozen(definition), `{key} is not frozen`)
    end
end)

test("Every id in order has a definition", function()
    for _, id: Items.ItemId in Items.order do
        assert(Items.definitions[id] ~= nil, `{id} is in order but has no definition`)
    end
end)

test("order and definitions have the same number of items", function()
    local count = 0
    for _ in Items.definitions do
        count += 1
    end
    assertEqual(count, #Items.order, "count")
end)

test("order has no duplicates", function()
    local seen: { [string]: boolean } = {}
    for _, id in Items.order do
        assert(not seen[id], `{id} twice`)
        seen[id] = true
    end
end)

test("isItemId accepts a real id", function()
    assert(Items.isItemId("Iron"))
end)

test("isItemId rejects wrong case, other types and nil", function()
    assert(not Items.isItemId("iron"), "Ids are case-sensitive")
    assert(not Items.isItemId(5), "A number is not an item id")
    assert(not Items.isItemId(nil), "nil is not an item id")
    assert(not Items.isItemId({}), "A table is not an item id")
end)

test("get returns the right definition", function()
    assertEqual(Items.get("AncientAlloy").displayName, "Ancient Alloy")
end)

TestHelpers.finish("Items")
