--!strict

--[[
    The Warden's cutscenes (M4, docs 15-Warden.md): their length, the moments that
    matter (seconds in) and the lines. Kevin's scene (25 Dec 2026) and the lines he
    picked for it: we walk in slowly, looking around, while a voice speaks; the camera
    goes to the open space; the clouds light up and the Warden comes down through them
    like a falling star, onto one knee, his head bowed; he lifts it slowly, his eyes
    piercing us, then stands over us and tells us to kneel.
]]

local Bosses = require("./Bosses")

local INTRO: Bosses.Scene = {
    seconds = 29.5,
    marks = table.freeze({
        -- The camera leaves the player for the empty field.
        glide = 9.4,
        -- Where it starts for somebody who has seen him arrive before: he is already there,
        -- on his knee, lifting his head.
        again = 20.2,
        -- They stop walking.
        stop = 9.8,
        -- The clouds light from inside; he breaks through them; he lands.
        kindle = 12,
        fall = 12.7,
        slam = 14.5,
        -- In front of him as the dust thins, and his head lifts.
        close = 15.9,
        lift = 18.5,
        -- The fingers folded over his face open, no two at once.
        fingers = 21.2,
        -- His eyes open and the camera is pulled into them, then out as he stands.
        eyes = 22.4,
        rise = 24.6,
    }),
    lines = table.freeze({
        table.freeze({
            at = 4,
            text = "Another light... [0.8] come to be put out.",
            speaker = "Warden",
            seconds = 5,
        }),
        table.freeze({
            at = 18.7,
            text = "I was the first. [0.8] I begged, as you will.",
            speaker = "Warden",
            seconds = 5.6,
        }),
        table.freeze({
            at = 26.8,
            text = "Kneel.",
            speaker = "Warden",
            seconds = 2.4,
        }),
    }),
}
table.freeze(INTRO)

-- Going through the Vault door: the screen fades to black, stays black while the door
-- shuts behind you, then the field comes up out of the dark as the scene begins.
local FADE = table.freeze({ out = 1.4, hold = 1.5, back = 2 })

return table.freeze({ intro = INTRO, fade = FADE })
