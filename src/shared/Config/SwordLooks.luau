--!strict

--[[
    The looks a player's sword can have. "Own" is the blade that grows with them: the Restorer's
    Blade, the Empowered Blade, and the awakened one (server SwordMesh). Any other look is a
    whole sword of its own, worn instead of it. A look changes nothing about the fight, and the
    gems and the aura still show how far the player has come.

    Which one they have chosen is saved (PlayerData/Wearing). Whether they may is always worked
    out from the save. Pure: tested in Lune.
]]

local PlayerFlags = require("./PlayerFlags")

export type LookId = "Own" | "Echo"

export type Look = {
    id: LookId,
    name: string,
    line: string,
    -- Needed to wear it. Nil for everybody's own.
    flag: PlayerFlags.FlagId?,
    -- Its model in ServerStorage.Art and what its pieces' names start with. Nil for their own,
    -- which has one for each tier.
    art: { model: string, prefix: string }?,
    -- Colours as hex, where they aren't the usual ones: the aura, the seams and gems, and the
    -- second strand of the aura once the blade has awakened.
    aura: string?,
    glow: string?,
    second: string?,
    -- Whether it hangs flat against the back (a wide guard would cut into it edgeways).
    flat: boolean?,
}

local looks: { Look } = {
    table.freeze({
        id = "Own" :: LookId,
        name = "Your own blade",
        line = "It has grown with you.",
    }),
    table.freeze({
        id = "Echo" :: LookId,
        name = "The folded wings",
        line = "Brass and mended crystal, and an owl that keeps one eye open.",
        flag = "EchoAwake" :: PlayerFlags.FlagId,
        art = table.freeze({ model = "Sword_Echo", prefix = "SWE" }),
        aura = "#7CF5DC",
        glow = "#7CF5DC",
        second = "#FFC75E",
        flat = true,
    }),
}
table.freeze(looks)

local byId: { [string]: Look } = {}
for _, look in looks do
    byId[look.id] = look
end
table.freeze(byId)

local SwordLooks = {}

SwordLooks.all = looks

function SwordLooks.isLookId(value: unknown): boolean
    return type(value) == "string" and byId[value] ~= nil
end

function SwordLooks.isEarned(id: LookId, flags: PlayerFlags.Flags): boolean
    local look = byId[id]
    if look == nil then
        return false
    end
    local flag: PlayerFlags.FlagId? = look.flag
    return flag == nil or flags[flag] == true
end

-- The look they wear: the one they chose, if it is theirs to wear, or their own blade.
function SwordLooks.worn(choice: LookId?, flags: PlayerFlags.Flags): Look
    if choice ~= nil and SwordLooks.isEarned(choice, flags) then
        return byId[choice]
    end
    return byId.Own
end

return table.freeze(SwordLooks)
