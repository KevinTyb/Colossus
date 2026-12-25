--!strict

--[[
    Bosses (M4): the Gate Lion in the Undercroft, whose defeat gives the Guardian Core.
    Design: docs 13-Gate-Lion.md (Kevin reviewed it on 23 Dec 2026). The shared boss
    brain (Combat/BossBrain) runs these numbers; the server (BossService) moves the
    boss and lands its hits. Provisional until playtests.

    An attack is one or more steps. Each step has a tell (the telegraph: dodge it now)
    and then an active time when it hits. The spear combo is three steps: two quick jabs
    and a charged one. After the last step the boss recovers, which is the player's
    opening.
]]

local QuestItems = require("./QuestItems")

export type BossId = "GateLion"

-- How the server lands a step:
--   Jab        a thrust in a narrow cone in front, lunging forward on the way
--   Bash       a short shove in a wide cone in front, with a knockback
--   Charge     a dash in a straight line; anyone it runs into is hit once, knocked back
--   Throw      the spear flies at the target, then flies back after `returnAfter`
--   Sweep      (phase 2) a wide arc of the mace in front, with a knockback
--   Smash      (phase 2) the mace brought down overhead: a narrow, heavy hit in front
--   Whirlwind  (phase 2) a spin that drifts towards the target, hitting every `tick`
--   EmberRain  (phase 2) embers fall round the room and burst into flame
--   LeapSlam   (phase 2) a leap to the target and a shockwave on landing
export type AttackKind =
    "Jab"
    | "Bash"
    | "Charge"
    | "Throw"
    | "Sweep"
    | "Smash"
    | "Whirlwind"
    | "EmberRain"
    | "LeapSlam"
    -- One of the Warden's: Config/WardenFight says what each step does.
    | "Warden"

export type AttackStep = {
    -- The telegraph before it hits.
    tell: number,
    -- How long the hit lasts (a lunge, a dash, a flight).
    active: number,
    damage: number,
    -- Jab, Bash, Sweep: how far in front it reaches. Charge: how far it dashes.
    -- Throw: the longest throw.
    reach: number,
    -- Jab, Bash, Sweep: half the cone's angle, in degrees. Charge, Throw: how close
    -- counts as being hit.
    width: number,
    -- Studs it moves forward while it hits (a lunge).
    lunge: number,
    -- It glows while it holds this tell: the hard one.
    charged: boolean,
}

export type Attack = {
    id: string,
    kind: AttackKind,
    -- Only chosen when the target is between these distances.
    minRange: number,
    maxRange: number,
    cooldown: number,
    -- How likely it is to be picked among the attacks in range.
    weight: number,
    steps: { AttackStep },
    -- The opening after the last step.
    recover: number,
    -- How hard a hit throws the player (studs a second), 0 for none.
    knockback: number,
    -- Throw: seconds the spear stays out before it flies back.
    returnAfter: number,
    -- Whirlwind: seconds between hits while it spins, and how fast it drifts after
    -- its prey (studs a second). Its `reach` is the spin's radius.
    tick: number?,
    speed: number?,
    -- EmberRain: how many embers fall, and how long each glows on the floor before it
    -- bursts. Its `width` is the radius of each burst.
    count: number?,
    delay: number?,
    -- Only used once this little of its health is left (nil: from the start).
    below: number?,
}

export type Phase = {
    -- The phase starts when health falls to this fraction of the maximum.
    from: number,
    attacks: { Attack },
    -- Its prowl between attacks: circling at `orbit` studs, darting in at `burstSpeed`.
    walkSpeed: number,
    burstSpeed: number,
    orbit: number,
    -- How quickly it speeds up, slows down and changes direction (studs a second, per
    -- second): high is sharp and sudden, low is smooth and flowing.
    accel: number,
    -- Seconds between one attack's end and the next one starting (random between).
    gapMin: number,
    gapMax: number,
    -- The chance it leaps aside after being hit while it prowls (not more often than
    -- every EvadeCooldown seconds).
    evadeChance: number,
    -- The share of damage that gets through from the front while it prowls (its
    -- shield takes the rest). 1 for no guard.
    guard: number,
    -- With this little of its health left, the gaps between its attacks shrink to
    -- `share` of what they were (nil: never).
    hurry: { below: number, share: number }?,
}

-- A line spoken in a cutscene, `at` seconds in.
-- A spoken line: when (seconds into its scene), the words (with any timed pauses in
-- square brackets, Config/Voices), who says it, how long it lasts, and how
-- ("Bellow" for a roar of words).
export type Line = { at: number, text: string, speaker: string, seconds: number, style: string? }

-- A cutscene's length, its lines, and the moments that matter (seconds in), which the
-- server and every screen share so they stay in step.
export type Scene = { seconds: number, lines: { Line }, marks: { [string]: number } }

-- What the boss brain needs to know of a boss.
export type BrainDefinition = {
    phases: { Phase },
    awakenSeconds: number,
    phaseChangeSeconds: number,
    pleaAt: number?,
    pleaSeconds: number,
}

export type BossDefinition = {
    id: BossId,
    displayName: string,
    -- The line under the name on the boss bar.
    title: string,
    level: number,
    health: number,
    -- Each extra player in the fight adds this fraction of the base health.
    healthPerExtraPlayer: number,
    xp: number,
    phases: { Phase },
    -- It rises from its kneel before the first attack (the intro cutscene).
    awakenSeconds: number,
    -- The phase change: it can't be hurt meanwhile, then heals a little.
    phaseChangeSeconds: number,
    phaseHeal: number,
    -- The plea: at this fraction it stops and begs, for this long.
    -- At this share of its health it stops and pleads (nil: it never does).
    pleaAt: number?,
    pleaSeconds: number,
    -- What he says in the plea.
    plea: Line,
    -- How long it lies beaten before it kneels again for anyone who hasn't beaten it.
    defeatSeconds: number,
    -- The cutscenes: meeting it, its phase change, and the two endings.
    intro: Scene,
    rage: Scene,
    -- Beaten, it kneels with its head bowed; then whoever beat it chooses. If nobody
    -- chooses within `choiceSeconds`, it stays kneeling as a statue.
    yielded: Scene,
    choiceSeconds: number,
    execute: Scene,
    spare: Scene,
    -- Everyone who hurt it gets this, and the flag that keeps it down for them.
    questItem: QuestItems.QuestItemId,
}

local function step(
    tell: number,
    active: number,
    damage: number,
    reach: number,
    width: number,
    lunge: number,
    charged: boolean
): AttackStep
    return table.freeze({
        tell = tell,
        active = active,
        damage = damage,
        reach = reach,
        width = width,
        lunge = lunge,
        charged = charged,
    })
end

local function attack(definition: Attack): Attack
    table.freeze(definition.steps)
    return table.freeze(definition)
end

-- Phase 1: the beast, with spear and shield.
local SPEAR_COMBO = attack({
    id = "SpearCombo",
    kind = "Jab",
    minRange = 0,
    maxRange = 15,
    cooldown = 5,
    weight = 3,
    steps = {
        step(0.35, 0.15, 14, 13, 24, 2, false),
        step(0.35, 0.15, 14, 13, 24, 2, false),
        -- The charged one: held longer, lunges further, hits hardest.
        step(0.9, 0.3, 32, 17, 18, 8, true),
    },
    recover = 1.4,
    knockback = 0,
    returnAfter = 0,
})

local SHIELD_CHARGE = attack({
    id = "ShieldCharge",
    kind = "Charge",
    minRange = 12,
    maxRange = 42,
    cooldown = 8,
    weight = 2,
    steps = { step(0.9, 0.6, 30, 30, 4.5, 0, false) },
    -- It skids and is dazed.
    recover = 1.5,
    knockback = 70,
    returnAfter = 0,
})

local SPEAR_THROW = attack({
    id = "SpearThrow",
    kind = "Throw",
    minRange = 18,
    maxRange = 70,
    cooldown = 11,
    weight = 1.5,
    steps = { step(1, 0.6, 20, 75, 3.5, 0, true) },
    -- Unarmed until the spear is back: the flight there, the wait, the flight back.
    recover = 2.9,
    knockback = 0,
    returnAfter = 1.5,
})

local SHIELD_BASH = attack({
    id = "ShieldBash",
    kind = "Bash",
    minRange = 0,
    maxRange = 7,
    cooldown = 3.5,
    weight = 4,
    steps = { step(0.3, 0.15, 14, 8, 50, 1, false) },
    recover = 0.6,
    knockback = 45,
    returnAfter = 0,
})

-- Phase 2: the burning mace, swung two-handed.
local MACE_SWEEP = attack({
    id = "MaceSweep",
    kind = "Sweep",
    minRange = 0,
    maxRange = 13,
    cooldown = 4,
    weight = 3,
    steps = {
        -- Across from his right, then back the other way.
        step(0.6, 0.25, 22, 14, 80, 2, false),
        step(0.45, 0.25, 22, 14, 80, 2, false),
    },
    recover = 1.1,
    knockback = 40,
    returnAfter = 0,
})

local MACE_SMASH = attack({
    id = "MaceSmash",
    kind = "Smash",
    minRange = 0,
    maxRange = 14,
    cooldown = 6,
    weight = 2,
    -- Raised high and held (it glows), then brought straight down.
    steps = { step(1, 0.25, 36, 15, 22, 3, true) },
    recover = 1.6,
    knockback = 55,
    returnAfter = 0,
})

local WHIRLWIND = attack({
    id = "Whirlwind",
    kind = "Whirlwind",
    minRange = 0,
    maxRange = 24,
    cooldown = 11,
    weight = 1.5,
    steps = { step(0.8, 2.6, 10, 11, 0, 0, false) },
    recover = 1.8,
    knockback = 35,
    returnAfter = 0,
    tick = 0.35,
    speed = 11,
})

local LEAP_SLAM = attack({
    id = "LeapSlam",
    kind = "LeapSlam",
    minRange = 14,
    maxRange = 50,
    cooldown = 9,
    weight = 2,
    -- `reach` is the longest leap, `width` the shockwave's radius.
    steps = { step(0.7, 0.9, 34, 50, 13, 0, false) },
    recover = 1.4,
    knockback = 60,
    returnAfter = 0,
})

local EMBER_RAIN = attack({
    id = "EmberRain",
    kind = "EmberRain",
    minRange = 0,
    maxRange = 70,
    cooldown = 16,
    weight = 1.2,
    steps = { step(1.1, 0.4, 20, 60, 6, 0, true) },
    recover = 1.5,
    knockback = 0,
    returnAfter = 0,
    count = 7,
    delay = 1.2,
})

local function scene(seconds: number, marks: { [string]: number }, lines: { Line }): Scene
    for _, line in lines do
        table.freeze(line)
    end
    return table.freeze({ seconds = seconds, marks = table.freeze(marks), lines = table.freeze(lines) })
end

--[[
    The Gate Lion's cutscenes. Each line is given time to be spoken in full at its
    voice's pace (Voices.spokenSeconds, checked by the tests) before the next line or
    the moment the fight starts.
]]
local INTRO = scene(24.7, { look = 1.5, rise = 8, turn = 9.8, faced = 13.2, roar = 22.4 }, {
    { at = 2.2, text = "Hm...? [1] What... [0.8] are you?", speaker = "Lion", seconds = 5.1 },
    {
        at = 13.6,
        text = "Those who tread the path of these ruins... [0.5] are destined to see their grave.",
        speaker = "Lion",
        seconds = 8.1,
    },
})
-- On one knee, gasping, until he bellows (no words, Kevin's call); then the flames, the
-- mace, his eyes, and the scream.
local RAGE = scene(15.1, { kneel = 0, bellow = 4.8, rise = 6.2, weapon = 9, eyes = 10.6, scream = 12.6 }, {})
local PLEA: Line = {
    at = 0,
    text = "Please... [0.6] take me out of my misery...",
    speaker = "Gatekeeper",
    seconds = 5,
}
table.freeze(PLEA)

local definitions: { [BossId]: BossDefinition } = {
    GateLion = table.freeze({
        id = "GateLion" :: BossId,
        displayName = "The Gate Lion",
        title = "Bound to the Warden",
        level = 8,
        health = 6000,
        healthPerExtraPlayer = 0.5,
        xp = 400,
        phases = table.freeze({
            -- The beast: sudden and sharp, darting in and out, the shield up.
            table.freeze({
                from = 1,
                attacks = table.freeze({ SPEAR_COMBO, SHIELD_CHARGE, SPEAR_THROW, SHIELD_BASH }),
                walkSpeed = 16,
                burstSpeed = 36,
                orbit = 13,
                accel = 85,
                gapMin = 0.4,
                gapMax = 1.2,
                evadeChance = 0.45,
                guard = 0.35,
            }),
            -- Almost a man again: smooth, sweeping, relentless. No shield now.
            table.freeze({
                from = 0.5,
                attacks = table.freeze({ MACE_SWEEP, MACE_SMASH, WHIRLWIND, LEAP_SLAM, EMBER_RAIN }),
                walkSpeed = 18,
                burstSpeed = 34,
                orbit = 11,
                accel = 55,
                gapMin = 0.3,
                gapMax = 0.9,
                evadeChance = 0.35,
                guard = 1,
            }),
        }),
        awakenSeconds = INTRO.seconds,
        phaseChangeSeconds = RAGE.seconds,
        phaseHeal = 0.05,
        -- No plea (Kevin's call, 24 Dec): he fights to the end.
        pleaAt = nil,
        pleaSeconds = 5.4,
        plea = PLEA,
        defeatSeconds = 10,
        intro = INTRO,
        rage = RAGE,
        yielded = scene(3, { prompt = 3 }, {
            { at = 1, text = "Do it.", speaker = "Gatekeeper", seconds = 1.4 },
        }),
        choiceSeconds = 60,
        -- No words: the stroke falls in silence.
        execute = scene(8.2, { raise = 2.1, swing = 3.3, strike = 3.55, banner = 5.9 }, {}),
        -- Spared, the Warden takes him: a rift opens behind him and the Warden's eyes open
        -- in the dark above it (presence), his hand comes up out of it, his chains lash
        -- out and drag the Lion down, and what is left burns away.
        spare = scene(29.3, { presence = 0.8, chains = 11, drag = 13.2, ash = 19.6, banner = 27.2 }, {
            { at = 1.8, text = "Mercy...?", speaker = "Warden", seconds = 1.7 },
            {
                at = 4.3,
                text = "How touching. [1] But he was never... [0.7] yours to spare.",
                speaker = "Warden",
                seconds = 7.6,
            },
            {
                at = 13.6,
                text = "Come, my beast. [0.9] Back... [0.6] into the dark.",
                speaker = "Warden",
                seconds = 6.5,
            },
            { at = 21, text = "You cannot defeat what cannot exist.", speaker = "Warden", seconds = 4.4 },
        }),
        questItem = "GuardianCore" :: QuestItems.QuestItemId,
    }),
}
table.freeze(definitions)

local Bosses = {}

Bosses.definitions = definitions

-- After an evade it won't evade again for this long; the leap aside lasts EvadeSeconds
-- at EvadeSpeed studs a second.
Bosses.EvadeCooldown = 2.2
Bosses.EvadeSpeed = 48
Bosses.EvadeSeconds = 0.32
-- Its guard covers hits from within this many degrees of the way it faces.
Bosses.GuardCone = 70

function Bosses.isBossId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: BossId] ~= nil
end

function Bosses.get(id: BossId): BossDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown boss: {id}`, 2)
    end
    return definition
end

-- Its health for a fight with this many players in it (at least one).
function Bosses.healthFor(definition: BossDefinition, players: number): number
    local extra = math.max(0, players - 1)
    return math.round(definition.health * (1 + definition.healthPerExtraPlayer * extra))
end

-- The phase number for this fraction of health left: the last phase whose `from` it
-- has fallen to.
function Bosses.phaseFor(definition: BrainDefinition, fraction: number): number
    local found = 1
    for index, phase in definition.phases do
        if fraction <= phase.from then
            found = index
        end
    end
    return found
end

-- True if a player at `offset` (from the boss, flat) is inside a cone in front of it:
-- within `reach`, and within `width` degrees of the way it looks. Right against the
-- boss always counts.
function Bosses.inCone(
    offsetX: number,
    offsetZ: number,
    lookX: number,
    lookZ: number,
    reach: number,
    width: number
): boolean
    local distance = math.sqrt(offsetX * offsetX + offsetZ * offsetZ)
    if distance > reach then
        return false
    end
    if distance < 2 then
        return true
    end
    local length = math.sqrt(lookX * lookX + lookZ * lookZ)
    if length < 1e-6 then
        return false
    end
    local dot = (offsetX * lookX + offsetZ * lookZ) / (distance * length)
    return dot >= math.cos(math.rad(width))
end

return table.freeze(Bosses)
