--!strict

--[[
    The Scrap King's fight, the first boss of the dungeon (docs 20-Dungeon.md): his numbers and
    attacks. The boss brain (Combat/BossBrain) picks from them, the server (Boss/Brute) moves him
    and lands his blows, and client KingShapes is how he looks doing it.

    He has no legs. He pulls himself along on two huge fists and drags a robe of scrap behind him,
    in which small Scavengers sleep. Everything he does is slow to begin and hard to stop: walk
    round the sweeps, step off the marks, and hit him while he picks himself up.
    Damage is for the first floor; the dungeon makes it more further down.
    Provisional until playtests.
]]

local Bosses = require("./Bosses")
local BruteFight = require("../Combat/BruteFight")

type Step = BruteFight.Step

-- `lunge` is how far he goes while it hits.
local function step(
    tell: number,
    active: number,
    damage: number,
    reach: number,
    width: number,
    lunge: number
): Bosses.AttackStep
    return table.freeze({
        tell = tell,
        active = active,
        damage = damage,
        reach = reach,
        width = width,
        lunge = lunge,
        charged = false,
    })
end

local function attack(definition: Bosses.Attack): Bosses.Attack
    table.freeze(definition.steps)
    return table.freeze(definition)
end

-- One fist over the floor from his right to his left, and the other one back.
local SWEEP = attack({
    id = "Sweep",
    kind = "Warden",
    minRange = 0,
    maxRange = 19,
    cooldown = 2.5,
    weight = 3,
    steps = { step(0.85, 0.38, 24, 10, 210, 9), step(0.6, 0.38, 24, 10, 210, 9) },
    recover = 1.2,
    knockback = 46,
    returnAfter = 0,
})

-- Both fists up over his head, and down.
local POUND = attack({
    id = "Pound",
    kind = "Warden",
    minRange = 0,
    maxRange = 24,
    cooldown = 5,
    weight = 2.4,
    steps = { step(1.05, 0.3, 38, 12, 360, 6) },
    recover = 1.7,
    knockback = 52,
    returnAfter = 0,
})

-- He digs his fists in and throws himself at you, flat over the floor.
local SLIDE = attack({
    id = "Slide",
    kind = "Warden",
    minRange = 20,
    maxRange = 95,
    cooldown = 5,
    weight = 3,
    steps = { step(1, 0.95, 32, 6, 5, 64) },
    recover = 1.5,
    knockback = 60,
    returnAfter = 0,
})

-- Once he is hurt he turns round and comes back straight away.
local SLIDE_BACK = attack({
    id = "SlideBack",
    kind = "Warden",
    minRange = 16,
    maxRange = 95,
    cooldown = 13,
    weight = 3,
    steps = { step(0.95, 0.9, 32, 6, 5, 60), step(1.1, 0.9, 32, 6, 5, 60) },
    recover = 2,
    knockback = 60,
    returnAfter = 0,
    below = 0.65,
})

-- Off the floor on his arms alone, and all of him down on you.
local THROW = attack({
    id = "Throw",
    kind = "Warden",
    minRange = 12,
    maxRange = 70,
    cooldown = 9,
    weight = 2.2,
    steps = { step(0.95, 1.05, 40, 18, 360, 0) },
    recover = 1.9,
    knockback = 60,
    returnAfter = 0,
})

-- Fist after fist after you, and both of them at the end.
local HAMMER = attack({
    id = "Hammer",
    kind = "Warden",
    minRange = 0,
    maxRange = 30,
    cooldown = 14,
    weight = 4,
    steps = {
        step(0.75, 0.24, 20, 7.5, 360, 6),
        step(0.42, 0.24, 20, 7.5, 360, 6),
        step(0.42, 0.24, 20, 7.5, 360, 6),
        step(0.42, 0.24, 20, 7.5, 360, 6),
        step(0.8, 0.3, 38, 12, 360, 6),
    },
    recover = 2.4,
    knockback = 34,
    returnAfter = 0,
    below = 0.55,
})

-- He beats on the floor, and what sleeps in his robe wakes up.
local CALL = attack({
    id = "Call",
    kind = "Warden",
    minRange = 0,
    maxRange = 400,
    cooldown = 0,
    weight = 0,
    steps = { step(0.7, 0.9, 0, 0, 0, 0) },
    recover = 0.9,
    knockback = 0,
    returnAfter = 0,
})

local RIGHT_SWEEP: Step = { kind = "Sweep", from = 112, to = -96 }
local LEFT_SWEEP: Step = { kind = "Sweep", from = -112, to = 96 }
local BOTH_DOWN: Step = { kind = "Slam", ahead = 8.4, side = 0 }
local RIGHT_DOWN: Step = { kind = "Slam", ahead = 8.2, side = 2.4 }
local LEFT_DOWN: Step = { kind = "Slam", ahead = 8.2, side = -2.4 }
local SLIDES: Step = { kind = "Slide" }

local fight: BruteFight.Fight = {
    kind = "ScrapKing",
    scale = 3.2,
    tall = 10.5,
    wide = 6,
    damage = 24,
    steps = {
        Sweep = { RIGHT_SWEEP, LEFT_SWEEP },
        Pound = { BOTH_DOWN },
        Slide = { SLIDES },
        SlideBack = { SLIDES, SLIDES },
        Throw = { { kind = "Leap" } },
        Hammer = { RIGHT_DOWN, LEFT_DOWN, RIGHT_DOWN, LEFT_DOWN, BOTH_DOWN },
        Call = { { kind = "Call" } },
    } :: { [string]: { Step } },
    brain = table.freeze({
        phases = table.freeze({
            table.freeze({
                from = 1,
                attacks = table.freeze({ SWEEP, POUND, SLIDE, SLIDE_BACK, THROW, HAMMER }),
                walkSpeed = 13,
                burstSpeed = 18,
                orbit = 10,
                accel = 40,
                gapMin = 0.5,
                gapMax = 1.2,
                evadeChance = 0,
                guard = 1,
                hurry = table.freeze({ below = 0.35, share = 0.6 }),
            }),
        }),
        -- He lifts his head and looks at you for so long before he comes.
        awakenSeconds = 2.4,
        phaseChangeSeconds = 0,
        pleaAt = nil :: number?,
        pleaSeconds = 0,
    }) :: Bosses.BrainDefinition,
    call = CALL,
    stops = 6.5,
    turns = 2.6,
    turnsBack = 5,
    turnsLate = 0.35,
    high = 20,
    stays = 3.4,
}

return table.freeze(fight)
