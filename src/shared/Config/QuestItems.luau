--!strict

--[[
    Quest item definitions. Quest items are unique per player: a player holds one
    or none. They are never stacked, traded, multiplied or affected by bonuses,
    and they do not count against storage capacity.
]]

export type QuestItemId = "GroundskeeperCore" | "ControlBlueprint" | "GuardianCore" | "AncientAccessKey" | "WardensHead"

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
        description = "The Restorers' plan of the Guardian's control system, kept in the temple's study.",
        hint = "It lies in the study of the Temple of the Restorers, north-west of the Basin.",
    }),
    GuardianCore = define({
        id = "GuardianCore",
        displayName = "Guardian Core",
        description = "The Guardian's heart. It holds a sliver of the light that was taken.",
        hint = "The Gate Lion guards it in the Undercroft beneath the temple.",
    }),
    -- It winds up Echo (server SanctuaryService), and is not used up.
    AncientAccessKey = define({
        id = "AncientAccessKey",
        displayName = "Ancient Access Key",
        description = "A brass key shaped like a feather, cold to the touch. Some door, somewhere, still waits for it.",
        hint = "It lies in the temple's study, beside the Control Blueprint.",
    }),
    -- A keepsake: nothing uses it up.
    WardensHead = define({
        id = "WardensHead",
        displayName = "The Warden's Head",
        description = "All that the chains left of him: his head in its torn hood, turned to stone. Somebody in the valley may know the face.",
        hint = "It lies where he fell, on the field behind the Vault door.",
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
