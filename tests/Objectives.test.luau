--!strict

local Colossi = require("../src/shared/Config/Colossi")
local Inventory = require("../src/shared/Inventory/Inventory")
local Objectives = require("../src/shared/Objectives/Objectives")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local Restoration = require("../src/shared/Restoration/Restoration")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local GK: Colossi.ColossusId = "Groundskeeper"

local function newState(): Objectives.ObjectiveState
    return {
        inventory = Inventory.new(),
        questItems = QuestItemSet.new(),
        restoration = Restoration.new(),
        flags = {},
        xp = 0,
    }
end

local function scanned(): Objectives.ObjectiveState
    local state = newState()
    state.flags = { ScannerTutorialDone = true }
    return state
end

local function restore(state: Objectives.ObjectiveState, ids: { string })
    local progress: Restoration.ColossusProgress = { restored = {}, awakened = false }
    for _, id in ids do
        (progress.restored :: any)[id] = true
    end
    state.restoration[GK] = progress
end

local function idOf(state: Objectives.ObjectiveState): string
    return Objectives.next(state).id
end

test("A new player is told to scan the Grove", function()
    local objective = Objectives.next(newState())
    assertEqual(objective.id, "Scan" :: Objectives.ObjectiveId, "id")
    assert(string.find(objective.detail, "Q") ~= nil, "Mentions the key")
end)

test("After scanning, the crystals come first", function()
    local objective = Objectives.next(scanned())
    assertEqual(objective.id, "Gather" :: Objectives.ObjectiveId, "id")
    assert(string.find(objective.detail, "Energy Crystal 0/5") ~= nil, `Detail: {objective.detail}`)
    assert(string.find(objective.detail, "soft crystals") ~= nil, "Says where to mine")
end)

test("With the crystals in hand, repair the energy system", function()
    local state = scanned()
    state.inventory = { EnergyCrystal = 5 }
    assertEqual(idOf(state), "Repair", "id")
end)

test("The frame asks to gather, then to craft, then to repair", function()
    local state = scanned()
    restore(state, { "EnergySystem" })
    local gather = Objectives.next(state)
    assertEqual(gather.id, "Gather" :: Objectives.ObjectiveId, "gather first")
    assert(string.find(gather.title, "Reinforced Frame") ~= nil, `Title: {gather.title}`)
    assert(string.find(gather.detail, "Iron 0/15") ~= nil, `Detail: {gather.detail}`)

    state.inventory = { Iron = 15, MechanicalScrap = 5 }
    local craft = Objectives.next(state)
    assertEqual(craft.id, "Craft" :: Objectives.ObjectiveId, "craft next")
    assert(string.find(craft.detail, "workbench") ~= nil, "Points at the workbench")

    state.inventory = { ReinforcedFrame = 1 }
    assertEqual(idOf(state), "Repair", "repair last")
end)

test("The actuator gathers raw resources", function()
    local state = scanned()
    restore(state, { "EnergySystem", "Frame" })
    state.inventory = { Iron = 5 }
    local objective = Objectives.next(state)
    assertEqual(objective.id, "Gather" :: Objectives.ObjectiveId, "id")
    assert(string.find(objective.detail, "Iron 5/5, Copper 0/5") ~= nil, `Detail: {objective.detail}`)
end)

test("The core sends the player to the workshop", function()
    local state = scanned()
    restore(state, { "EnergySystem", "Frame", "Actuator" })
    local objective = Objectives.next(state)
    assertEqual(objective.id, "FindQuestItem" :: Objectives.ObjectiveId, "id")
    assert(string.find(objective.detail, "workshop") ~= nil, "Uses the quest item hint")
    QuestItemSet.grant(state.questItems, "GroundskeeperCore")
    assertEqual(idOf(state), "Repair", "then install it")
end)

test("Everything repaired means awaken, then explore", function()
    local state = scanned()
    restore(state, { "EnergySystem", "Frame", "Actuator", "Core" })
    assertEqual(idOf(state), "Awaken", "awaken")
    local progress = state.restoration[GK] :: Restoration.ColossusProgress
    progress.awakened = true
    assertEqual(idOf(state), "Explore", "explore")
end)

test("Awakening wins over an unfinished scan tutorial", function()
    -- An M1 tester who awakened before the scanner existed isn't sent back to scan.
    local state = newState()
    restore(state, { "EnergySystem", "Frame", "Actuator", "Core" })
    local progress = state.restoration[GK] :: Restoration.ColossusProgress
    progress.awakened = true
    assertEqual(idOf(state), "Explore", "explore")
end)

test("Players who repaired out of order get the first unrepaired part", function()
    local state = scanned()
    restore(state, { "Frame", "Actuator" })
    local objective = Objectives.next(state)
    assert(string.find(objective.title, "Energy System") ~= nil, `Title: {objective.title}`)
end)

test("The teaching order lists every Groundskeeper component", function()
    assertEqual(table.concat(Objectives.TeachingOrder, ","), "EnergySystem,Frame,Actuator,Core", "order")
end)

local function setFlag(state: Objectives.ObjectiveState, flag: PlayerFlags.FlagId)
    state.flags[flag] = true
end

local function awakened(): Objectives.ObjectiveState
    local state = scanned()
    restore(state, { "EnergySystem", "Frame", "Actuator", "Core" })
    local progress = state.restoration[GK] :: Restoration.ColossusProgress
    progress.awakened = true
    return state
end

test("After the awakening the tracker leads through the Quarry, the Caverns and the Ruins", function()
    local state = awakened()
    local objective = Objectives.next(state)
    assertEqual(objective.id, "Explore", "explore first")
    assert(string.find(objective.title, "Quarry") ~= nil, `Title: {objective.title}`)

    setFlag(state, "VisitedQuarry")
    assertEqual(idOf(state), "ClearShaft", "then clear the shaft")

    setFlag(state, "ShaftCleared")
    objective = Objectives.next(state)
    assert(string.find(objective.title, "Caverns") ~= nil, `Title: {objective.title}`)

    setFlag(state, "VisitedCaverns")
    objective = Objectives.next(state)
    assert(string.find(objective.title, "Ruins") ~= nil, `Title: {objective.title}`)

    setFlag(state, "VisitedRuins")
    assertEqual(idOf(state), "Guardian", "then the Guardian")
end)

test("Steps done out of order are skipped", function()
    local state = awakened()
    setFlag(state, "VisitedRuins")
    setFlag(state, "VisitedQuarry")
    assertEqual(idOf(state), "ClearShaft", "the shaft is still to do")
    setFlag(state, "ShaftCleared")
    setFlag(state, "VisitedCaverns")
    assertEqual(idOf(state), "Guardian", "all done")
end)

TestHelpers.finish("Objectives")
