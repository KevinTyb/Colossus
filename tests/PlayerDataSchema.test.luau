--!strict

local Inventory = require("../src/shared/Inventory/Inventory")
local PlayerDataSchema = require("../src/shared/PlayerData/PlayerDataSchema")
local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local Restoration = require("../src/shared/Restoration/Restoration")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("The template is a fresh, empty player", function()
    local data = PlayerDataSchema.template()
    assertEqual(data.SchemaVersion, PlayerDataSchema.CurrentVersion, "version")
    assertEqual(next(data.Inventory), nil, "empty inventory")
    assertEqual(next(data.QuestItems), nil, "no quest items")
    assertEqual(next(data.Restoration), nil, "no restoration")
    assertEqual(data.GauntletTier, 1, "Basic Gauntlet")
end)

test("Each template call returns new tables", function()
    local a = PlayerDataSchema.template()
    local b = PlayerDataSchema.template()
    Inventory.add(a.Inventory, "Iron", 5, 100)
    assertEqual(Inventory.get(b.Inventory, "Iron"), 0, "Templates must not share tables")
end)

test("sanitize of garbage gives a fresh player", function()
    local garbage: { any } = { 5, "text", true }
    assertEqual(next(PlayerDataSchema.sanitize(nil).Inventory), nil, "inventory from nil")
    for _, raw in garbage do
        local data = PlayerDataSchema.sanitize(raw)
        assertEqual(next(data.Inventory), nil, `inventory from {tostring(raw)}`)
        assertEqual(data.GauntletTier, 1, `tier from {tostring(raw)}`)
    end
end)

test("sanitize keeps a good save", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 1,
        Inventory = { Iron = 12 },
        QuestItems = { GroundskeeperCore = true },
        Restoration = { Groundskeeper = { restored = { Frame = true }, awakened = false } },
        GauntletTier = 2,
    })
    assertEqual(Inventory.get(data.Inventory, "Iron"), 12, "Iron")
    assert(QuestItemSet.has(data.QuestItems, "GroundskeeperCore"), "Core kept")
    assert(Restoration.isRestored(data.Restoration, "Groundskeeper", "Frame"), "Frame kept")
    assertEqual(data.GauntletTier, 2, "tier")
end)

test("sanitize repairs bad parts and keeps good ones", function()
    local data = PlayerDataSchema.sanitize({
        Inventory = { Iron = -3, Copper = 4 },
        QuestItems = "broken",
        GauntletTier = 99,
    })
    assertEqual(Inventory.get(data.Inventory, "Iron"), 0, "Negative Iron dropped")
    assertEqual(Inventory.get(data.Inventory, "Copper"), 4, "Copper kept")
    assertEqual(next(data.QuestItems), nil, "Broken quest items reset")
    assertEqual(data.GauntletTier, 3, "Tier capped at 3")
end)

TestHelpers.finish("PlayerDataSchema")
