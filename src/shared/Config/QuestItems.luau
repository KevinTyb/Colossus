--!strict

--[[
    Quest item definitions. Quest items are unique per player: a player holds one
    or none. They are never stacked, traded, multiplied or affected by bonuses,
    and they do not count against storage capacity.
]]

export type QuestItemId = "GroundskeeperCore" | "ControlBlueprint" | "GuardianCore" | "AncientAccessKey"

export type QuestItemDefinition = {
    id: QuestItemId,
    displayName: string,
    description: string,
    hint: string,
}

local function define(definition: QuestItemDefinition): QuestItemDefinition
    return table.freeze(definition)
end

local definitions: { [QuestItemId]: QuestItemDefinition } = {
    GroundskeeperCore = define({
        id = "GroundskeeperCore",
        displayName = "Groundskeeper Core",
        description = "A dim lantern-shaped core, recovered from the abandoned workshop in the Grove.",
        hint = "Search the abandoned workshop in the Grove.",
    }),
    ControlBlueprint = define({
        id = "ControlBlueprint",
        displayName = "Guardian Control Blueprint",
        description = "The Restorers' plan of the Guardian's control system, kept in the Sealed Archive.",
        hint = "It lies somewhere in the Sealed Archive, north-west of the Basin.",
    }),
    GuardianCore = define({
        id = "GuardianCore",
        displayName = "Guardian Core",
        description = "The Guardian's heart. It holds a sliver of the light that was taken.",
        hint = "The Corrupted Warden holds it, deep in the Vault below the Archive.",
    }),
    -- Kept for Echo's secret quest (M6): nothing in M4 uses it up.
    AncientAccessKey = define({
        id = "AncientAccessKey",
        displayName = "Ancient Access Key",
        description = "A brass key shaped like a feather, cold to the touch. Some door, somewhere, still waits for it.",
        hint = "It lies in the Archive's inner study, beside the Control Blueprint.",
    }),
}

table.freeze(definitions)

local QuestItems = {}

QuestItems.definitions = definitions

function QuestItems.isQuestItemId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: QuestItemId] ~= nil
end

function QuestItems.get(id: QuestItemId): QuestItemDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown quest item id: {id}`, 2)
    end
    return definition
end

return table.freeze(QuestItems)
