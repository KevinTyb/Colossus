--!strict

--[[
    The swordswoman's fight, the third boss of the dungeon (docs 20-Dungeon.md): her numbers and
    attacks. The boss brain (Combat/BossBrain) picks from them, the server (Boss/Duelist) moves
    her and lands her cuts, and Config/DuelMoves is how she looks doing it.

    She is quick, slight and never still. Nothing she does can be stood through, everything can
    be dashed through, and every cut that lands gives her a little of her health back.
    Damage is for the first floor; the dungeon makes it more further down.
    Provisional until playtests.
]]

local Bosses = require("./Bosses")

-- How the server lands each kind:
--   Cut      the blade swept round her: it hits as it passes you
--   Thrust   straight ahead, on a long lunge: whoever is on the line
--   Rise     she leaves the ground; nothing hits
--   Fall     down onto the mark, and whoever is near it
--   Back     she springs away; nothing hits
--   Flurry   a storm of cuts all round her as she comes on, one every `tick`
export type Kind = "Cut" | "Thrust" | "Rise" | "Fall" | "Back" | "Flurry"

-- `lunge` is how far she goes while it hits (after you, or away for Back).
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

local DuelFight = {}

DuelFight.Kind = "Duelist"
-- What the numbers below are for; the dungeon's own damage is measured against it.
DuelFight.Damage = 20

DuelFight.kinds = table.freeze({
    Flow = table.freeze({ "Cut" :: Kind, "Cut" :: Kind, "Cut" :: Kind }),
    Late = table.freeze({ "Cut" :: Kind }),
    Reach = table.freeze({ "Thrust" :: Kind, "Cut" :: Kind }),
    Drop = table.freeze({ "Rise" :: Kind, "Fall" :: Kind }),
    Answer = table.freeze({ "Back" :: Kind, "Thrust" :: Kind }),
    Dance = table.freeze({ "Rise" :: Kind, "Flurry" :: Kind, "Flurry" :: Kind, "Flurry" :: Kind }),
}) :: { [string]: { Kind } }

-- Two cuts and a turn on her heel. The turn comes late.
local FLOW = attack({
    id = "Flow",
    kind = "Warden",
    minRange = 0,
    maxRange = 20,
    cooldown = 3,
    weight = 3,
    steps = {
        step(0.62, 0.24, 18, 13.5, 220, 8),
        step(0.34, 0.24, 18, 13.5, 220, 7),
        step(0.68, 0.32, 26, 14.5, 360, 9),
    },
    recover = 1.3,
    knockback = 30,
    returnAfter = 0,
})

-- One cut she holds back for longer than you think. Whoever dashes early is caught by it.
local LATE = attack({
    id = "Late",
    kind = "Warden",
    minRange = 0,
    maxRange = 26,
    cooldown = 6,
    weight = 2.4,
    steps = { step(1.25, 0.26, 30, 14.5, 230, 16) },
    recover = 1.2,
    knockback = 44,
    returnAfter = 0,
})

-- From far off, faster than you can walk. It goes past you if you step aside.
local REACH = attack({
    id = "Reach",
    kind = "Warden",
    minRange = 15,
    maxRange = 62,
    cooldown = 4.5,
    weight = 3,
    steps = { step(0.8, 0.26, 32, 13, 2.6, 46), step(0.46, 0.24, 18, 13.5, 220, 5) },
    recover = 1.3,
    knockback = 44,
    returnAfter = 0,
})

-- Up out of reach, a breath, and down where you stood.
local DROP = attack({
    id = "Drop",
    kind = "Warden",
    minRange = 0,
    maxRange = 90,
    cooldown = 10,
    weight = 2.2,
    steps = { step(0.36, 0.5, 0, 0, 0, 0), step(0.62, 0.2, 40, 11, 360, 0) },
    recover = 1.6,
    knockback = 50,
    returnAfter = 0,
})

-- When you are too near: away from you, and straight back.
local ANSWER = attack({
    id = "Answer",
    kind = "Warden",
    minRange = 0,
    maxRange = 9,
    cooldown = 7,
    weight = 2,
    steps = { step(0.16, 0.34, 0, 0, 0, 20), step(0.44, 0.2, 26, 13, 2.6, 30) },
    recover = 1.1,
    knockback = 40,
    returnAfter = 0,
})

-- What she is known for. Three storms of cuts with a gap before each: dash through the first,
-- walk away from the second, dash again. It leaves her more open than anything else.
local DANCE = attack({
    id = "Dance",
    kind = "Warden",
    minRange = 0,
    maxRange = 45,
    cooldown = 22,
    weight = 5,
    steps = {
        step(0.5, 0.45, 0, 0, 0, 0),
        step(0.7, 0.75, 7, 12, 360, 15),
        step(0.62, 0.75, 7, 12, 360, 15),
        step(0.8, 0.95, 7, 13.5, 360, 17),
    },
    recover = 2.6,
    knockback = 12,
    returnAfter = 0,
    tick = 0.13,
    below = 0.7,
})

DuelFight.brain = table.freeze({
    phases = table.freeze({
        table.freeze({
            from = 1,
            attacks = table.freeze({ FLOW, LATE, REACH, DROP, ANSWER, DANCE }),
            walkSpeed = 11,
            burstSpeed = 22,
            orbit = 17,
            accel = 60,
            gapMin = 0.45,
            gapMax = 1.15,
            evadeChance = 0,
            guard = 1,
            hurry = table.freeze({ below = 0.35, share = 0.6 }),
        }),
    }),
    -- She looks at you for so long before she moves.
    awakenSeconds = 1.8,
    phaseChangeSeconds = 0,
    pleaAt = nil :: number?,
    pleaSeconds = 0,
}) :: Bosses.BrainDefinition

-- How far into its blow (0 to 1) a fall lands. A thrust hits all along its way.
DuelFight.FallLands = 0.9
-- How high she goes, and how high she hangs before the dance.
DuelFight.High, DuelFight.DanceHigh = 24, 7
-- She stops following you this long before she falls (seconds): then the mark stays.
DuelFight.MarkStays = 0.32
-- How close she comes with a cut or a thrust before she stops (studs).
DuelFight.Stops = 7
-- Every cut that lands gives her this share of her health back, and one of a flurry this.
DuelFight.Heals, DuelFight.FlurryHeals = 0.007, 0.002
-- She stands still for so long once she has been beaten, before she is gone.
DuelFight.FallSeconds = 3.2

function DuelFight.kindOf(id: string, stepIndex: number): Kind?
    local kinds: { Kind }? = DuelFight.kinds[id]
    return if kinds ~= nil then kinds[stepIndex] else nil
end

-- How high she is `k` (0 to 1) of the way through a leap or a fall. nil for anything else. The
-- server moves her by it and the screens draw her by it, so she lands when it hurts.
function DuelFight.heightAt(id: string, stepIndex: number, k: number): number?
    local kind = DuelFight.kindOf(id, stepIndex)
    if kind == "Rise" then
        return (if id == "Dance" then DuelFight.DanceHigh else DuelFight.High) * (1 - (1 - k) ^ 2)
    elseif kind == "Fall" then
        return DuelFight.High * (1 - math.min(1, k / DuelFight.FallLands) ^ 2)
    end
    return nil
end

-- How far a blow of hers reaches (studs, for a body nine studs tall).
function DuelFight.reachOf(id: string, stepIndex: number): number
    for _, one in DuelFight.brain.phases[1].attacks do
        if one.id == id and one.steps[stepIndex] ~= nil then
            return one.steps[stepIndex].reach
        end
    end
    return 0
end

--[[
    True if the blade passes over `angle` on its way from `from` to `to` (degrees, 0 straight
    ahead). It may go all the way round, so `from` and `to` can be more than a turn apart.
]]
function DuelFight.passes(from: number, to: number, angle: number): boolean
    local least, most = math.min(from, to), math.max(from, to)
    local first = angle + math.ceil((least - angle) / 360) * 360
    return first <= most
end

-- How far a point (`side`, `ahead`: in her own frame) is from a blade that reaches from
-- `behind` studs behind her to `reach` in front.
function DuelFight.fromBlade(side: number, ahead: number, behind: number, reach: number): number
    local over = if ahead > reach then ahead - reach elseif ahead < -behind then -behind - ahead else 0
    return math.sqrt(side * side + over * over)
end

return table.freeze(DuelFight)
