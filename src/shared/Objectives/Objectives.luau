--!strict

--[[
    Works out the player's next objective from their state, so the HUD can always
    say what to do next. Pure: no Roblox services, tested in Lune.

    The first awakening teaches one thing at a time: scan (which reveals the crystals),
    mine the crystals for the energy system, craft the frame, gather for the actuator,
    then find the core and awaken. After that it leads on through the Quarry, the
    Caverns and the Ruins.
]]

local Archive = require("../World/Archive")
local Temple = require("../World/Temple")
local Colossi = require("../Config/Colossi")
local Dialogue = require("../Config/Dialogue")
local Inventory = require("../Inventory/Inventory")
local Items = require("../Config/Items")
local PlayerFlags = require("../Config/PlayerFlags")
local Progression = require("../Progression/Progression")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local QuestItems = require("../Config/QuestItems")
local Recipes = require("../Config/Recipes")
local Restoration = require("../Restoration/Restoration")
local Writings = require("../Config/Writings")

export type ObjectiveId =
    "Scan"
    | "Gather"
    | "Craft"
    | "LevelUp"
    | "FindQuestItem"
    | "Repair"
    | "Awaken"
    | "Explore"
    | "ClearShaft"
    | "Guardian"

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
    -- What the player has asked whom (Config/Dialogue).
    asked: Dialogue.Asked?,
}

local COLOSSUS: Colossi.ColossusId = "Groundskeeper"
local GUARDIAN: Colossi.ColossusId = "Guardian"
-- The order the tracker suggests the Guardian's systems in (any order works; core last).
local GUARDIAN_ORDER: { Colossi.ComponentId } =
    { "Frame", "LegActuators", "ArmAssemblies", "OpticalSystem", "EnergyConduits", "ControlSystem", "Core" }
-- The order repairs are taught in. The crystals come first because the scan reveals them.
local TEACHING_ORDER: { Colossi.ComponentId } = { "EnergySystem", "Frame", "Actuator", "Core" }

-- Where each raw resource is found, for gather hints.
local SOURCES: { [Items.ItemId]: string } = {
    Iron = "iron veins in the Grove",
    Copper = "copper veins in the Grove",
    MechanicalScrap = "scrap piles in the Grove",
    EnergyCrystal = "the soft crystals you found by the rocks",
    CircuitFragment = "salvage in the Sentinel Ruins",
}

-- The songs of the sanctuary's crystal (Config/SanctuarySongs).
local SONGS: { PlayerFlags.FlagId } = { "SanctuarySong1", "SanctuarySong2", "SanctuarySong3" }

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

-- "a Reinforced Frame", "an Energy Conduit", but only "Conductive Wiring".
local function one(name: string): string
    if string.find(name, "Wiring$") ~= nil or string.find(name, "Alloy$") ~= nil then
        return name
    end
    return if string.find(name, "^[AEIOU]") ~= nil then `an {name}` else `a {name}`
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
            title = `Craft {one(recipe.displayName)}`,
            detail = `Use the Restorer's Forge in the Camp ({Recipes.describeCost(recipe)}).`,
        }
    end
    return gather(recipe.cost, state.inventory, one(recipe.displayName))
end

local function towardsComponent(component: Colossi.ComponentDefinition, state: ObjectiveState, where: string): Objective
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
            detail = `You have everything it needs. Repair it {where}.`,
        }
    end

    -- A crafted part is the next step before any raw resources it lacks.
    for _, itemId: Items.ItemId in short do
        if
            Recipes.isRecipeId(itemId)
            and Progression.levelForXp(state.xp) < Recipes.get((itemId :: string) :: Recipes.RecipeId).unlockLevel
        then
            return towardsCraft(Recipes.get((itemId :: string) :: Recipes.RecipeId), state)
        end
        if Items.get(itemId).category == "Component" and Recipes.isRecipeId(itemId) then
            return towardsCraft(Recipes.get((itemId :: string) :: Recipes.RecipeId), state)
        end
    end
    return gather(component.cost, state.inventory, `the {component.displayName}`)
end

local function hasFlag(state: ObjectiveState, flag: PlayerFlags.FlagId): boolean
    return state.flags[flag] == true
end

--[[
    After the Guardian wakes (the end of the main story): the Warden's Vault, at the top
    of the temple's spiral stair, which opens at level 8. It is optional. Once he is beaten,
    his head, to take; the stairs of light, the songs at the top of them, and Echo to wind up;
    and those who may know whose head it is.
]]
local function afterGuardian(state: ObjectiveState): Objective
    if not Temple.vaultOpen(state.xp) then
        return {
            id = "LevelUp",
            title = `Reach level {Temple.VaultLevel}`,
            detail = "The Guardian is awake. Something stirs at the top of the temple's spiral stair, and it will not open to you yet.",
        }
    end
    local head: QuestItems.QuestItemId = "WardensHead"
    if hasFlag(state, "WardenDefeated") then
        if not hasFlag(state, "WardenHeadTaken") then
            return {
                id = "FindQuestItem",
                title = "Take the Warden's head",
                detail = "It lies where he fell, on the field behind the Vault door.",
            }
        end
        if not hasFlag(state, "SanctuaryVisited") then
            return {
                id = "Explore",
                title = "Climb the stairs of light",
                detail = "They begin where he stood, on the field behind the Vault door, and go up into the clouds.",
            }
        end
        local songs = 0
        for _, song: PlayerFlags.FlagId in SONGS do
            songs += if hasFlag(state, song) then 1 else 0
        end
        if songs < #SONGS then
            return {
                id = "Explore",
                title = `Play the crystal's songs ({songs}/{#SONGS})`,
                detail = "In the sanctuary, at the top of the stairs of light. Listen, then play each one back.",
            }
        end
        if not hasFlag(state, "EchoAwake") then
            local key: QuestItems.QuestItemId = "AncientAccessKey"
            if not QuestItemSet.has(state.questItems, key) then
                return {
                    id = "FindQuestItem",
                    title = "Find a key like a feather",
                    detail = QuestItems.get(key).hint,
                }
            end
            return {
                id = "Explore",
                title = "Wind up the owl",
                detail = "It sleeps behind the wall in the sanctuary, with a keyhole like a feather in its back.",
            }
        end
        local names = Dialogue.unshown(head, state.asked or {})
        if #names > 0 then
            local whom = string.gsub(table.concat(names, " and "), "The ", "the ")
            return {
                id = "Explore",
                title = "Show the Warden's head",
                detail = `Someone in the valley may know the face. Show it to {whom}.`,
            }
        end
        -- The old writing that only Echo can read, and her letter at the end of it.
        local letter: PlayerFlags.FlagId = "WritingLetter"
        if not hasFlag(state, letter) then
            if Writings.isLetterOpen(state.flags) then
                return {
                    id = "Explore",
                    title = "Go back to where Echo slept",
                    detail = "One more thing is written there, on the floor of the small room in the sanctuary.",
                }
            end
            return {
                id = "Explore",
                title = `Follow Echo's light ({Writings.count(state.flags)}/{Writings.total})`,
                detail = "Somebody wrote in light on the ground of this valley. Echo hoots when it feels some near by.",
            }
        end
        return {
            id = "Explore",
            title = "Take an expedition",
            detail = "Every day the Salvager has three new jobs for you. He lives under the upturned boat in the Camp.",
        }
    end
    return {
        id = "Explore",
        title = "Climb to the Warden's Vault",
        detail = "The spiral stair at the back of the temple leads up to a chained door. What waits beyond it is in no song.",
    }
end

--[[
    The Guardian's seven systems: a repair the player can make now comes first, then
    the next system in GUARDIAN_ORDER (craft, gather or find what it needs).
]]
local function towardsGuardian(state: ObjectiveState): Objective
    local where = "at its post on the walkway round the Guardian's feet"
    if Restoration.isAwakened(state.restoration, GUARDIAN) then
        return afterGuardian(state)
    end
    if Restoration.canAwaken(state.restoration, GUARDIAN) then
        -- Setting the Core wakes him; this is only for a save that never woke.
        return {
            id = "Awaken",
            title = "Wake the Guardian",
            detail = "Every system is mended. Go to his Core post on the front of the walkway.",
        }
    end
    for _, componentId: Colossi.ComponentId in GUARDIAN_ORDER do
        if Restoration.canRestore(state.restoration, state.inventory, state.questItems, GUARDIAN, componentId) then
            local component = Colossi.findComponent(GUARDIAN, componentId) :: Colossi.ComponentDefinition
            return {
                id = "Repair",
                title = `Repair the Guardian's {component.displayName}`,
                detail = `You have everything it needs. Repair it {where}.`,
            }
        end
    end
    for _, componentId: Colossi.ComponentId in GUARDIAN_ORDER do
        if not Restoration.isRestored(state.restoration, GUARDIAN, componentId) then
            local component = Colossi.findComponent(GUARDIAN, componentId) :: Colossi.ComponentDefinition
            local blueprint: QuestItems.QuestItemId = "ControlBlueprint"
            if component.questItem == blueprint and not QuestItemSet.has(state.questItems, blueprint) then
                if not Temple.doorsOpen(state.xp) then
                    return {
                        id = "LevelUp",
                        title = `Reach level {Temple.DoorLevel}`,
                        detail = `The Temple of the Restorers opens its bronze doors at level {Temple.DoorLevel}.`,
                    }
                end
                if not Archive.isStudyOpen(state.flags) then
                    local have = Inventory.get(state.inventory, "EnergyConduit")
                    return {
                        id = "Explore",
                        title = "Power the temple's three nodes",
                        detail = `Place an Energy Conduit in each of its three dead power nodes ({Archive.poweredCount(
                            state.flags
                        )}/3). You carry {have}.`,
                    }
                end
                return {
                    id = "FindQuestItem",
                    title = "Take the Control Blueprint",
                    detail = "It lies on the lectern in the temple's study.",
                }
            end
            local objective = towardsComponent(component, state, where)
            if Restoration.restoredCount(state.restoration, GUARDIAN) == 0 and objective.id == "Gather" then
                return {
                    id = "Guardian",
                    title = "Start on the Guardian's repairs",
                    detail = `Its Structural Frame needs {objective.detail}`,
                }
            end
            return objective
        end
    end
    return { id = "Guardian", title = "The Guardian is repaired", detail = "" }
end

--[[
    After the first awakening the tracker leads through the middle of the valley:
    the Quarry, the shaft down into the Caverns, the Caverns, then the Ruins, and on
    to the Guardian. Each step is done once its flag is set, in any order.
]]
local function afterAwakening(state: ObjectiveState): Objective
    if not hasFlag(state, "VisitedQuarry") then
        return {
            id = "Explore",
            title = "Explore the Ironwood Quarry",
            detail = "Follow the road east from the Camp. Scavengers lurk among the deposits, so watch your health.",
        }
    end
    if not hasFlag(state, "ShaftCleared") then
        return {
            id = "ClearShaft",
            title = "Find the way into the Caverns",
            detail = "A collapsed shaft in the Quarry floor glows teal. Strike the rubble with the Restorer's Blade.",
        }
    end
    if not hasFlag(state, "VisitedCaverns") then
        return {
            id = "Explore",
            title = "Descend into the Luminous Caverns",
            detail = "Take the ramp down the cleared shaft. Energy crystals grow in the cave below.",
        }
    end
    if not hasFlag(state, "VisitedRuins") then
        return {
            id = "Explore",
            title = "Reach the Sentinel Ruins",
            detail = "North of the Quarry, past the Guardian's Basin. Sentinels guard it, so level 5 helps.",
        }
    end
    return towardsGuardian(state)
end

function Objectives.next(state: ObjectiveState): Objective
    if Restoration.isAwakened(state.restoration, COLOSSUS) then
        return afterAwakening(state)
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
                return towardsComponent(component, state, "on the Groundskeeper")
            end
        end
    end
    -- Unreachable while TEACHING_ORDER lists every component; kept as a safe fallback.
    return { id = "Explore", title = "Explore the valley", detail = "" }
end

Objectives.TeachingOrder = table.freeze(TEACHING_ORDER)

return table.freeze(Objectives)
