--!strict

--[[
    What Echo gives whoever has woken it (GDD v2, "Abilities"), as it is told to the player: on
    a card once, and in the Journal. The rules are in Gathering/MaterialInsight,
    World/EchoSense, Config/Writings and Config/SwordLooks.
]]

export type Gift = { name: string, line: string }

local gifts: { Gift } = {
    table.freeze({
        name = "Ancient Resonance",
        line = "Echo feels what is still hidden. It hoots, and sends a small light that way. Follow it.",
    }),
    table.freeze({
        name = "Material Insight",
        line = "It knows where a seam is softest: for every ten you gather, one more.",
    }),
    table.freeze({
        name = "Lost Knowledge",
        line = "Somebody wrote in light on the ground of this valley. With Echo beside you, you can read it.",
    }),
    table.freeze({
        name = "The folded wings",
        line = "A sword of brass and mended crystal. Put it on, or your own, in your Journal, under Echo.",
    }),
}

local EchoGifts = {}

EchoGifts.all = table.freeze(gifts)

return table.freeze(EchoGifts)
