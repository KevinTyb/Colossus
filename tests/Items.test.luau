--!strict

local Items = require("../src/shared/Config/Items")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertErrors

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
