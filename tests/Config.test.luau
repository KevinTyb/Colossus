--!strict

-- Data checks for the Colossus and resource node definitions.

local Colossi = require("../src/shared/Config/Colossi")
local Items = require("../src/shared/Config/Items")
local QuestItems = require("../src/shared/Config/QuestItems")
local MovementConfig = require("../src/shared/Config/MovementConfig")
local ResourceNodes = require("../src/shared/Config/ResourceNodes")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function isPositiveWhole(value: number): boolean
    return value == value and value ~= math.huge and math.floor(value) == value and value >= 1
end

test("Every Colossus id matches its key", function()
    for key, colossus in Colossi.definitions do
        assertEqual(colossus.id, key, `Colossus stored under {key}`)
    end
end)

test("The Groundskeeper has the four GDD components in order", function()
    local ids = {}
    for _, component in Colossi.get("Groundskeeper").components do
        table.insert(ids, component.id)
    end
    assertEqual(table.concat(ids, ","), "Frame,Actuator,EnergySystem,Core", "Component order")
end)

test("Component ids are unique within a Colossus", function()
    for key, colossus in Colossi.definitions do
        local seen: { [string]: boolean } = {}
        for _, component in colossus.components do
            assert(not seen[component.id], `{key} has {component.id} twice`)
            seen[component.id] = true
        end
    end
end)

test("Every component has a requirement made of real items and quest items", function()
    for key, colossus in Colossi.definitions do
        for _, component in colossus.components do
            local hasRequirement = component.questItem ~= nil
            for itemId, amount in component.cost do
                assert(Items.isItemId(itemId), `{key}.{component.id} costs unknown item {itemId}`)
                assert(isPositiveWhole(amount), `{key}.{component.id} has a bad amount for {itemId}`)
                hasRequirement = true
            end
            if component.questItem ~= nil then
                assert(QuestItems.isQuestItemId(component.questItem), `{key}.{component.id} needs unknown quest item`)
            end
            assert(hasRequirement, `{key}.{component.id} has no requirement`)
        end
    end
end)

test("Awakening rewards use real items and positive amounts", function()
    for key, colossus in Colossi.definitions do
        for itemId, amount in colossus.awakeningReward do
            assert(Items.isItemId(itemId), `{key} rewards unknown item {itemId}`)
            assert(isPositiveWhole(amount), `{key} has a bad reward amount for {itemId}`)
        end
    end
end)

test("Colossus data is frozen", function()
    assert(table.isfrozen(Colossi.definitions), "definitions")
    local colossus = Colossi.get("Groundskeeper")
    assert(table.isfrozen(colossus), "Groundskeeper")
    assert(table.isfrozen(colossus.components), "components")
    for _, component in colossus.components do
        assert(table.isfrozen(component), `{component.id}`)
        assert(table.isfrozen(component.cost), `{component.id} cost`)
    end
end)

test("findComponent finds real components and returns nil otherwise", function()
    local frame = Colossi.findComponent("Groundskeeper", "Frame")
    assert(frame ~= nil and frame.displayName == "Structural Frame", "Frame should be found")
    assertEqual(Colossi.findComponent("Groundskeeper", "Wings"), nil, "Unknown component")
end)

test("Every node type is valid", function()
    for key, node in ResourceNodes.definitions do
        assertEqual(node.id, key, `Node stored under {key}`)
        assert(Items.isItemId(node.item), `{key} yields unknown item`)
        assert(isPositiveWhole(node.yield), `{key} has a bad yield`)
        assert(node.cooldownSeconds > 0, `{key} needs a cooldown`)
        assert(node.maxDistance > 0, `{key} needs a max distance`)
        assert(node.requiredTier >= 1 and node.requiredTier <= 3, `{key} has a bad tier`)
        assert(table.isfrozen(node), `{key} is not frozen`)
    end
end)

test("The Grove supplies every resource the Groundskeeper needs", function()
    local supplied: { [string]: boolean } = {}
    for _, node in ResourceNodes.definitions do
        if node.requiredTier == 1 then
            supplied[node.item] = true
        end
    end
    for _, component in Colossi.get("Groundskeeper").components do
        for itemId in component.cost do
            assert(supplied[itemId], `No tier 1 node yields {itemId}`)
        end
    end
end)

test("describeRequirement lists costs in item order and quest items last", function()
    local frame = Colossi.findComponent("Groundskeeper", "Frame")
    local core = Colossi.findComponent("Groundskeeper", "Core")
    assert(frame ~= nil and core ~= nil, "Components exist")
    assertEqual(Colossi.describeRequirement(frame), "10 Iron, 5 Mechanical Scrap", "Frame")
    assertEqual(Colossi.describeRequirement(core), "Groundskeeper Core", "Core")
end)

test("Every quest item has a display name and a hint", function()
    for key, questItem in QuestItems.definitions do
        assertEqual(questItem.id, key, `Quest item stored under {key}`)
        assert(questItem.displayName ~= "" and questItem.hint ~= "", `{key} needs a name and a hint`)
    end
end)

test("Sprinting is faster than walking", function()
    assert(MovementConfig.WalkSpeed > 0, "Walk speed must be positive")
    assert(MovementConfig.SprintSpeed > MovementConfig.WalkSpeed, "Sprint must be faster than walking")
    assert(table.isfrozen(MovementConfig), "MovementConfig should be frozen")
end)

TestHelpers.finish("Config")
