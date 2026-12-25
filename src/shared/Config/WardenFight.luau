--!strict

--[[
    The Warden's fight (M4, docs 16-Warden-Fight.md): his numbers and attacks. The boss
    brain (Combat/BossBrain) picks from them, the server (Services/WardenFightService)
    moves him and lands his hits, and Config/WardenMoves is how he looks doing it.

    Phase 1, closed: patient and graceful, long swings with a held breath in them. The
    eight fingers over his face are his health: one opens for every eighth he loses.
    Provisional until playtests.
]]

local Bosses = require("./Bosses")

-- How the server lands each kind:
--   Reap       the blade swept across in front of him: it hits as it passes you (`width`
--              is how much of the way round him it can hit)
--   Glide      he crosses the stone without a step, stopping just short of you
--   Rise       a cut upwards in front of him, throwing you up
--   Hook       pulls whoever is out by the blade back to his feet
--   Butt       a short, hard thrust with the haft
--   Chains     chains come up out of the floor along lines, after `delay`
--   Vanish     he is gone until the next step, which finds him behind his target
--   Cleave     brought straight down overhead: long, narrow and heavy (`width` is how
--              far to either side of the blade it hits, in studs)
export type Kind = "Reap" | "Glide" | "Rise" | "Hook" | "Butt" | "Chains" | "Vanish" | "Cleave"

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

local WardenFight = {}

WardenFight.Id = "Warden"
WardenFight.DisplayName = "The Warden"
WardenFight.Title = "First of the Lost"
WardenFight.Level = 10

-- One full bar for phase 1; each extra player adds this share of it.
WardenFight.Health = 5000
WardenFight.HealthPerExtraPlayer = 0.5
-- What everyone in the fight is given when he is beaten.
WardenFight.Xp = 800
WardenFight.Fingers = 8

-- What each step of each attack does.
WardenFight.kinds = table.freeze({
    ReapingCut = table.freeze({ "Reap" :: Kind, "Reap" :: Kind }),
    Glide = table.freeze({ "Glide" :: Kind, "Rise" :: Kind }),
    Hook = table.freeze({ "Hook" :: Kind, "Butt" :: Kind }),
    Chains = table.freeze({ "Chains" :: Kind }),
    LightsOut = table.freeze({ "Vanish" :: Kind, "Cleave" :: Kind }),
}) :: { [string]: { Kind } }

local REAPING_CUT = attack({
    id = "ReapingCut",
    kind = "Warden",
    minRange = 0,
    maxRange = 22,
    cooldown = 3.5,
    weight = 3,
    -- The second one comes late: whoever dodges early is caught by it.
    steps = { step(0.95, 0.34, 24, 27, 210), step(1.05, 0.34, 28, 27, 210) },
    recover = 1.6,
    knockback = 46,
    returnAfter = 0,
})

local GLIDE = attack({
    id = "Glide",
    kind = "Warden",
    minRange = 16,
    maxRange = 80,
    cooldown = 6,
    weight = 3,
    -- `reach` is the furthest he goes.
    steps = { step(0.75, 0.6, 0, 46, 0), step(0.22, 0.24, 26, 17, 55) },
    recover = 1.3,
    knockback = 52,
    returnAfter = 0,
})

local HOOK = attack({
    id = "Hook",
    kind = "Warden",
    minRange = 10,
    maxRange = 27,
    cooldown = 8,
    weight = 2.2,
    -- It catches you out by the blade; inside its curve you are safe.
    steps = { step(1, 0.28, 12, 28, 24), step(0.5, 0.16, 24, 15, 50) },
    recover = 1.4,
    knockback = 60,
    returnAfter = 0,
})

local CHAINS = attack({
    id = "Chains",
    kind = "Warden",
    minRange = 0,
    maxRange = 90,
    cooldown = 13,
    weight = 2,
    -- `reach` is how long the lines are, `width` how close to one counts.
    steps = { step(0.9, 0.5, 22, 95, 3.4) },
    recover = 1.8,
    knockback = 34,
    returnAfter = 0,
    -- The lines glow for this long first; `count` lines fan out from him.
    count = 5,
    delay = 1.15,
    -- After the second finger opens.
    below = 0.75,
})

local LIGHTS_OUT = attack({
    id = "LightsOut",
    kind = "Warden",
    minRange = 0,
    maxRange = 90,
    cooldown = 18,
    weight = 2,
    steps = { step(0.8, 1.5, 0, 0, 0), step(0.95, 0.22, 38, 27, 4.5) },
    -- The best opening he gives in this phase.
    recover = 2.3,
    knockback = 40,
    returnAfter = 0,
    -- After the fourth finger opens.
    below = 0.5,
})

-- How far into its blow (0 to 1) each kind that lands all at once does so.
WardenFight.lands = table.freeze({ Rise = 0.4, Hook = 0.15, Butt = 0.6, Cleave = 0.8 }) :: { [Kind]: number }

-- How far apart the chains' lines are (degrees), and how close in front of his target he
-- stops his glide and appears after a vanish (studs).
WardenFight.ChainSpread = 27
WardenFight.GlideStop = 10
WardenFight.VanishBehind = 11
-- How far in front of him the hook drags you.
WardenFight.HookTo = 8
-- Closer to him than this, the hook goes over you.
WardenFight.HookInside = 11

WardenFight.brain = table.freeze({
    phases = table.freeze({
        table.freeze({
            from = 1,
            attacks = table.freeze({ REAPING_CUT, GLIDE, HOOK, CHAINS, LIGHTS_OUT }),
            walkSpeed = 9,
            burstSpeed = 18,
            orbit = 19,
            accel = 22,
            gapMin = 0.9,
            gapMax = 1.8,
            evadeChance = 0,
            guard = 1,
        }),
    }),
    -- From the end of his intro to the first thing he may do.
    awakenSeconds = 1.6,
    phaseChangeSeconds = 24,
    pleaAt = nil :: number?,
    pleaSeconds = 0,
}) :: Bosses.BrainDefinition

-- Until his defeat has its scene: how long he lies there. Then he is gone (and back, for
-- anyone on the field who hasn't beaten him).
WardenFight.StandInSeconds = 14

-- How many of his fingers are open with this fraction of his health left.
function WardenFight.fingersOpen(fraction: number): number
    local gone = 1 - math.clamp(fraction, 0, 1)
    return math.min(math.floor(gone * WardenFight.Fingers + 1e-6), WardenFight.Fingers)
end

-- His health for a fight with this many players in it (at least one).
function WardenFight.healthFor(players: number): number
    return math.round(WardenFight.Health * (1 + WardenFight.HealthPerExtraPlayer * math.max(0, players - 1)))
end

-- True if turning from `from` to `to` (degrees, either way round through 0, straight
-- ahead) passes over `angle`.
function WardenFight.passes(from: number, to: number, angle: number): boolean
    return angle >= math.min(from, to) and angle <= math.max(from, to)
end

-- How far a point is from a line on the floor that starts at (0, 0) and runs `length`
-- along (dx, dz), a unit vector.
function WardenFight.fromLine(x: number, z: number, dx: number, dz: number, length: number): number
    local along = math.clamp(x * dx + z * dz, 0, length)
    local ex, ez = x - dx * along, z - dz * along
    return math.sqrt(ex * ex + ez * ez)
end

return table.freeze(WardenFight)
