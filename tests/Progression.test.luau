--!strict

local Levels = require("../src/shared/Config/Levels")
local Progression = require("../src/shared/Progression/Progression")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

test("A new player is level 1", function()
    assertEqual(Progression.levelForXp(0), 1, "level at 0 XP")
end)

test("Levels change exactly at their thresholds", function()
    for level = 2, Levels.MaxLevel do
        local threshold = Levels.XpToReach[level]
        assertEqual(Progression.levelForXp(threshold - 1), level - 1, `just below level {level}`)
        assertEqual(Progression.levelForXp(threshold), level, `at level {level}`)
    end
end)

test("XP past the last threshold stays at the max level", function()
    assertEqual(Progression.levelForXp(Levels.MaxXp), Levels.MaxLevel, "max level")
end)

test("progress reports XP within the current level", function()
    local threshold2 = Levels.XpToReach[2]
    local threshold3 = Levels.XpToReach[3]
    local progress = Progression.progress(threshold2 + 5)
    assertEqual(progress.level, 2, "level")
    assertEqual(progress.xpIntoLevel, 5, "into level")
    assertEqual(progress.xpForLevel, threshold3 - threshold2, "level size")
end)

test("progress at the max level has no next level", function()
    local progress = Progression.progress(Levels.XpToReach[Levels.MaxLevel] + 10)
    assertEqual(progress.level, Levels.MaxLevel, "level")
    assertEqual(progress.xpIntoLevel, 10, "into level")
    assertEqual(progress.xpForLevel, 0, "no next level")
end)

test("addXp returns the levels before and after", function()
    local total, before, after = Progression.addXp(Levels.XpToReach[2] - 1, 1)
    assertEqual(total, Levels.XpToReach[2], "total")
    assertEqual(before, 1, "before")
    assertEqual(after, 2, "after")
end)

test("addXp can cross several levels at once", function()
    local _, before, after = Progression.addXp(0, Levels.XpToReach[4])
    assertEqual(before, 1, "before")
    assertEqual(after, 4, "after")
end)

test("addXp stops at MaxXp", function()
    local total = Progression.addXp(Levels.MaxXp - 1, 50)
    assertEqual(total, Levels.MaxXp, "capped")
end)

test("Invalid XP and amounts error", function()
    assertError(function()
        Progression.levelForXp(-1)
    end, "negative XP")
    assertError(function()
        Progression.levelForXp(0 / 0)
    end, "NaN XP")
    assertError(function()
        Progression.addXp(0, 0)
    end, "zero amount")
    assertError(function()
        Progression.addXp(0, 1.5)
    end, "fractional amount")
    assertError(function()
        Progression.xpToReach(0)
    end, "level 0")
    assertError(function()
        Progression.xpToReach(Levels.MaxLevel + 1)
    end, "past the max level")
end)

test("sanitizeXp cleans saved values", function()
    assertEqual(Progression.sanitizeXp(nil), 0, "nil")
    assertEqual(Progression.sanitizeXp("12"), 0, "string")
    assertEqual(Progression.sanitizeXp(-5), 0, "negative")
    assertEqual(Progression.sanitizeXp(0 / 0), 0, "NaN")
    assertEqual(Progression.sanitizeXp(math.huge), 0, "infinity")
    assertEqual(Progression.sanitizeXp(12.7), 12, "fraction floored")
    assertEqual(Progression.sanitizeXp(Levels.MaxXp + 1), Levels.MaxXp, "capped")
    assertEqual(Progression.sanitizeXp(77), 77, "kept")
end)

TestHelpers.finish("Progression")
