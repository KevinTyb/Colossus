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
--   Sweep      (phase 2) a wide arc in front
--   Whirlwind  (phase 2) a spin that drifts towards the target, hitting every `tick`
--   EmberRain  (phase 2) burning pools fall round the room
--   LeapSlam   (phase 2) a leap to the target and a shockwave on landing
export type AttackKind = "Jab" | "Bash" | "Charge" | "Throw" | "Sweep" | "Whirlwind" | "EmberRain" | "LeapSlam"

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
}

export type Phase = {
    -- The phase starts when health falls to this fraction of the maximum.
    from: number,
    attacks: { Attack },
    -- Its prowl between attacks: a slow circle and fast bursts.
    walkSpeed: number,
    burstSpeed: number,
    -- Seconds between one attack's end and the next one starting (random between).
    gapMin: number,
    gapMax: number,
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
    -- It rises from its kneel before the first attack.
    awakenSeconds: number,
    -- The phase change: it can't be hurt meanwhile, then heals a little.
    phaseChangeSeconds: number,
    phaseHeal: number,
    -- The plea: at this fraction it stops and begs, for this long.
    pleaAt: number,
    pleaSeconds: number,
    -- How long it lies beaten before it kneels again for anyone who hasn't beaten it.
    defeatSeconds: number,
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
        step(0.35, 0.15, 12, 13, 24, 2, false),
        step(0.35, 0.15, 12, 13, 24, 2, false),
        -- The charged one: held longer, lunges further, hits hardest.
        step(0.9, 0.3, 28, 17, 18, 8, true),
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
    steps = { step(0.9, 0.6, 26, 30, 4.5, 0, false) },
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
    steps = { step(1, 0.6, 18, 75, 3.5, 0, true) },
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
    steps = { step(0.3, 0.15, 12, 8, 50, 1, false) },
    recover = 0.6,
    knockback = 45,
    returnAfter = 0,
})

local definitions: { [BossId]: BossDefinition } = {
    GateLion = table.freeze({
        id = "GateLion" :: BossId,
        displayName = "The Gate Lion",
        title = "Bound to the Warden",
        level = 8,
        health = 1800,
        healthPerExtraPlayer = 0.5,
        xp = 400,
        phases = table.freeze({
            table.freeze({
                from = 1,
                attacks = table.freeze({ SPEAR_COMBO, SHIELD_CHARGE, SPEAR_THROW, SHIELD_BASH }),
                walkSpeed = 15,
                burstSpeed = 34,
                gapMin = 0.6,
                gapMax = 1.8,
            }),
            -- Phase 2 (the brazier flail) comes in the next step; until then the
            -- second half of the fight keeps the spear and shield, a little faster.
            table.freeze({
                from = 0.5,
                attacks = table.freeze({ SPEAR_COMBO, SHIELD_CHARGE, SPEAR_THROW, SHIELD_BASH }),
                walkSpeed = 17,
                burstSpeed = 36,
                gapMin = 0.5,
                gapMax = 1.4,
            }),
        }),
        awakenSeconds = 2.5,
        phaseChangeSeconds = 4,
        phaseHeal = 0.05,
        pleaAt = 0.25,
        pleaSeconds = 2.5,
        defeatSeconds = 10,
        questItem = "GuardianCore" :: QuestItems.QuestItemId,
    }),
}
table.freeze(definitions)

local Bosses = {}

Bosses.definitions = definitions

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
function Bosses.phaseFor(definition: BossDefinition, fraction: number): number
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
