--!strict

local Gathering = require("../src/shared/Gathering/Gathering")
local Gauntlets = require("../src/shared/Config/Gauntlets")
local Inventory = require("../src/shared/Inventory/Inventory")
local ResourceNodes = require("../src/shared/Config/ResourceNodes")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

test("Tiers match the GDD", function()
    assertEqual(Gauntlets.MaxTier, 3, "three tiers")
    local expected = { { 1, 15 }, { 1.5, 25 }, { 2, 40 } }
    for tier, values in expected do
        local gauntlet = Gauntlets.get(tier)
        assertEqual(gauntlet.tier, tier, "tier number")
        assertEqual(gauntlet.miningPower, values[1], `tier {tier} mining power`)
        assertEqual(gauntlet.damage, values[2], `tier {tier} damage`)
        assert(table.isfrozen(gauntlet), `tier {tier} frozen`)
    end
end)

test("Mining power scales yield, rounded, never below the base", function()
    assertEqual(Gauntlets.yieldFor(3, 1), 3, "tier 1 iron")
    assertEqual(Gauntlets.yieldFor(3, 2), 5, "tier 2 iron (4.5 rounds up)")
    assertEqual(Gauntlets.yieldFor(2, 2), 3, "tier 2 scrap")
    assertEqual(Gauntlets.yieldFor(1, 2), 2, "tier 2 crystal")
    assertEqual(Gauntlets.yieldFor(3, 3), 6, "tier 3 iron")
end)

test("An unknown tier errors", function()
    assertError(function()
        Gauntlets.get(0)
    end, "tier 0")
    assertError(function()
        Gauntlets.yieldFor(3, 4)
    end, "tier 4")
end)

test("Mining with the Reinforced Gauntlet gives more", function()
    local items = Inventory.new()
    local iron = ResourceNodes.get("IronVein")
    local ok, _, added = Gathering.mine(items, iron, 2, nil, 10, 5, 100)
    assert(ok, "Should mine")
    assertEqual(added, Gauntlets.yieldFor(iron.yield, 2), "added")
    assert(added > iron.yield, "More than tier 1")
end)

TestHelpers.finish("Gauntlets")
