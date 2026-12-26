--!strict

--[[
    What the Guardian gives once a day after his awakening (rules: Restoration/GuardianGift),
    and what is said while he does. A light falls from his Core into the bowl at his feet.

    The gifts come round in this order. They are a hand up, not a living: about what one
    expedition pays in materials. Every SpecialEvery-th gift, however long that takes, holds a
    piece of Ancient Alloy as well.
]]

local Items = require("./Items")

export type Contents = { [Items.ItemId]: number }

local function contents(items: Contents): Contents
    return table.freeze(items)
end

local rounds: { Contents } = {
    contents({ Iron = 15, MechanicalScrap = 8 }),
    contents({ Copper = 15, EnergyCrystal = 4 }),
    contents({ Iron = 10, Copper = 10, MechanicalScrap = 6 }),
    contents({ EnergyCrystal = 6, MechanicalScrap = 10 }),
}
table.freeze(rounds)

-- The first is said with the very first gift, and the rest in turn after it.
local lines: { string } = {
    "The Restorers left this bowl at his feet. It has been dry for longer than the road is old.",
    "What the water brought him, he held on to. He was waiting for someone to give it to.",
    "He has no words. He has this.",
    "Once there was a line of people here, every morning. Now there is you.",
    "He looks at you for a while, as if to be sure you are the same one.",
    "A heart that rests too long forgets how to give. His is remembering.",
    "He kept the valley's light, and asked for nothing. He still asks for nothing.",
    "He gives it quietly, and looks north again.",
}
table.freeze(lines)

local GuardianGifts = {
    Rounds = rounds,
    Lines = lines,
    SpecialEvery = 7,
    Special = contents({ AncientAlloy = 1 }),
    SpecialLine = "This piece he kept back. It is as old as he is.",
    -- How near the bowl you stand to take it (studs).
    Reach = 9,
}

return table.freeze(GuardianGifts)
