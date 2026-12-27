--!strict

--[[
    The Two Sentinels' fight, the second boss of the dungeon (docs 20-Dungeon.md): one with a
    glaive, one with a shield, cast together. The boss brain (Combat/BossBrain) picks from these
    numbers for each of them, the server (Boss/Brute) moves them and lands their blows, and client
    GlaiveShapes and ShieldShapes are how they look doing it.

    They take turns: while one is in the middle of an attack, the other one goes round you and
    waits. But a rush with the shield can be answered by a leap with the glaive. The shield takes most of
    what comes from the front, until a charged blow knocks it aside. Once one of them has fallen
    the other is quicker.
    Damage is for the first floor; the dungeon makes it more further down.
    Provisional until playtests.
]]

local Bosses = require("./Bosses")
local BruteFight = require("../Combat/BruteFight")

type Step = BruteFight.Step

-- `lunge` is how far it goes while it hits.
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

-- The one that is left does everything in this share of its time.
local ALONE_PACE = 0.86

local function brain(attacks: { Bosses.Attack }, orbit: number): Bosses.BrainDefinition
    return table.freeze({
        phases = table.freeze({
            table.freeze({
                from = 1,
                attacks = table.freeze(attacks),
                walkSpeed = 12,
                burstSpeed = 19,
                orbit = orbit,
                accel = 45,
                gapMin = 0.4,
                gapMax = 1,
                evadeChance = 0,
                guard = 1,
                hurry = table.freeze({ below = 0.35, share = 0.6 }),
            }),
        }),
        awakenSeconds = 2.2,
        phaseChangeSeconds = 0,
        pleaAt = nil :: number?,
        pleaSeconds = 0,
    }) :: Bosses.BrainDefinition
end

-- The glaive all the way across, back again, and straight at you.
local CUTS = attack({
    id = "Cuts",
    kind = "Warden",
    minRange = 0,
    maxRange = 21,
    cooldown = 3,
    weight = 3,
    steps = {
        step(0.8, 0.32, 24, 13, 220, 7),
        step(0.5, 0.32, 24, 13, 220, 6),
        step(0.62, 0.22, 30, 16, 1.6, 10),
    },
    recover = 1.4,
    knockback = 40,
    returnAfter = 0,
})

-- From far off, a long step and all of the glaive.
local LUNGE = attack({
    id = "Lunge",
    kind = "Warden",
    minRange = 15,
    maxRange = 44,
    cooldown = 5,
    weight = 2.6,
    steps = { step(0.9, 0.3, 32, 16, 1.6, 30) },
    recover = 1.3,
    knockback = 44,
    returnAfter = 0,
})

-- Up, and the glaive into the floor where you stood.
local DROP = attack({
    id = "Drop",
    kind = "Warden",
    minRange = 8,
    maxRange = 70,
    cooldown = 9,
    weight = 2,
    steps = { step(0.8, 0.9, 38, 12, 360, 0) },
    recover = 1.6,
    knockback = 50,
    returnAfter = 0,
})

-- Twice round over the floor. Jump, or be further off than the glaive is long.
local WHEEL = attack({
    id = "Wheel",
    kind = "Warden",
    minRange = 0,
    maxRange = 16,
    cooldown = 12,
    weight = 3.4,
    steps = { step(0.95, 0.95, 28, 13.5, 360, 8) },
    recover = 1.8,
    knockback = 50,
    returnAfter = 0,
    below = 0.6,
})

-- The face of the shield across you with the back of its arm, and straight into you.
local BASH = attack({
    id = "Bash",
    kind = "Warden",
    minRange = 0,
    maxRange = 17,
    cooldown = 3.5,
    weight = 3,
    steps = { step(0.75, 0.32, 22, 9.5, 200, 7), step(0.55, 0.24, 24, 8, 3, 11) },
    recover = 1.3,
    knockback = 62,
    returnAfter = 0,
})

-- Behind the shield, straight at you.
local RUSH = attack({
    id = "Rush",
    kind = "Warden",
    minRange = 16,
    maxRange = 90,
    cooldown = 6,
    weight = 3,
    steps = { step(0.95, 0.85, 30, 6, 4, 52) },
    recover = 1.4,
    knockback = 64,
    returnAfter = 0,
})

-- Up over its head, and the rim into the floor.
local PLANT = attack({
    id = "Plant",
    kind = "Warden",
    minRange = 0,
    maxRange = 26,
    cooldown = 7,
    weight = 2.4,
    steps = { step(1, 0.32, 36, 14, 360, 6) },
    recover = 1.7,
    knockback = 54,
    returnAfter = 0,
})

local CUTS_STEPS: { Step } = {
    { kind = "Sweep", from = 116, to = -104 },
    { kind = "Sweep", from = -116, to = 104 },
    { kind = "Thrust" },
}

local glaive: BruteFight.Fight = {
    kind = "SentinelGlaive",
    scale = 2,
    tall = 10,
    wide = 4,
    damage = 28,
    steps = {
        Cuts = CUTS_STEPS,
        Lunge = { { kind = "Thrust" } },
        Drop = { { kind = "Leap" } },
        Wheel = { { kind = "Sweep", from = 150, to = -570 } },
    } :: { [string]: { Step } },
    brain = brain({ CUTS, LUNGE, DROP, WHEEL }, 15),
    call = nil,
    -- (While you are still getting out of the way of the shield.)
    answers = { Rush = "Drop" } :: { [string]: string },
    alonePace = ALONE_PACE,
    stops = 9,
    strides = true,
    turns = 4,
    turnsBack = 6,
    turnsLate = 0.5,
    high = 17,
    stays = 3.4,
}

local shield: BruteFight.Fight = {
    kind = "SentinelShield",
    scale = 2,
    tall = 9.4,
    wide = 5,
    damage = 28,
    steps = {
        Bash = { { kind = "Sweep", from = 96, to = -112 }, { kind = "Thrust" } },
        Rush = { { kind = "Slide" } },
        Plant = { { kind = "Slam", ahead = 5, side = 0 } },
    } :: { [string]: { Step } },
    brain = brain({ BASH, RUSH, PLANT }, 11),
    call = nil,
    answers = { Cuts = "Plant" } :: { [string]: string },
    alonePace = ALONE_PACE,
    stops = 5.5,
    strides = true,
    turns = 3,
    turnsBack = 5,
    turnsLate = 0.4,
    high = 0,
    -- What is left of a blow on the shield, how far round it covers (degrees to each side), and
    -- how long it hangs aside after a charged blow.
    guards = table.freeze({ takes = 0.35, wide = 65, openFor = 3 }),
    stays = 3.4,
}

return table.freeze({
    Glaive = table.freeze(glaive),
    Shield = table.freeze(shield),
})
