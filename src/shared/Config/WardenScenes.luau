--!strict

--[[
    The Warden's cutscenes (M4, docs 15-Warden.md): their length, the moments that
    matter (seconds in) and the lines. Kevin's scene and his words (25 Dec 2026): we
    walk in slowly, looking around, while a voice asks the first question; the camera
    goes to the open space; the Warden slams down out of the sky onto one knee with his
    head bowed, lifts it slowly, and asks the second, his eyes piercing us.
]]

local Bosses = require("./Bosses")

local INTRO: Bosses.Scene = {
    seconds = 26.5,
    marks = table.freeze({
        -- The camera leaves the player for the empty field.
        glide = 9.4,
        -- They stop walking.
        stop = 9.8,
        -- A point of light, high up, falling; then he lands.
        fall = 12.6,
        slam = 13.6,
        -- In front of him as the dust thins, and his head lifts.
        close = 15,
        lift = 17.6,
        -- The fingers folded over his face open, no two at once.
        fingers = 20.3,
        -- His eyes open and the camera is pulled into them, then out as he stands.
        eyes = 21.4,
        rise = 23.4,
    }),
    lines = table.freeze({
        table.freeze({
            at = 4,
            text = "So is it death [0.6] that you seek?",
            speaker = "Warden",
            seconds = 5,
        }),
        table.freeze({
            at = 17.8,
            text = "Or is it justice [0.6] you seek?",
            speaker = "Warden",
            seconds = 4.6,
        }),
    }),
}
table.freeze(INTRO)

-- Going through the Vault door: the screen fades to black, stays black while the door
-- shuts behind you, then the field comes up out of the dark as the scene begins.
local FADE = table.freeze({ out = 1.4, hold = 1.5, back = 2 })

return table.freeze({ intro = INTRO, fade = FADE })
