--!strict

local Inventory = require("../src/shared/Inventory/Inventory")
local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local Restoration = require("../src/shared/Restoration/Restoration")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

local CAPACITY = 500

-- Enough of everything to restore the whole Groundskeeper.
local function richPlayer(): (Restoration.RestorationState, Inventory.Items, QuestItemSet.QuestItemSet)
    local items: Inventory.Items = { ReinforcedFrame = 1, Iron = 5, Copper = 5, EnergyCrystal = 5 }
    local questItems = QuestItemSet.new()
    QuestItemSet.grant(questItems, "GroundskeeperCore")
    return Restoration.new(), items, questItems
end

local function restoreAll(state, items, questItems)
    for _, componentId in { "Frame", "Actuator", "EnergySystem", "Core" } do
        local ok, reason = Restoration.restore(state, items, questItems, "Groundskeeper", componentId)
        assert(ok, `Restoring {componentId} failed: {reason}`)
    end
end

test("Nothing is restored at the start", function()
    local state = Restoration.new()
    assert(not Restoration.isRestored(state, "Groundskeeper", "Frame"), "Frame should not be restored")
    assertEqual(Restoration.restoredCount(state, "Groundskeeper"), 0, "restored count")
    assert(not Restoration.isAwakened(state, "Groundskeeper"), "Should not be awake")
end)

test("Restoring the frame spends its cost and marks it", function()
    local state, items, questItems = richPlayer()
    local ok = Restoration.restore(state, items, questItems, "Groundskeeper", "Frame")
    assert(ok, "Frame should restore")
    assert(Restoration.isRestored(state, "Groundskeeper", "Frame"), "Frame should be restored")
    assertEqual(Inventory.get(items, "ReinforcedFrame"), 0, "Reinforced frame used")
    assertEqual(Inventory.get(items, "Iron"), 5, "Iron for the actuator untouched")
end)

test("Restoring without enough resources changes nothing", function()
    local state = Restoration.new()
    local items: Inventory.Items = { Iron = 10, MechanicalScrap = 4 }
    local ok, reason = Restoration.restore(state, items, QuestItemSet.new(), "Groundskeeper", "Frame")
    assert(not ok, "Should fail")
    assertEqual(reason, "NotEnough" :: Restoration.RestoreFailReason?, "reason")
    assertEqual(Inventory.get(items, "Iron"), 10, "Iron untouched")
    assert(not Restoration.isRestored(state, "Groundskeeper", "Frame"), "Frame not restored")
end)

test("A component can't be restored twice", function()
    local state, items, questItems = richPlayer()
    Restoration.restore(state, items, questItems, "Groundskeeper", "Frame")
    Inventory.add(items, "ReinforcedFrame", 1, CAPACITY)
    local ok, reason = Restoration.restore(state, items, questItems, "Groundskeeper", "Frame")
    assert(not ok, "Second restore should fail")
    assertEqual(reason, "AlreadyRestored" :: Restoration.RestoreFailReason?, "reason")
    assertEqual(Inventory.get(items, "ReinforcedFrame"), 1, "Nothing spent the second time")
end)

test("The core needs the quest item and consumes it", function()
    local state = Restoration.new()
    local questItems = QuestItemSet.new()
    local ok, reason = Restoration.restore(state, Inventory.new(), questItems, "Groundskeeper", "Core")
    assert(not ok, "Core without the quest item should fail")
    assertEqual(reason, "MissingQuestItem" :: Restoration.RestoreFailReason?, "reason")

    QuestItemSet.grant(questItems, "GroundskeeperCore")
    assert(Restoration.restore(state, Inventory.new(), questItems, "Groundskeeper", "Core"), "Core should restore")
    assert(not QuestItemSet.has(questItems, "GroundskeeperCore"), "The core item is installed, not kept")
end)

test("An unknown component is refused", function()
    local state, items, questItems = richPlayer()
    local ok, reason = Restoration.restore(state, items, questItems, "Groundskeeper", "Wings")
    assert(not ok, "Unknown component should fail")
    assertEqual(reason, "UnknownComponent" :: Restoration.RestoreFailReason?, "reason")
end)

test("An unknown Colossus is a programmer error", function()
    assertError(function()
        Restoration.isRestored(Restoration.new(), "Dragon" :: any, "Frame")
    end)
end)

test("canRestore matches restore and changes nothing", function()
    local state, items, questItems = richPlayer()
    assert(Restoration.canRestore(state, items, questItems, "Groundskeeper", "Frame"), "Should be possible")
    assertEqual(Inventory.get(items, "ReinforcedFrame"), 1, "canRestore spends nothing")
    assert(not Restoration.isRestored(state, "Groundskeeper", "Frame"), "canRestore marks nothing")
end)

test("Awakening needs every component", function()
    local state, items, questItems = richPlayer()
    Restoration.restore(state, items, questItems, "Groundskeeper", "Frame")
    local ok, reason = Restoration.canAwaken(state, "Groundskeeper")
    assert(not ok, "Should not awaken with one component")
    assertEqual(reason, "NotAllRestored" :: Restoration.AwakenFailReason?, "reason")
end)

test("Full restoration fits the GDD costs exactly and allows awakening", function()
    local state, items, questItems = richPlayer()
    restoreAll(state, items, questItems)
    assertEqual(Restoration.restoredCount(state, "Groundskeeper"), 4, "restored count")
    assertEqual(next(items), nil, "Every resource was spent")
    assert(Restoration.canAwaken(state, "Groundskeeper"), "Should be able to awaken")
end)

test("Awakening grants the reward once", function()
    local state, items, questItems = richPlayer()
    restoreAll(state, items, questItems)
    local ok, _, granted = Restoration.awaken(state, items, "Groundskeeper", CAPACITY)
    assert(ok and granted ~= nil, "Awakening should succeed")
    assert(Restoration.isAwakened(state, "Groundskeeper"), "Should be awake")
    assertEqual(Inventory.get(items, "Iron"), 10, "Iron reward")
    assertEqual(Inventory.get(items, "Copper"), 10, "Copper reward")

    local again, reason = Restoration.awaken(state, items, "Groundskeeper", CAPACITY)
    assert(not again, "Second awakening should fail")
    assertEqual(reason, "AlreadyAwakened" :: Restoration.AwakenFailReason?, "reason")
    assertEqual(Inventory.get(items, "Iron"), 10, "No second reward")
end)

test("Awakening respects storage capacity", function()
    local state, items, questItems = richPlayer()
    restoreAll(state, items, questItems)
    Inventory.add(items, "Iron", 495, CAPACITY)
    local _, _, granted = Restoration.awaken(state, items, "Groundskeeper", CAPACITY)
    assert(granted ~= nil, "Should grant")
    assertEqual(Inventory.get(granted, "Iron"), 5, "Only 5 Iron fits")
    assertEqual(Inventory.get(items, "Iron"), CAPACITY, "Iron at capacity")
end)

test("Nothing can be restored after awakening", function()
    local state, items, questItems = richPlayer()
    restoreAll(state, items, questItems)
    Restoration.awaken(state, items, "Groundskeeper", CAPACITY)
    local ok, reason = Restoration.canRestore(state, items, questItems, "Groundskeeper", "Frame")
    assert(not ok, "Should fail")
    assertEqual(reason, "AlreadyAwakened" :: Restoration.RestoreFailReason?, "reason")
end)

test("snapshot is a deep copy", function()
    local state, items, questItems = richPlayer()
    Restoration.restore(state, items, questItems, "Groundskeeper", "Frame")
    local copy = Restoration.snapshot(state)
    Restoration.restore(copy, items, questItems, "Groundskeeper", "Actuator")
    assert(not Restoration.isRestored(state, "Groundskeeper", "Actuator"), "Original unchanged")
end)

test("sanitize drops unknown entries and bad values", function()
    assertEqual(next(Restoration.sanitize(nil)), nil, "nil gives empty state")
    local clean = Restoration.sanitize({
        Groundskeeper = { restored = { Frame = true, Wings = true, Actuator = "yes" }, awakened = false },
        Dragon = { restored = { Frame = true }, awakened = true },
    })
    assert(Restoration.isRestored(clean, "Groundskeeper", "Frame"), "Frame kept")
    assert(not Restoration.isRestored(clean, "Groundskeeper", "Actuator"), "Non-true value dropped")
    assertEqual(Restoration.restoredCount(clean, "Groundskeeper"), 1, "Only one valid component")
    assertEqual((clean :: any).Dragon, nil, "Unknown Colossus dropped")
end)

test("sanitize refuses an awakened flag without every component", function()
    local clean = Restoration.sanitize({ Groundskeeper = { restored = { Frame = true }, awakened = true } })
    assert(not Restoration.isAwakened(clean, "Groundskeeper"), "Awakened flag should be dropped")
end)

test("sanitize keeps a genuine awakening", function()
    local clean = Restoration.sanitize({
        Groundskeeper = {
            restored = { Frame = true, Actuator = true, EnergySystem = true, Core = true },
            awakened = true,
        },
    })
    assert(Restoration.isAwakened(clean, "Groundskeeper"), "Awakening kept")
end)

test("The core quest item is needed until the core is installed", function()
    local state, items, questItems = richPlayer()
    assert(Restoration.needsQuestItem(state, "GroundskeeperCore"), "Needed before installing")
    Restoration.restore(state, items, questItems, "Groundskeeper", "Core")
    assert(not Restoration.needsQuestItem(state, "GroundskeeperCore"), "Not needed after installing")
end)

-- Enough of everything for the Guardian's seven systems.
local function guardianPlayer(): (Restoration.RestorationState, Inventory.Items, QuestItemSet.QuestItemSet)
    local items: Inventory.Items = {
        Iron = 40,
        MechanicalScrap = 20,
        AncientAlloy = 10,
        MechanicalActuator = 2,
        ConductiveWiring = 2,
        AdvancedCircuit = 2,
        EnergyConduit = 3,
    }
    local questItems = QuestItemSet.new()
    QuestItemSet.grant(questItems, "ControlBlueprint")
    QuestItemSet.grant(questItems, "GuardianCore")
    return Restoration.new(), items, questItems
end

local GUARDIAN_SIX = { "Frame", "LegActuators", "ArmAssemblies", "OpticalSystem", "EnergyConduits", "ControlSystem" }

test("The Guardian's core goes in last", function()
    local state, items, questItems = guardianPlayer()
    local ok, reason = Restoration.restore(state, items, questItems, "Guardian", "Core")
    assert(not ok, "Core first should fail")
    assertEqual(reason, "OthersFirst" :: Restoration.RestoreFailReason?, "reason")
    assert(QuestItemSet.has(questItems, "GuardianCore"), "Core kept")
    for i = 1, 5 do
        Restoration.restore(state, items, questItems, "Guardian", GUARDIAN_SIX[i])
    end
    ok, reason = Restoration.restore(state, items, questItems, "Guardian", "Core")
    assertEqual(reason, "OthersFirst" :: Restoration.RestoreFailReason?, "still one to go")
    assert(Restoration.restore(state, items, questItems, "Guardian", "ControlSystem"), "control system")
    assert(Restoration.restore(state, items, questItems, "Guardian", "Core"), "core last")
    assert(Restoration.canAwaken(state, "Guardian"), "ready to awaken")
end)

test("The Guardian's first six systems repair in any order", function()
    local state, items, questItems = guardianPlayer()
    for i = #GUARDIAN_SIX, 1, -1 do
        local ok, reason = Restoration.restore(state, items, questItems, "Guardian", GUARDIAN_SIX[i])
        assert(ok, `{GUARDIAN_SIX[i]} failed: {reason}`)
    end
    assertEqual(Restoration.restoredCount(state, "Guardian"), 6, "six restored")
    assertEqual(Inventory.get(items, "Iron"), 0, "iron spent")
    assertEqual(Inventory.get(items, "AncientAlloy"), 0, "alloy spent")
    assert(not QuestItemSet.has(questItems, "ControlBlueprint"), "blueprint used")
end)

test("The Groundskeeper's core has no last rule", function()
    local state, items, questItems = richPlayer()
    assert(Restoration.restore(state, items, questItems, "Groundskeeper", "Core"), "core any time")
end)

test("A keepsake quest item is offered until held; a part's item only while needed", function()
    local state = Restoration.new()
    local held = QuestItemSet.new()
    assert(Restoration.offersQuestItem(state, held, "AncientAccessKey"), "key offered")
    QuestItemSet.grant(held, "AncientAccessKey")
    assert(not Restoration.offersQuestItem(state, held, "AncientAccessKey"), "key held")
    assert(Restoration.offersQuestItem(state, held, "ControlBlueprint"), "blueprint needed")
    assert(not Restoration.usesQuestItem("AncientAccessKey"), "no repair uses the key")
    assert(Restoration.usesQuestItem("GuardianCore"), "the core is a part")
end)

TestHelpers.finish("Restoration")
