--!strict

local Archive = require("../src/shared/World/Archive")
local Inventory = require("../src/shared/Inventory/Inventory")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("A node takes one Energy Conduit and stays powered", function()
    local flags: PlayerFlags.Flags = {}
    local items: Inventory.Items = { EnergyConduit = 2 }
    assertEqual(Archive.placeConduit(flags, items, "West"), "Powered" :: Archive.PlaceResult, "first")
    assertEqual(Inventory.get(items, "EnergyConduit"), 1, "one spent")
    assertEqual(Archive.placeConduit(flags, items, "West"), "AlreadyPowered" :: Archive.PlaceResult, "again")
    assertEqual(Inventory.get(items, "EnergyConduit"), 1, "nothing spent twice")
end)

test("A node without a conduit changes nothing", function()
    local flags: PlayerFlags.Flags = {}
    local items: Inventory.Items = {}
    assertEqual(Archive.placeConduit(flags, items, "East"), "NotEnough" :: Archive.PlaceResult, "no conduit")
    assert(not Archive.isPowered(flags, "East"), "not powered")
end)

test("The study opens only with all three nodes powered", function()
    local flags: PlayerFlags.Flags = {}
    local items: Inventory.Items = { EnergyConduit = 3 }
    Archive.placeConduit(flags, items, "West")
    Archive.placeConduit(flags, items, "North")
    assert(not Archive.isStudyOpen(flags), "two of three")
    assertEqual(Archive.poweredCount(flags), 2, "count")
    Archive.placeConduit(flags, items, "East")
    assert(Archive.isStudyOpen(flags), "all three")
end)

test("Node flags are real player flags", function()
    for _, node: Archive.NodeId in Archive.NodeIds do
        assert(PlayerFlags.isFlagId(Archive.flagFor(node)), node)
        assert(not PlayerFlags.isClientSettable(Archive.flagFor(node)), `{node} is server-only`)
    end
    assert(PlayerFlags.isFlagId(Archive.SealFlag), "seal flag")
    assert(Archive.isNodeId("North") and not Archive.isNodeId("South"), "node ids")
end)

test("Only the Empowered Blade breaks the Vault seal", function()
    assertEqual(Archive.strikeSeal(1, false), "TooWeak" :: Archive.SealResult, "bare hands")
    assertEqual(Archive.strikeSeal(2, false), "TooWeak" :: Archive.SealResult, "Restorer's Blade")
    assertEqual(Archive.strikeSeal(3, false), "Broken" :: Archive.SealResult, "Empowered Blade")
    assertEqual(Archive.strikeSeal(3, true), "AlreadyBroken" :: Archive.SealResult, "already")
end)

TestHelpers.finish("Archive")
