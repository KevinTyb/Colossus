--!strict

local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

test("A new set holds nothing", function()
    local set = QuestItemSet.new()
    assert(not QuestItemSet.has(set, "GroundskeeperCore"), "New set should not hold the core")
    assertEqual(next(set), nil, "New set should have no keys")
end)

test("grant gives the item once", function()
    local set = QuestItemSet.new()
    assert(QuestItemSet.grant(set, "GroundskeeperCore"), "First grant should succeed")
    assert(QuestItemSet.has(set, "GroundskeeperCore"), "Set should hold the core")
    assert(not QuestItemSet.grant(set, "GroundskeeperCore"), "Second grant should be refused")
end)

test("take removes the item and refuses when not held", function()
    local set = QuestItemSet.new()
    assert(not QuestItemSet.take(set, "GroundskeeperCore"), "Taking an item not held should fail")
    QuestItemSet.grant(set, "GroundskeeperCore")
    assert(QuestItemSet.take(set, "GroundskeeperCore"), "Taking a held item should succeed")
    assertEqual(next(set), nil, "Set should be empty again")
end)

test("Unknown quest item ids error", function()
    assertError(function()
        QuestItemSet.grant(QuestItemSet.new(), "Banana" :: any)
    end)
end)

test("snapshot is a copy", function()
    local set = QuestItemSet.new()
    local copy = QuestItemSet.snapshot(set)
    QuestItemSet.grant(copy, "GroundskeeperCore")
    assert(not QuestItemSet.has(set, "GroundskeeperCore"), "Original should be unchanged")
end)

test("sanitize keeps only known ids set to true", function()
    assertEqual(next(QuestItemSet.sanitize(nil)), nil, "nil gives an empty set")
    assertEqual(next(QuestItemSet.sanitize(42)), nil, "A number gives an empty set")
    local clean = QuestItemSet.sanitize({ GroundskeeperCore = true, Banana = true })
    assert(QuestItemSet.has(clean, "GroundskeeperCore"), "Known id kept")
    assertEqual((clean :: any).Banana, nil, "Unknown id dropped")
    local notTrue = QuestItemSet.sanitize({ GroundskeeperCore = "yes" })
    assert(not QuestItemSet.has(notTrue, "GroundskeeperCore"), "Non-true value dropped")
end)

TestHelpers.finish("QuestItemSet")
