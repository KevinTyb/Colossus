--!strict

--[[
    The Warden's fight, phase 2 (M4, docs 16-Warden-Fight.md): the Torn Heaven. His
    numbers and attacks, like Config/WardenFight has for phase 1. The boss brain
    (Combat/BossBrain) picks from them, the server (Services/WardenFightService with
    Boss/WardenStormBlows) moves him and lands his hits, and Config/WardenStormMoves is
    how he looks doing it.

    He fights like a god: wings, a greatsword in each hand, up into the clouds and through
    the lightning. But fair: he always comes back down, nothing lands without its warning,
    and after every attack he is open. Provisional until playtests.
]]

local Bosses = require("./Bosses")

-- How the server lands each kind:
--   Reap     one sword (`arm`) swept across in front of him
--   Scissor  both swept outwards at once, from crossed
--   Cross    both brought down, crossing: straight ahead, and heavy
--   Rise     up into the clouds, out of sight
--   Fall     down on the mark (`reach` is how far round it), and a wave from there
--   Gale     one beat of his wings: everyone is thrown back, and blades of wind fly out
--            along `count` ways (`reach` is how far, `width` how close to one counts)
--   Judge    he hangs in the air and calls down `count` bolts, one every `tick`; each
--            glows on the floor for `delay` first (`width` is how far round it hits)
--   Slam     a pair of his free hands comes down, and a wave runs out along the floor
--   Press    his weight on everyone within `reach`: they can't move for PressSeconds
export type Kind = "Reap" | "Scissor" | "Cross" | "Rise" | "Fall" | "Gale" | "Judge" | "Slam" | "Press"

export type Step = {
    kind: Kind,
    -- Reap: the sword that cuts. Slam: which pair of free hands, 2 or 3.
    arm: ("R" | "L")?,
    pair: number?,
    -- Before this one he is gone, and comes back out of a bolt of lightning (Blink).
    blink: boolean?,
}

-- How something moves from one place to another: gathering speed and slowing, going up
-- like a shot, falling, or coming to rest.
export type Ease = "Smooth" | "Launch" | "Fall" | "Settle"

local function step(tell: number, active: number, damage: number, reach: number, width: number): Bosses.AttackStep
    return table.freeze({
        tell = tell,
        active = active,
        damage = damage,
        reach = reach,
        width = width,
        lunge = 0,
        charged = false,
    })
end

local function attack(definition: Bosses.Attack): Bosses.Attack
    table.freeze(definition.steps)
    return table.freeze(definition)
end

local WardenStorm = {}

-- A second full bar; each extra player adds the same share as in phase 1.
WardenStorm.Health = 7500

local steps: { [string]: { Step } } = {
    TwinReaping = {
        { kind = "Reap", arm = "R" },
        { kind = "Reap", arm = "L" },
        { kind = "Scissor" },
        { kind = "Cross" },
    },
    FallingStar = { { kind = "Rise" }, { kind = "Fall" } },
    WingGale = { { kind = "Gale" } },
    Lightning = {
        { kind = "Reap", arm = "R", blink = true },
        { kind = "Reap", arm = "L", blink = true },
        { kind = "Cross", blink = true },
    },
    Judgement = { { kind = "Judge" } },
    Hands = { { kind = "Slam", pair = 2 }, { kind = "Slam", pair = 3 }, { kind = "Slam", pair = 2 } },
    Kneel = { { kind = "Press" }, { kind = "Cross" } },
}
WardenStorm.steps = steps

local TWIN_REAPING = attack({
    id = "TwinReaping",
    kind = "Warden",
    minRange = 0,
    maxRange = 34,
    cooldown = 4,
    weight = 3,
    -- The third holds its breath, and the last one comes straight down.
    steps = {
        step(0.9, 0.34, 26, 32, 210),
        step(0.6, 0.34, 26, 32, 210),
        step(0.85, 0.34, 28, 32, 230),
        step(0.95, 0.3, 42, 30, 64),
    },
    recover = 1.8,
    knockback = 48,
    returnAfter = 0,
})

local FALLING_STAR = attack({
    id = "FallingStar",
    kind = "Warden",
    minRange = 0,
    maxRange = 140,
    cooldown = 14,
    weight = 2.2,
    steps = { step(0.75, 0.75, 0, 0, 0), step(1.75, 0.34, 44, 14, 0) },
    -- Stuck in the stone: the best opening he gives.
    recover = 2.3,
    knockback = 62,
    returnAfter = 0,
})

local WING_GALE = attack({
    id = "WingGale",
    kind = "Warden",
    minRange = 6,
    maxRange = 80,
    cooldown = 9,
    weight = 2.2,
    steps = { step(1.15, 0.75, 22, 95, 3.2) },
    recover = 1.5,
    knockback = 40,
    returnAfter = 0,
    count = 5,
    speed = 62,
})

local LIGHTNING = attack({
    id = "Lightning",
    kind = "Warden",
    minRange = 0,
    maxRange = 140,
    cooldown = 13,
    weight = 2.4,
    steps = { step(1.2, 0.32, 24, 32, 200), step(1.1, 0.32, 24, 32, 200), step(1.25, 0.3, 40, 30, 64) },
    recover = 2,
    knockback = 46,
    returnAfter = 0,
    below = 0.75,
})

local JUDGEMENT = attack({
    id = "Judgement",
    kind = "Warden",
    minRange = 0,
    maxRange = 140,
    cooldown = 20,
    weight = 2,
    steps = { step(1.1, 7, 26, 0, 6.5) },
    recover = 2.4,
    knockback = 30,
    returnAfter = 0,
    count = 12,
    tick = 0.48,
    delay = 1,
    below = 0.75,
})

local HANDS = attack({
    id = "Hands",
    kind = "Warden",
    minRange = 0,
    maxRange = 50,
    cooldown = 11,
    weight = 2.2,
    steps = { step(1.05, 0.26, 24, 78, 0), step(0.62, 0.26, 24, 78, 0), step(0.62, 0.26, 24, 78, 0) },
    recover = 1.7,
    knockback = 44,
    returnAfter = 0,
    speed = 44,
    below = 0.5,
})

local KNEEL = attack({
    id = "Kneel",
    kind = "Warden",
    minRange = 0,
    maxRange = 44,
    cooldown = 17,
    weight = 1.8,
    steps = { step(1.05, 0.3, 0, 60, 0), step(0.95, 0.3, 40, 30, 64) },
    recover = 2,
    knockback = 50,
    returnAfter = 0,
    below = 0.5,
})

-- He opens with this, straight out of the air his change leaves him in.
WardenStorm.Opening = FALLING_STAR

WardenStorm.brain = table.freeze({
    phases = table.freeze({
        table.freeze({
            from = 1,
            attacks = table.freeze({
                TWIN_REAPING,
                FALLING_STAR,
                WING_GALE,
                LIGHTNING,
                JUDGEMENT,
                HANDS,
                KNEEL,
            }),
            walkSpeed = 13,
            burstSpeed = 30,
            orbit = 24,
            accel = 30,
            gapMin = 0.5,
            gapMax = 1.2,
            evadeChance = 0,
            guard = 1,
            -- The end of it: he hardly stops.
            hurry = table.freeze({ below = 0.25, share = 0.45 }),
        }),
    }),
    awakenSeconds = 0,
    phaseChangeSeconds = 0,
    pleaAt = nil :: number?,
    pleaSeconds = 0,
}) :: Bosses.BrainDefinition

-- How far into its blow (0 to 1) each kind that lands all at once does so.
WardenStorm.lands = table.freeze({ Cross = 0.72, Slam = 0.75, Press = 0.4, Gale = 0.3 }) :: { [Kind]: number }

-- How high he goes (studs over the stone): out of sight, for the gale, and to judge.
WardenStorm.CloudHeight = 190
WardenStorm.GaleHeight, WardenStorm.JudgeHeight = 7, 24
-- How far back he goes for the gale, as his wings lift.
WardenStorm.GaleBack = 16
-- How far apart the blades of wind are (degrees), and how far off the gust reaches.
WardenStorm.GaleSpread = 26
WardenStorm.GustReach = 60

-- The falling star's mark follows you, then stops this long before he lands. The wave
-- he lands with: how fast it runs out, how far, and what it does.
WardenStorm.MarkStops = 0.85
WardenStorm.wave = table.freeze({ speed = 46, reach = 80, damage = 24 })
-- A wave passes under anyone whose middle is this far off the stone.
WardenStorm.WaveClears = 6

-- Through the lightning: gone by `gone` seconds into the tell, the bolt that brings him
-- strikes at `back`, `away` studs from you, and it is there to see in between.
WardenStorm.blink = table.freeze({ gone = 0.22, back = 0.74, away = 15 })

-- How long his weight holds you down: it lets go just before his swords land.
WardenStorm.PressSeconds = 1
-- How close he stops when he comes at you with his swords.
WardenStorm.Close = 14

-- Where between 0 and 1 something is, `k` of the way through its time.
function WardenStorm.along(ease: string, k: number): number
    local x = math.clamp(k, 0, 1)
    if ease == "Launch" then
        return x ^ 2.4
    elseif ease == "Fall" then
        return x ^ 1.7
    elseif ease == "Settle" then
        return 1 - (1 - x) ^ 2.2
    end
    return x * x * (3 - 2 * x)
end

-- How far a ring or a blade that began `since` seconds ago has gone.
function WardenStorm.front(speed: number, since: number): number
    return math.max(0, since) * speed
end

-- His health in phase 2 for a fight with this many players in it.
function WardenStorm.healthFor(players: number, perExtra: number): number
    return math.round(WardenStorm.Health * (1 + perExtra * math.max(0, players - 1)))
end

return table.freeze(WardenStorm)
