--!strict

--[[
    The Temple of the Restorers (M4, replacing the Sealed Archive): its level gates.
    Pure: tested in Lune.

    Kevin's call (21 Dec 2026): the temple's bronze doors open at level 7, and the
    Warden's Vault inside it unlocks at level 8, with an ominous notice. These are level
    gates on purpose (the GDD otherwise gates places by equipment). Since 23 Dec level 8
    opens the spiral stair up to the Vault chamber; the Vault door itself needs the Gate
    Lion beaten.
]]

local Progression = require("../Progression/Progression")
local PlayerFlags = require("../Config/PlayerFlags")

local Temple = {
    DoorLevel = 7,
    VaultLevel = 8,
    VaultNotice = "Something ominous has been unlocked...",
    VaultLockedNotice = "The Vault will not yield. Something below the temple still keeps its seal.",
    VaultEnterNotice = "The seal yields. Beyond the door, something vast stirs...",
    VaultHint = "At the back of the Temple of the Restorers, the chained stair door has fallen open.",
}

function Temple.doorsOpen(xp: number): boolean
    return Progression.levelForXp(xp) >= Temple.DoorLevel
end

function Temple.vaultOpen(xp: number): boolean
    return Progression.levelForXp(xp) >= Temple.VaultLevel
end

--[[
    The Warden's Vault door, at the top of the spiral stair (Kevin, 23 Dec): it stays
    shut until this player has beaten the Gate Lion below, and even then it waits for
    them to choose to go in.
]]
function Temple.vaultDoorOpens(flags: PlayerFlags.Flags): boolean
    local beaten: PlayerFlags.FlagId = "GateLionDefeated"
    return flags[beaten] == true
end

return table.freeze(Temple)
