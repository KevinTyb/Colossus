--!strict

--[[
    The Temple of the Restorers (M4, replacing the Sealed Archive): its level gates.
    Pure: tested in Lune.

    Kevin's call (21 Dec 2026): the temple's bronze doors open at level 7, and the
    Warden's Vault inside it unlocks at level 8, with an ominous notice. These are level
    gates on purpose (the GDD otherwise gates places by equipment).
]]

local Progression = require("../Progression/Progression")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Restoration = require("../Restoration/Restoration")

local Temple = {
    DoorLevel = 7,
    VaultLevel = 8,
    VaultNotice = "Something ominous has been unlocked...",
    UndercroftHint = "A bronze door in the great hall's east aisle has unsealed.",
    VaultHint = "Deep in the Temple of the Restorers, the chains on the Vault door have fallen.",
}

function Temple.doorsOpen(xp: number): boolean
    return Progression.levelForXp(xp) >= Temple.DoorLevel
end

function Temple.vaultOpen(xp: number): boolean
    return Progression.levelForXp(xp) >= Temple.VaultLevel
end

--[[
    The Undercroft (the Gate Lion's arena, under the temple) opens to a player who has
    taken the Control Blueprint from the study, or already fitted it to the Guardian.
    So the order is: nodes, blueprint, Gate Lion, Guardian Core.
]]
function Temple.undercroftOpen(
    questItems: QuestItemSet.QuestItemSet,
    restoration: Restoration.RestorationState
): boolean
    return QuestItemSet.has(questItems, "ControlBlueprint")
        or Restoration.isRestored(restoration, "Guardian", "ControlSystem")
end

return table.freeze(Temple)
