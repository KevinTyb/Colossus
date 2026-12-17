--!strict

local Gathering = require("../src/shared/Gathering/Gathering")
local Inventory = require("../src/shared/Inventory/Inventory")
local ResourceNodes = require("../src/shared/Config/ResourceNodes")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local CAPACITY = 100
local iron = ResourceNodes.get("IronVein")

test("Mining a node in range adds its yield", function()
    local items = Inventory.new()
    local ok, _, added = Gathering.mine(items, iron, 1, nil, 10, 5, CAPACITY)
    assert(ok, "Mining should succeed")
    assertEqual(added, iron.yield, "added")
    assertEqual(Inventory.get(items, "Iron"), iron.yield, "Iron count")
end)

test("Mining from too far away is refused", function()
    local items = Inventory.new()
    local ok, reason = Gathering.mine(items, iron, 1, nil, 10, iron.maxDistance + 0.1, CAPACITY)
    assert(not ok, "Should fail")
    assertEqual(reason, "TooFar" :: Gathering.GatherFailReason?, "reason")
    assertEqual(next(items), nil, "Nothing added")
end)

test("Mining at exactly the max distance is allowed", function()
    assert(Gathering.canMine(iron, 1, nil, 10, iron.maxDistance), "Boundary should be allowed")
end)

test("A NaN distance is refused", function()
    local ok, reason = Gathering.canMine(iron, 1, nil, 10, 0 / 0)
    assert(not ok, "NaN should be refused")
    assertEqual(reason, "TooFar" :: Gathering.GatherFailReason?, "reason")
end)

test("Mining again during the cooldown is refused", function()
    local ok, reason = Gathering.canMine(iron, 1, 10, 10 + iron.cooldownSeconds / 2, 5)
    assert(not ok, "Should fail")
    assertEqual(reason, "Cooldown" :: Gathering.GatherFailReason?, "reason")
end)

test("Mining after the cooldown is allowed", function()
    assert(Gathering.canMine(iron, 1, 10, 10 + iron.cooldownSeconds, 5), "Should be allowed")
end)

test("A gauntlet below the node's tier is refused", function()
    local ok, reason = Gathering.canMine(iron, 0, nil, 10, 5)
    assert(not ok, "Should fail")
    assertEqual(reason, "TierTooLow" :: Gathering.GatherFailReason?, "reason")
end)

test("Mining into a full stack fails with Full", function()
    local items: Inventory.Items = { Iron = CAPACITY }
    local ok, reason, added = Gathering.mine(items, iron, 1, nil, 10, 5, CAPACITY)
    assert(not ok, "Should fail")
    assertEqual(reason, "Full" :: Gathering.GatherFailReason?, "reason")
    assertEqual(added, 0, "added")
end)

test("Mining into a nearly full stack adds what fits", function()
    local items: Inventory.Items = { Iron = CAPACITY - 1 }
    local ok, _, added = Gathering.mine(items, iron, 1, nil, 10, 5, CAPACITY)
    assert(ok, "Should succeed")
    assertEqual(added, 1, "added")
end)

test("Advanced veins appear at level 4 and need Tier II", function()
    local rich = ResourceNodes.get("RichIronVein")
    assertEqual(Gathering.isVisibleAt(rich, 3), false, "hidden at level 3")
    assertEqual(Gathering.isVisibleAt(rich, 4), true, "visible at level 4")
    assertEqual(Gathering.isVisibleAt(iron, 1), true, "ordinary veins always visible")
    local ok, reason = Gathering.canMine(rich, 1, nil, 10, 5)
    assertEqual(ok, false, "Tier I can't mine it")
    assertEqual(reason, "TierTooLow" :: Gathering.GatherFailReason?, "reason")
    assertEqual((Gathering.canMine(rich, 2, nil, 10, 5)), true, "Tier II can")
end)

test("Every resource has a deposit somewhere", function()
    local gathered: { [string]: boolean } = {}
    for _, node in ResourceNodes.definitions do
        gathered[node.item] = true
    end
    -- Ancient Alloy deposits arrive with M4; every other resource is gatherable now.
    for _, item in { "Iron", "Copper", "MechanicalScrap", "EnergyCrystal", "CircuitFragment" } do
        assertEqual(gathered[item], true, `{item} has a deposit`)
    end
end)

TestHelpers.finish("Gathering")
