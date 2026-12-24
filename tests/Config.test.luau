--!strict

-- Data checks for the Colossus and resource node definitions.

local Colossi = require("../src/shared/Config/Colossi")
local Items = require("../src/shared/Config/Items")
local Levels = require("../src/shared/Config/Levels")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local QuestItems = require("../src/shared/Config/QuestItems")
local Recipes = require("../src/shared/Config/Recipes")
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
        assert(node.scanInfo ~= "", `{key} needs scanner info`)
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
    -- A crafted part counts if a level 1 or 2 recipe makes it from tier 1 resources.
    local function obtainable(itemId: string): boolean
        if supplied[itemId] then
            return true
        end
        for _, recipe in Recipes.definitions do
            if recipe.output == itemId and recipe.unlockLevel <= 2 then
                for input in recipe.cost do
                    if not supplied[input] then
                        return false
                    end
                end
                return true
            end
        end
        return false
    end
    for _, component in Colossi.get("Groundskeeper").components do
        for itemId in component.cost do
            assert(obtainable(itemId), `Nothing in the Grove provides {itemId}`)
        end
    end
end)

test("The Groundskeeper's frame needs a crafted Reinforced Frame", function()
    local frame = Colossi.findComponent("Groundskeeper", "Frame")
    assert(frame ~= nil, "Frame exists")
    local reinforced: Items.ItemId = "ReinforcedFrame"
    assertEqual(frame.cost[reinforced], 1, "One Reinforced Frame")
    assertEqual(Recipes.get("ReinforcedFrame").unlockLevel, 1, "Craftable from the start")
end)

test("Every recipe is valid", function()
    for key, recipe in Recipes.definitions do
        assertEqual(recipe.id, key, `Recipe stored under {key}`)
        local output: Items.ItemId? = recipe.output
        if recipe.weaponTier ~= nil then
            assertEqual(output, nil, `{key} upgrades the weapon and makes no item`)
            assert(recipe.weaponTier >= 2, `{key} upgrades to a real tier`)
        else
            assert(output ~= nil and Items.isItemId(output), `{key} makes an unknown item`)
            -- Parts, and Ancient Alloy, the one resource that is also crafted.
            local category = Items.get(output :: Items.ItemId).category
            assert(category == "Component" or output == "AncientAlloy", `{key} output category`)
        end
        assert(isPositiveWhole(recipe.outputAmount), `{key} has a bad output amount`)
        assert(recipe.unlockLevel >= 1 and recipe.unlockLevel <= Levels.MaxLevel, `{key} has a bad level`)
        assert(isPositiveWhole(recipe.xp), `{key} has bad XP`)
        assert(next(recipe.cost) ~= nil, `{key} costs nothing`)
        for itemId, amount in recipe.cost do
            assert(Items.isItemId(itemId), `{key} costs unknown item {itemId}`)
            assert(isPositiveWhole(amount), `{key} has a bad amount for {itemId}`)
            assert(itemId ~= recipe.output, `{key} uses its own output`)
        end
        assert(table.isfrozen(recipe) and table.isfrozen(recipe.cost), `{key} is not frozen`)
    end
end)

test("The recipe order lists every recipe once, by unlock level", function()
    local seen: { [string]: boolean } = {}
    local lastLevel = 0
    for _, id: Recipes.RecipeId in Recipes.order do
        assert(not seen[id], `{id} listed twice`)
        seen[id] = true
        local level = Recipes.get(id).unlockLevel
        assert(level >= lastLevel, `{id} is out of level order`)
        lastLevel = level
    end
    for key in Recipes.definitions do
        assert(seen[key], `{key} missing from the order`)
    end
end)

test("Level thresholds start at 0 and rise", function()
    assertEqual(Levels.XpToReach[1], 0, "Level 1 needs no XP")
    assertEqual(Levels.MaxLevel, 10, "Ten levels (GDD)")
    for level = 2, Levels.MaxLevel do
        assert(Levels.XpToReach[level] > Levels.XpToReach[level - 1], `Level {level} must need more XP`)
    end
    assert(Levels.MaxXp >= Levels.XpToReach[Levels.MaxLevel], "MaxXp covers the max level")
end)

test("The first awakening reaches level 3 and its recipes", function()
    -- The cheapest honest path: mine exactly what is needed, craft the frame, restore and awaken.
    local need: { [string]: number } = {}
    local function addCost(cost: { [Items.ItemId]: number })
        for itemId: Items.ItemId, amount in cost do
            local recipe = Recipes.definitions[(itemId :: string) :: Recipes.RecipeId]
            if recipe ~= nil and Items.get(itemId).category == "Component" then
                for _ = 1, amount do
                    addCost(recipe.cost)
                end
            else
                need[itemId] = (need[itemId] or 0) + amount
            end
        end
    end
    local xp = 0
    local colossus = Colossi.get("Groundskeeper")
    for _, component in colossus.components do
        addCost(component.cost)
        xp += component.xp
        for itemId, amount in component.cost do
            local recipe = Recipes.definitions[(itemId :: string) :: Recipes.RecipeId]
            if recipe ~= nil then
                xp += recipe.xp * amount
            end
        end
    end
    xp += colossus.awakeningXp
    for itemId, amount in need do
        for _, node in ResourceNodes.definitions do
            if node.item == itemId then
                xp += math.ceil(amount / node.yield) * node.xp
            end
        end
    end
    assert(xp >= Levels.XpToReach[3], `First awakening gives {xp} XP, level 3 needs {Levels.XpToReach[3]}`)
    assert(xp < Levels.XpToReach[4], `First awakening gives {xp} XP, which already reaches level 4`)
end)

test("Every node gives XP", function()
    for key, node in ResourceNodes.definitions do
        assert(isPositiveWhole(node.xp), `{key} needs XP`)
    end
    for key, colossus in Colossi.definitions do
        assert(isPositiveWhole(colossus.awakeningXp), `{key} needs awakening XP`)
        for _, component in colossus.components do
            assert(isPositiveWhole(component.xp), `{key}.{component.id} needs XP`)
        end
    end
end)

test("Player flags are known and unique", function()
    local seen: { [string]: boolean } = {}
    for _, id in PlayerFlags.ids do
        assert(not seen[id], `{id} twice`)
        seen[id] = true
        assert(PlayerFlags.isFlagId(id), `{id} should be known`)
    end
    assert(not PlayerFlags.isFlagId("Nope"), "Unknown flag")
end)

test("Only seen-flags can be set by the client", function()
    assert(PlayerFlags.isClientSettable("SeenFirstSight"), "first sight")
    assert(PlayerFlags.isClientSettable("SeenGroundskeeperAwakening"), "awakening cinematic")
    assert(not PlayerFlags.isClientSettable("ScannerTutorialDone"), "the scan reveal is server-only")
    assert(not PlayerFlags.isClientSettable(42), "non-strings")
    for _, id in PlayerFlags.ids do
        if PlayerFlags.isClientSettable(id) then
            assert(string.sub(id, 1, 4) == "Seen", `{id} is client-settable but is not a Seen flag`)
        end
    end
end)

test("describeRequirement lists costs in item order and quest items last", function()
    local frame = Colossi.findComponent("Groundskeeper", "Frame")
    local core = Colossi.findComponent("Groundskeeper", "Core")
    assert(frame ~= nil and core ~= nil, "Components exist")
    local actuator = Colossi.findComponent("Groundskeeper", "Actuator")
    assert(actuator ~= nil, "Actuator exists")
    assertEqual(Colossi.describeRequirement(frame), "1 Reinforced Frame", "Frame")
    assertEqual(Colossi.describeRequirement(actuator), "5 Iron, 5 Copper", "Actuator")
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

test("The Groundskeeper's awakening grants the Tier II gauntlet", function()
    assertEqual(Colossi.get("Groundskeeper").awakeningGauntletTier, 2, "Tier II")
end)

test("The Guardian wakes as his Core goes in, and only he does", function()
    local guardian = Colossi.get("Guardian")
    assertEqual(guardian.awakensOnLastRepair, true, "wakes on the Core")
    assertEqual(Colossi.get("Groundskeeper").awakensOnLastRepair, nil, "the Keeper has his own prompt")
    local last = guardian.components[#guardian.components]
    assertEqual(last.last, true, "the Core goes in last")
    local flag = guardian.awakenedFlag
    assert(flag ~= nil and table.find(PlayerFlags.ids, flag) ~= nil, "his flag is a known flag")
    assert(not PlayerFlags.isClientSettable(flag), "and only the server sets it")
end)

TestHelpers.finish("Config")
