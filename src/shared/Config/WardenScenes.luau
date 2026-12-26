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
            seconds = 5.2,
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

-- His first bar is empty, and he doesn't kneel: he makes you do it (Kevin, 25 Dec 2026).
-- He catches your blade between two fingers, throws you back and presses you onto your
-- knee; then he turns his back on you and walks up into the air, where the chains of the
-- hand tear him open. "Mephisto" starts almost silent and swells as the whole arena is
-- shown for the first time.
local CHANGE: Bosses.Scene = {
    seconds = 64,
    marks = table.freeze({
        -- Behind a black screen he and everyone in the fight are put in their places; the
        -- black lifts on your blade, already caught.
        set = 0.45,
        seen = 0.9,
        -- Thrown back; the weight comes down on you.
        flick = 6.5,
        press = 7.6,
        -- He turns away, goes up as if there were stairs, and stands in the air. Nothing
        -- happens, and nothing can be heard but your heart.
        turn = 12.5,
        climb = 14,
        aloft = 19.6,
        -- The chains come out of the dark, one after another, and take hold.
        chains = 21,
        hooked = 22.4,
        -- They pull. The first of his wings tears out of his back, then the others; and
        -- when the last is out they all open at once.
        tear = 27.4,
        spread = 33,
        -- He turns to face you, slowly. His own fingers dig into his hood and rip it open:
        -- there is nothing in there. Then its eyes open.
        face = 35.2,
        hood = 38.6,
        ripped = 42.8,
        eyes = 45.2,
        -- The scythe comes apart in his hands, and black glass grows out of its halves.
        split = 48.4,
        grown = 51,
        -- One finger of the hand after another shows behind him, all the way round.
        wake = 51.6,
        -- All of it at once, and the music with it.
        reveal = 56.2,
        -- The storm sinks back and the fight goes on.
        dive = 62.4,
    }),
    lines = table.freeze({
        table.freeze({
            at = 1.7,
            text = "Is that all... [0.8] a light can do?",
            speaker = "Warden",
            seconds = 4.7,
        }),
        table.freeze({
            at = 8.1,
            text = "I told you... [1] to kneel.",
            speaker = "Warden",
            seconds = 4.2,
        }),
        table.freeze({
            at = 51,
            text = "Behold! [1.6] My nightmare!",
            speaker = "Warden",
            seconds = 4.8,
        }),
    }),
}
table.freeze(CHANGE)

-- His second bar is empty (Kevin, 25 and 26 Dec 2026). His swords burst and he lands on his
-- feet: he doesn't kneel now either. His wings fall off him, and the chains he once called
-- take hold of him by themselves. He holds his hand out to you and says nothing, while he
-- turns to stone from the feet up, as the giants once did. Then the chains pull the statue
-- apart, until only his head is left, in its hood, and it is morning. A small light leaves
-- it, and where it goes, stairs come out of it, up into the sky (World/HeavenStairs).
local FALL: Bosses.Scene = {
    seconds = 54,
    marks = table.freeze({
        -- As in his change: everyone is put in their places behind a blink of black.
        set = 0.45,
        seen = 0.9,
        -- His swords crack, and burst; he drops out of the air.
        burst = 2.3,
        land = 3,
        -- One wing feather after another, over this long.
        crumble = 7.6,
        crumbled = 10.2,
        -- The storm stops.
        still = 10.4,
        -- The chains, and the hand.
        chains = 11,
        hooked = 12.4,
        fingers = 13.2,
        -- He looks over his shoulder at it, turns back to you, and holds out his hand.
        look = 13.9,
        turn = 16,
        reach = 16.8,
        -- The stone, from his feet to the light in his hood, which goes out last.
        stone = 18,
        stoned = 25.6,
        -- Nothing moves. Then the chains pull tight, and it cracks.
        strain = 27.2,
        -- They have his arms, his legs, and the rest of him. His head falls, and lies there.
        arms = 29,
        legs = 30.8,
        neck = 32.4,
        rests = 34.2,
        -- The hand shuts on what it has: black.
        close = 35.3,
        black = 35.7,
        -- The clouds open on the morning, and the light that was in him leaves.
        dawn = 36.9,
        light = 39.6,
        -- It goes to where he stood, and up, and the stairs grow under it, step by step.
        stairs = 44.4,
        risen = 51.6,
    }),
    lines = table.freeze({
        table.freeze({
            at = 4.1,
            text = "No. [1] I do not end.",
            speaker = "Warden",
            seconds = 3.6,
        }),
    }),
}
table.freeze(FALL)

-- Where the players are put for them: this far in front of him, side by side, this far apart.
-- And where it leaves him: hanging this high in the air, this far behind where he stood.
local PLACES = table.freeze({
    back = 19,
    apart = 8,
    aloft = table.freeze({ up = 20, back = 24 }),
    -- Where his head comes to lie, from his spot (he faces -Z).
    head = table.freeze({ x = 1.2, z = -6 }),
})

-- Going through the Vault door: the screen fades to black, stays black while the door
-- shuts behind you, then the field comes up out of the dark as the scene begins.
local FADE = table.freeze({ out = 1.4, hold = 1.5, back = 2 })

-- The cut into the phase change: as fast as a blink.
local CUT = table.freeze({ out = 0.25, back = 0.5 })

-- "Mephisto" (measured): silence, then it comes in, softly; it holds back, and at `lifts` it
-- rises to where it stays. It starts so that it lifts with the reveal, which is why his
-- eyes open where they do: with its first notes.
local SONG = table.freeze({ enters = 3, lifts = 14 })

return table.freeze({
    song = SONG,
    intro = INTRO,
    change = CHANGE,
    fall = FALL,
    places = PLACES,
    fade = FADE,
    cut = CUT,
})
