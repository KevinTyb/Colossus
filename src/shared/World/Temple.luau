--!strict

--[[
    The Temple of the Restorers (M4, replacing the Sealed Archive): its level gates.
    Pure: tested in Lune.

    Kevin's call (21 Dec 2026): the temple's bronze doors open at level 7, and the
    Warden's Vault inside it unlocks at level 8, with an ominous notice. These are level
    gates on purpose (the GDD otherwise gates places by equipment).
]]

local Progression = require("../Progression/Progression")

local Temple = {
    DoorLevel = 7,
    VaultLevel = 8,
    VaultNotice = "Something ominous has been unlocked...",
    VaultHint = "Deep in the Temple of the Restorers, the chains on the Vault door have fallen.",
}

function Temple.doorsOpen(xp: number): boolean
    return Progression.levelForXp(xp) >= Temple.DoorLevel
end

function Temple.vaultOpen(xp: number): boolean
    return Progression.levelForXp(xp) >= Temple.VaultLevel
end

return table.freeze(Temple)
