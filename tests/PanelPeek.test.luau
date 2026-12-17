--!strict

local PanelPeek = require("../src/shared/Ui/PanelPeek")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("A new panel starts open and folds after the hold time", function()
    local peek = PanelPeek.new(6)
    PanelPeek.setKey(peek, "Mine iron", 10)
    assertEqual(peek.expanded, true, "open at first")
    assertEqual(PanelPeek.update(peek, 15.9), false, "still open before the hold ends")
    assertEqual(PanelPeek.update(peek, 16), true, "folds at the hold time")
    assertEqual(peek.expanded, false, "folded")
    assertEqual(PanelPeek.update(peek, 30), false, "folding twice reports nothing")
end)

test("The same key does not reopen a folded panel", function()
    local peek = PanelPeek.new(6)
    PanelPeek.setKey(peek, "Mine iron", 0)
    PanelPeek.update(peek, 6)
    assertEqual(PanelPeek.setKey(peek, "Mine iron", 8), false, "same key")
    assertEqual(peek.expanded, false, "stays folded")
end)

test("A new key reopens the panel and restarts the timer", function()
    local peek = PanelPeek.new(6)
    PanelPeek.setKey(peek, "Mine iron", 0)
    PanelPeek.update(peek, 6)
    assertEqual(PanelPeek.setKey(peek, "Craft a frame", 20), true, "new key")
    assertEqual(peek.expanded, true, "reopened")
    assertEqual(PanelPeek.update(peek, 25), false, "timer restarted")
    assertEqual(PanelPeek.update(peek, 26), true, "folds again")
end)

test("Tapping opens a folded panel and folds an open one", function()
    local peek = PanelPeek.new(6)
    PanelPeek.setKey(peek, "Mine iron", 0)
    PanelPeek.update(peek, 6)
    PanelPeek.toggle(peek, 40)
    assertEqual(peek.expanded, true, "tap opens")
    assertEqual(PanelPeek.update(peek, 45), false, "open for the hold time")
    PanelPeek.toggle(peek, 42)
    assertEqual(peek.expanded, false, "second tap folds")
end)

test("The default hold time is used when none is given", function()
    local peek = PanelPeek.new()
    assertEqual(peek.holdSeconds, PanelPeek.DefaultHoldSeconds, "default hold")
end)

test("Opening restarts the timer", function()
    local peek = PanelPeek.new(6)
    PanelPeek.setKey(peek, "Mine iron", 0)
    PanelPeek.open(peek, 5)
    assertEqual(PanelPeek.update(peek, 10), false, "timer restarted at 5")
    assertEqual(PanelPeek.update(peek, 11), true, "folds 6 s after opening")
end)

TestHelpers.finish("PanelPeek")
