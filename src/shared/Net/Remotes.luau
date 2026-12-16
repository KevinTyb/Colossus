--!strict

--[[
    Names of the RemoteEvents the server creates in ReplicatedStorage.Remotes,
    and the shapes of what they carry.

    Players act through ProximityPrompts, whose Triggered event fires on the server,
    so the client never sends item ids or amounts.
]]

local Inventory = require("../Inventory/Inventory")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Restoration = require("../Restoration/Restoration")

export type StateSnapshot = {
    inventory: Inventory.Items,
    questItems: QuestItemSet.QuestItemSet,
    restoration: Restoration.RestorationState,
    capacity: number,
    gauntletTier: number,
}

export type NoticeKind = "Info" | "Success" | "Warning"

local Remotes = {
    FolderName = "Remotes",

    -- Server -> client: the player's full state (StateSnapshot).
    StateChanged = "StateChanged",
    -- Server -> client: a short message for the HUD (text: string, kind: NoticeKind).
    Notice = "Notice",
    -- Server -> client: play the awakening for a Colossus (colossusId: string).
    Awakened = "Awakened",
    -- Client -> server: the client is ready to receive state. No arguments.
    ClientReady = "ClientReady",
}

return table.freeze(Remotes)
