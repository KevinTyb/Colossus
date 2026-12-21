--!strict

local Colossi = require("../src/shared/Config/Colossi")
local Levels = require("../src/shared/Config/Levels")
local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local Restoration = require("../src/shared/Restoration/Restoration")
local Temple = require("../src/shared/World/Temple")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test

test("The temple doors open at level 7 and the Vault at level 8", function()
    local at7 = Levels.XpToReach[7]
    local at8 = Levels.XpToReach[8]
    assert(not Temple.doorsOpen(at7 - 1), "level 6 is shut out")
    assert(Temple.doorsOpen(at7), "level 7 enters")
    assert(not Temple.vaultOpen(at8 - 1), "level 7 can't open the Vault")
    assert(Temple.vaultOpen(at8), "level 8 opens it")
end)

test("The Undercroft opens with the Control Blueprint, and stays open once it's fitted", function()
    local held = QuestItemSet.new()
    local restoration = Restoration.new()
    assert(not Temple.undercroftOpen(held, restoration), "shut before the study")
    QuestItemSet.grant(held, "ControlBlueprint")
    assert(Temple.undercroftOpen(held, restoration), "open while carrying the blueprint")
    QuestItemSet.take(held, "ControlBlueprint")
    local guardian: Colossi.ColossusId = "Guardian"
    restoration[guardian] = { restored = { ControlSystem = true }, awakened = false }
    assert(Temple.undercroftOpen(held, restoration), "open once the blueprint is fitted")
end)

TestHelpers.finish("Temple")
