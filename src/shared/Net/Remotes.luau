--!strict

--[[
    Names of the RemoteEvents the server creates in ReplicatedStorage.Remotes,
    and the shapes of what they carry.

    Players act through ProximityPrompts, whose Triggered event fires on the server,
    so the client never sends item ids or amounts. The one exception is CraftRequest,
    which names a recipe: the server checks the id, the player's level, their inventory
    and that they stand at a workbench.
]]

local Inventory = require("../Inventory/Inventory")
local PlayerFlags = require("../Config/PlayerFlags")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Restoration = require("../Restoration/Restoration")

export type StateSnapshot = {
    inventory: Inventory.Items,
    questItems: QuestItemSet.QuestItemSet,
    restoration: Restoration.RestorationState,
    capacity: number,
    gauntletTier: number,
    xp: number,
    flags: PlayerFlags.Flags,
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
    -- Server -> client: the player reached a new level (level: number).
    LevelUp = "LevelUp",
    -- Client -> server: the client is ready to receive state. No arguments.
    ClientReady = "ClientReady",
    -- Client -> server: craft one batch of a recipe (recipeId: string).
    CraftRequest = "CraftRequest",
    -- Client -> server: the player used the scanner. No arguments; the server uses their position.
    Scan = "Scan",
    -- Client -> server: the player has seen a one-time moment (flagId: string).
    -- Only flags in PlayerFlags.isClientSettable are accepted.
    MarkSeen = "MarkSeen",
    -- Client -> server: the player struck with the gauntlet. No arguments; the server
    -- picks the target from the player's own position and facing.
    Strike = "Strike",
}

return table.freeze(Remotes)
