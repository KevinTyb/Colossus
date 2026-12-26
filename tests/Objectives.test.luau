--!strict

local Colossi = require("../src/shared/Config/Colossi")
local Inventory = require("../src/shared/Inventory/Inventory")
local Objectives = require("../src/shared/Objectives/Objectives")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local Progression = require("../src/shared/Progression/Progression")
local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local Restoration = require("../src/shared/Restoration/Restoration")
local TestHelpers = require("./TestHelpers")
local Writings = require("../src/shared/Config/Writings")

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
    assert(string.find(craft.detail, "Forge") ~= nil, "Points at the Forge")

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

local function atGuardian(): Objectives.ObjectiveState
    local state = awakened()
    setFlag(state, "VisitedQuarry")
    setFlag(state, "ShaftCleared")
    setFlag(state, "VisitedCaverns")
    setFlag(state, "VisitedRuins")
    return state
end

test("At the Guardian, the tracker starts with its frame", function()
    local state = atGuardian()
    local objective = Objectives.next(state)
    assertEqual(objective.id, "Guardian" :: Objectives.ObjectiveId, "start")
    assert(string.find(objective.detail, "Iron 0/40") ~= nil, `Detail: {objective.detail}`)
end)

test("A Guardian system the player can pay for comes first", function()
    local state = atGuardian()
    state.inventory = { EnergyConduit = 3 }
    local objective = Objectives.next(state)
    assertEqual(objective.id, "Repair" :: Objectives.ObjectiveId, "repair")
    assert(string.find(objective.title, "Energy Conduits") ~= nil, `Title: {objective.title}`)
end)

test("The Guardian's arms ask for wiring, and say how to make it", function()
    local state = atGuardian()
    local GUARDIAN: Colossi.ColossusId = "Guardian"
    state.xp = Progression.xpToReach(5)
    state.restoration[GUARDIAN] = { restored = { Frame = true, LegActuators = true }, awakened = false }
    state.inventory = { AncientAlloy = 4, Copper = 20 }
    local objective = Objectives.next(state)
    assertEqual(objective.title, "Craft Conductive Wiring", "one wiring is made of ten copper")
    state.inventory = { AncientAlloy = 4, ConductiveWiring = 2 }
    assertEqual(Objectives.next(state).id, "Repair" :: Objectives.ObjectiveId, "then the arms")
end)

test("Ancient Alloy below level 5 asks for a level", function()
    local state = atGuardian()
    local GUARDIAN: Colossi.ColossusId = "Guardian"
    state.restoration[GUARDIAN] = { restored = { Frame = true }, awakened = false }
    local objective = Objectives.next(state)
    assertEqual(objective.id, "LevelUp" :: Objectives.ObjectiveId, "level up for alloy")
end)

test("The last Guardian steps need the blueprint, then the core", function()
    local state = atGuardian()
    state.xp = 1e6
    local GUARDIAN: Colossi.ColossusId = "Guardian"
    local progress: Restoration.ColossusProgress = {
        restored = {
            Frame = true,
            LegActuators = true,
            ArmAssemblies = true,
            OpticalSystem = true,
            EnergyConduits = true,
        },
        awakened = false,
    }
    state.restoration[GUARDIAN] = progress
    local objective = Objectives.next(state)
    assert(string.find(objective.title, "temple") ~= nil, `Title: {objective.title}`)
    setFlag(state, "ArchiveNodeWest")
    setFlag(state, "ArchiveNodeEast")
    setFlag(state, "ArchiveNodeNorth")
    objective = Objectives.next(state)
    assertEqual(objective.id, "FindQuestItem" :: Objectives.ObjectiveId, "blueprint")
    assert(string.find(objective.title, "Blueprint") ~= nil, `Title: {objective.title}`)
    local control: Colossi.ComponentId = "ControlSystem"
    progress.restored[control] = true
    objective = Objectives.next(state)
    assert(string.find(objective.title, "Guardian Core") ~= nil, `Title: {objective.title}`)
end)

local function guardianRepaired(awake: boolean): Objectives.ObjectiveState
    local state = atGuardian()
    local GUARDIAN: Colossi.ColossusId = "Guardian"
    local progress: Restoration.ColossusProgress = { restored = {}, awakened = awake }
    for _, component in Colossi.get(GUARDIAN).components do
        progress.restored[component.id] = true
    end
    state.restoration[GUARDIAN] = progress
    return state
end

test("A Guardian with every system in but asleep asks to be woken", function()
    local objective = Objectives.next(guardianRepaired(false))
    assertEqual(objective.id, "Awaken" :: Objectives.ObjectiveId, "awaken")
end)

test("Once the Guardian wakes, the tracker points to the Warden's Vault from level 8", function()
    local state = guardianRepaired(true)
    state.xp = 0
    local objective = Objectives.next(state)
    assertEqual(objective.id, "LevelUp" :: Objectives.ObjectiveId, "grow first")
    assert(string.find(objective.title, "8") ~= nil, `Title: {objective.title}`)
    state.xp = 1e6
    objective = Objectives.next(state)
    assertEqual(objective.id, "Explore" :: Objectives.ObjectiveId, "the Vault")
    assert(string.find(objective.title, "Vault") ~= nil, `Title: {objective.title}`)
end)

test("Once the Warden is beaten: his head, the stairs, the songs, whom to show it to, then the valley", function()
    local state = guardianRepaired(true)
    state.xp = 1e6
    local beaten: PlayerFlags.FlagId, taken: PlayerFlags.FlagId = "WardenDefeated", "WardenHeadTaken"
    state.flags[beaten] = true
    local objective = Objectives.next(state)
    assertEqual(objective.id, "FindQuestItem" :: Objectives.ObjectiveId, "take it")
    state.flags[taken] = true
    objective = Objectives.next(state)
    assertEqual(objective.title, "Climb the stairs of light", "up")
    local visited: PlayerFlags.FlagId = "SanctuaryVisited"
    state.flags[visited] = true
    local songs: { PlayerFlags.FlagId } = { "SanctuarySong1", "SanctuarySong2", "SanctuarySong3" }
    for i, song: PlayerFlags.FlagId in songs do
        objective = Objectives.next(state)
        assertEqual(objective.title, `Play the crystal's songs ({i - 1}/3)`, `before song {i}`)
        state.flags[song] = true
    end
    -- The owl: the key first, if they have never picked it up.
    objective = Objectives.next(state)
    assertEqual(objective.title, "Find a key like a feather", "the key")
    QuestItemSet.grant(state.questItems, "AncientAccessKey")
    objective = Objectives.next(state)
    assertEqual(objective.title, "Wind up the owl", "and the owl")
    local awake: PlayerFlags.FlagId = "EchoAwake"
    state.flags[awake] = true
    objective = Objectives.next(state)
    assert(string.find(objective.detail, "the Tinker and the Groundskeeper", 1, true) ~= nil, objective.detail)
    state.asked = { ["Tinker/WardensHead"] = true }
    objective = Objectives.next(state)
    assert(string.find(objective.detail, "to the Groundskeeper.", 1, true) ~= nil, objective.detail)
    state.asked = { ["Tinker/WardensHead"] = true, ["Groundskeeper/WardensHead"] = true }
    -- What she wrote, a piece at a time, and her letter last.
    for i, writing in Writings.all do
        objective = Objectives.next(state)
        local wanted = if writing.id == Writings.Last
            then "Go back to where Echo slept"
            else `Follow Echo's light ({i - 1}/{Writings.total})`
        assertEqual(objective.title, wanted, writing.id)
        state.flags[writing.flag] = true
    end
    objective = Objectives.next(state)
    assertEqual(objective.title, "Explore the valley", "then nothing in particular")
end)

TestHelpers.finish("Objectives")
