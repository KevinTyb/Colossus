--!strict

--[[
    Works out the player's next objective from their state, so the HUD can always
    say what to do next. Pure: no Roblox services, tested in Lune.

    The first awakening teaches one thing at a time: scan (which reveals the crystals),
    mine the crystals for the energy system, craft the frame, gather for the actuator,
    then find the core and awaken.
]]

local Colossi = require("../Config/Colossi")
local Inventory = require("../Inventory/Inventory")
local Items = require("../Config/Items")
local PlayerFlags = require("../Config/PlayerFlags")
local Progression = require("../Progression/Progression")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local QuestItems = require("../Config/QuestItems")
local Recipes = require("../Config/Recipes")
local Restoration = require("../Restoration/Restoration")

export type ObjectiveId = "Scan" | "Gather" | "Craft" | "LevelUp" | "FindQuestItem" | "Repair" | "Awaken" | "Explore"

export type Objective = {
    id: ObjectiveId,
    title: string,
    detail: string,
}

export type ObjectiveState = {
    inventory: Inventory.Items,
    questItems: QuestItemSet.QuestItemSet,
    restoration: Restoration.RestorationState,
    flags: PlayerFlags.Flags,
    xp: number,
}

local COLOSSUS: Colossi.ColossusId = "Groundskeeper"
-- The order repairs are taught in. The crystals come first because the scan reveals them.
local TEACHING_ORDER: { Colossi.ComponentId } = { "EnergySystem", "Frame", "Actuator", "Core" }

-- Where each raw resource is found, for gather hints.
local SOURCES: { [Items.ItemId]: string } = {
    Iron = "iron veins in the Grove",
    Copper = "copper veins in the Grove",
    MechanicalScrap = "scrap piles in the Grove",
    EnergyCrystal = "the soft crystals you found by the rocks",
}

local Objectives = {}

local function progressText(cost: { [Items.ItemId]: number }, items: Inventory.Items): (string, { Items.ItemId })
    local parts: { string } = {}
    local short: { Items.ItemId } = {}
    for _, itemId: Items.ItemId in Items.order do
        local amount = cost[itemId]
        if amount ~= nil then
            local have = math.min(Inventory.get(items, itemId), amount)
            table.insert(parts, `{Items.get(itemId).displayName} {have}/{amount}`)
            if have < amount then
                table.insert(short, itemId)
            end
        end
    end
    return table.concat(parts, ", "), short
end

local function gather(cost: { [Items.ItemId]: number }, items: Inventory.Items, purpose: string): Objective
    local progress, short = progressText(cost, items)
    local where: { string } = {}
    for _, itemId: Items.ItemId in short do
        local source = SOURCES[itemId]
        if source ~= nil then
            table.insert(where, source)
        end
    end
    local hint = if #where > 0 then ` Mine {table.concat(where, " and ")}.` else ""
    return { id = "Gather", title = `Gather for {purpose}`, detail = `{progress}.{hint}` }
end

-- The step towards one missing crafted part.
local function towardsCraft(recipe: Recipes.RecipeDefinition, state: ObjectiveState): Objective
    local level = Progression.levelForXp(state.xp)
    if level < recipe.unlockLevel then
        return {
            id = "LevelUp",
            title = `Reach level {recipe.unlockLevel}`,
            detail = `The {recipe.displayName} recipe unlocks at level {recipe.unlockLevel}.`,
        }
    end
    if Inventory.canAfford(state.inventory, recipe.cost) then
        return {
            id = "Craft",
            title = `Craft a {recipe.displayName}`,
            detail = `Use the workbench at the Restorer's Camp ({Recipes.describeCost(recipe)}).`,
        }
    end
    return gather(recipe.cost, state.inventory, `a {recipe.displayName}`)
end

local function towardsComponent(component: Colossi.ComponentDefinition, state: ObjectiveState): Objective
    local questItem: QuestItems.QuestItemId? = component.questItem
    if questItem ~= nil and not QuestItemSet.has(state.questItems, questItem) then
        local definition = QuestItems.get(questItem)
        return { id = "FindQuestItem", title = `Find the {definition.displayName}`, detail = definition.hint }
    end

    local _, short = progressText(component.cost, state.inventory)
    if #short == 0 then
        return {
            id = "Repair",
            title = `Repair the {component.displayName}`,
            detail = "You have everything it needs. Repair it on the Groundskeeper.",
        }
    end

    -- A crafted part is the next step before any raw resources it lacks.
    for _, itemId: Items.ItemId in short do
        if Items.get(itemId).category == "Component" and Recipes.isRecipeId(itemId) then
            return towardsCraft(Recipes.get(itemId :: Recipes.RecipeId), state)
        end
    end
    return gather(component.cost, state.inventory, `the {component.displayName}`)
end

function Objectives.next(state: ObjectiveState): Objective
    if Restoration.isAwakened(state.restoration, COLOSSUS) then
        return {
            id = "Explore",
            title = "The Guardian sleeps",
            detail = "The Groundskeeper is awake and your gauntlet is stronger. Explore the valley.",
        }
    end
    if Restoration.canAwaken(state.restoration, COLOSSUS) then
        return {
            id = "Awaken",
            title = "Awaken the Groundskeeper",
            detail = "Every part is repaired. Hold the prompt at its head.",
        }
    end
    local scanned: PlayerFlags.FlagId = "ScannerTutorialDone"
    if state.flags[scanned] ~= true then
        return {
            id = "Scan",
            title = "Scan the Forgotten Grove",
            detail = "Go to the Grove and use your scanner (Q, or the Scan button) to find what's hidden there.",
        }
    end
    for _, componentId: Colossi.ComponentId in TEACHING_ORDER do
        if not Restoration.isRestored(state.restoration, COLOSSUS, componentId) then
            local component = Colossi.findComponent(COLOSSUS, componentId)
            if component ~= nil then
                return towardsComponent(component, state)
            end
        end
    end
    -- Unreachable while TEACHING_ORDER lists every component; kept as a safe fallback.
    return { id = "Explore", title = "Explore the valley", detail = "" }
end

Objectives.TeachingOrder = table.freeze(TEACHING_ORDER)

return table.freeze(Objectives)
