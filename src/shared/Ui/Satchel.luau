--!strict

--[[
    What the Satchel page of the Journal shows: everything the player carries, in groups, and
    what each material is still good for.
]]

local Colossi = require("../Config/Colossi")
local ItemNotes = require("../Config/ItemNotes")
local Items = require("../Config/Items")
local QuestItems = require("../Config/QuestItems")
local Recipes = require("../Config/Recipes")

export type Entry = {
    -- An item's id or a quest item's; they never clash.
    id: string,
    name: string,
    -- Nil for a keepsake: you have it or you don't.
    count: number?,
    about: string,
    -- What it is used for, by name. Empty for a keepsake.
    uses: { string },
}
export type Group = { title: string, entries: { Entry } }

local Satchel = {}

local keepsakes: { QuestItems.QuestItemId } =
    { "GroundskeeperCore", "ControlBlueprint", "GuardianCore", "AncientAccessKey", "WardensHead" }
Satchel.keepsakes = table.freeze(keepsakes)

local colossusOrder: { Colossi.ColossusId } = { "Groundskeeper", "Guardian" }

-- The recipes and repairs that take this item, by name.
function Satchel.usesOf(id: Items.ItemId): { string }
    local uses: { string } = {}
    for _, recipeId: Recipes.RecipeId in Recipes.order do
        local recipe = Recipes.get(recipeId)
        if recipe.cost[id] ~= nil then
            table.insert(uses, recipe.displayName)
        end
    end
    for _, colossusId: Colossi.ColossusId in colossusOrder do
        local colossus = Colossi.get(colossusId)
        for _, component in colossus.components do
            if component.cost[id] ~= nil then
                table.insert(uses, `{colossus.displayName}: {component.displayName}`)
            end
        end
    end
    return uses
end

-- The groups with something in them. Nothing held at all gives an empty list.
function Satchel.groups(
    inventory: { [Items.ItemId]: number },
    questItems: { [QuestItems.QuestItemId]: boolean }
): { Group }
    local materials: Group = { title = "Materials", entries = {} }
    local parts: Group = { title = "Parts", entries = {} }
    local kept: Group = { title = "Keepsakes", entries = {} }
    for _, id: Items.ItemId in Items.order do
        local count = inventory[id] or 0
        if count > 0 then
            local item = Items.get(id)
            local group = if item.category == "Component" then parts else materials
            table.insert(group.entries, {
                id = id :: string,
                name = item.displayName,
                count = count,
                about = ItemNotes.of(id),
                uses = Satchel.usesOf(id),
            })
        end
    end
    for _, id: QuestItems.QuestItemId in keepsakes do
        if questItems[id] == true then
            local item = QuestItems.get(id)
            table.insert(kept.entries, {
                id = id :: string,
                name = item.displayName,
                count = nil,
                about = item.description,
                uses = {},
            })
        end
    end
    local groups: { Group } = {}
    for _, group in { materials, parts, kept } do
        if #group.entries > 0 then
            table.insert(groups, group)
        end
    end
    return groups
end

return table.freeze(Satchel)
