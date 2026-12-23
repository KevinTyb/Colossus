--!strict

--[[
    Sound effects for fights: what each creature sounds like, and the player's punch.

    Only Roblox-licensed Creator Store audio (ProSoundEffects / APMOfficial), so every
    sound is free to use and never gets taken down. Sounds with no exact match reuse a
    close one at a different pitch; swap the id here when a better one turns up.
]]

local Enemies = require("./Enemies")

export type Sound = {
    id: string,
    volume: number,
    -- 1 is the sound as recorded; lower is deeper and slower.
    pitch: number,
    -- Each play picks a pitch up to this much either side, so repeats don't sound copied.
    pitchJitter: number,
    -- Heard at full volume within this many studs, fading out by `maxDistance`.
    minDistance: number,
    maxDistance: number,
    -- Stops after this many seconds (nil plays the whole sound), with a quick fade.
    cut: number?,
}

-- What a creature sounds like. Every field is optional except `spot` and `attack`.
export type CreatureSounds = {
    -- Plays when it notices a player and starts the chase.
    spot: Sound,
    -- Each footstep. Steps come faster the faster it walks.
    step: Sound?,
    -- Studs walked between footsteps, at Normal size.
    stepEvery: number,
    -- Its normal attack lands (or swings).
    attack: Sound,
    -- The wind-up before the second attack.
    specialWindup: Sound?,
    -- The second attack goes: the dash, or the leap.
    special: Sound?,
    -- A slam lands: a thud with a rumble under it.
    impact: { Sound }?,
    -- It falls apart.
    defeat: Sound?,
}

local SCAVENGER_SKITTER = "rbxassetid://9113977316"
local SCAVENGER_SKITTER_2 = "rbxassetid://9113979007"
local SCAVENGER_SCREECH = "rbxassetid://9113980644"
local SENTINEL_ROAR = "rbxassetid://9113980319"
local WHOOSH = "rbxassetid://9120715547"
local ROCK_IMPACT = "rbxassetid://9118617344"
local HOLLOW_RUMBLE = "rbxassetid://9112795463"
-- Experience (APMOfficial, Roblox-licensed): one magical bell set, so the orb chime,
-- the XP tick and the level-up fanfare sound like they belong together.
local XP_BELL = "rbxassetid://9048764475" -- "Magical Meetup - Hit2", 1 s
local LEVEL_UP = "rbxassetid://9048764753" -- "Magical Meetup - Hit4", 4 s

type Options = {
    pitchJitter: number?,
    minDistance: number?,
    maxDistance: number?,
    cut: number?,
}

local function sound(id: string, volume: number, pitch: number, options: Options?): Sound
    local result: Sound = {
        id = id,
        volume = volume,
        pitch = pitch,
        pitchJitter = 0.06,
        minDistance = 10,
        maxDistance = 120,
        cut = nil,
    }
    if options ~= nil then
        result.pitchJitter = options.pitchJitter or result.pitchJitter
        result.minDistance = options.minDistance or result.minDistance
        result.maxDistance = options.maxDistance or result.maxDistance
        result.cut = options.cut
    end
    return result
end

local creatures: { [Enemies.EnemyTypeId]: CreatureSounds } = {
    Scavenger = {
        spot = sound(SCAVENGER_SCREECH, 0.7, 1.05, { maxDistance = 140 }),
        step = sound(SCAVENGER_SKITTER, 0.25, 1.2, { pitchJitter = 0.12, maxDistance = 60, cut = 0.45 }),
        stepEvery = 5,
        attack = sound(SCAVENGER_SKITTER_2, 0.6, 1.5, { cut = 0.5 }),
        specialWindup = sound(SCAVENGER_SCREECH, 0.8, 1.35, { cut = 0.9 }),
        special = sound(WHOOSH, 0.8, 1.15, { cut = 1 }),
        defeat = sound(ROCK_IMPACT, 0.55, 1.6),
    },
    Sentinel = {
        spot = sound(SENTINEL_ROAR, 0.8, 0.8, { minDistance = 16, maxDistance = 180, cut = 2.5 }),
        step = sound(ROCK_IMPACT, 0.22, 0.55, { pitchJitter = 0.05, maxDistance = 90, cut = 0.6 }),
        stepEvery = 7,
        attack = sound(ROCK_IMPACT, 0.7, 0.85),
        specialWindup = sound(SENTINEL_ROAR, 0.7, 0.65, { minDistance = 16, maxDistance = 180, cut = 1 }),
        special = sound(WHOOSH, 0.7, 0.7, { cut = 0.9 }),
        impact = {
            sound(ROCK_IMPACT, 1, 0.6, { minDistance = 25, maxDistance = 220 }),
            sound(HOLLOW_RUMBLE, 0.8, 1, { minDistance = 25, maxDistance = 220, cut = 1.6 }),
        },
        defeat = sound(ROCK_IMPACT, 0.9, 0.7, { minDistance = 16, maxDistance = 160 }),
    },
}

local Sfx = {}

Sfx.creatures = creatures

-- The player's own punch: a whoosh as the fist goes out, and a clang when it connects.
Sfx.punch = sound(WHOOSH, 0.45, 1.6, { pitchJitter = 0.1, maxDistance = 60, cut = 0.35 })
Sfx.punchHit = sound(ROCK_IMPACT, 0.5, 1.3, { pitchJitter = 0.1, maxDistance = 80 })
-- The Restorer's Blade: a quick whoosh per swing, a deep heavy one for the charged
-- sweep, and a low bell when a charge is full.
Sfx.swordSwing = sound(WHOOSH, 0.5, 1.3, { pitchJitter = 0.12, maxDistance = 60, cut = 0.4 })
Sfx.swordCharged = sound(WHOOSH, 0.9, 0.75, { pitchJitter = 0.05, maxDistance = 90, cut = 0.8 })
-- The pick striking rock while mining.
Sfx.pickHit = sound(ROCK_IMPACT, 0.45, 1.45, { pitchJitter = 0.12, maxDistance = 70, cut = 0.5 })
Sfx.swordDiveImpact = sound(ROCK_IMPACT, 0.9, 0.75, { pitchJitter = 0.05, minDistance = 16, maxDistance = 140 })
Sfx.swordChargeReady = sound(XP_BELL, 0.35, 0.7, { pitchJitter = 0.02, maxDistance = 60, cut = 0.8 })

--[[
    The Gate Lion (M4 boss). Stand-ins re-pitched from the sounds above until Kevin picks
    real roars and growls: the Sentinel's roar slowed right down reads as a big cat's
    rumble. Heard across the whole Undercroft.
]]
local BOSS = { minDistance = 40, maxDistance = 320 }
Sfx.gateLion = {
    -- Waking, the phase change and the end of the plea.
    roar = sound(SENTINEL_ROAR, 1, 0.55, { pitchJitter = 0.03, minDistance = 40, maxDistance = 320, cut = 3 }),
    -- Low and rough, while he paws the floor before a charge.
    growl = sound(SENTINEL_ROAR, 0.75, 0.4, { pitchJitter = 0.04, minDistance = 40, maxDistance = 320, cut = 1.2 }),
    -- Claws scraping stone as he paws.
    paw = sound(ROCK_IMPACT, 0.45, 0.55, { pitchJitter = 0.1, minDistance = 30, maxDistance = 200, cut = 0.45 }),
    -- A quick jab, and the heavy charged one.
    jab = sound(WHOOSH, 0.7, 1.05, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.45 }),
    heavy = sound(WHOOSH, 1, 0.65, { pitchJitter = 0.04, minDistance = 40, maxDistance = 260, cut = 0.9 }),
    -- The charge hits someone, or he skids to a stop.
    impact = sound(ROCK_IMPACT, 1, 0.6, BOSS),
    skid = sound(ROCK_IMPACT, 0.6, 0.42, { pitchJitter = 0.05, minDistance = 40, maxDistance = 320, cut = 0.9 }),
    -- The spear thrown, and flying back to his hand.
    throw = sound(WHOOSH, 0.9, 0.6, { pitchJitter = 0.05, minDistance = 40, maxDistance = 320, cut = 1 }),
    -- Heavy footfalls.
    step = sound(ROCK_IMPACT, 0.22, 0.5, { pitchJitter = 0.08, minDistance = 20, maxDistance = 160, cut = 0.4 }),
    -- He falls still, and the rumble under it.
    felled = sound(HOLLOW_RUMBLE, 1, 0.8, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 3.5 }),
    -- The portcullis slams down behind you, or grinds back up.
    gate = sound(ROCK_IMPACT, 1, 0.45, BOSS),
    gateRumble = sound(HOLLOW_RUMBLE, 0.8, 1, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 2.2 }),
    -- A blow turned aside by his shield: a sharp, high crack.
    block = sound(ROCK_IMPACT, 0.8, 1.45, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.35 }),
    -- He leaps aside.
    evade = sound(WHOOSH, 0.6, 1.25, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.4 }),
    -- The mace: a deep swing, and the smash into stone.
    swing = sound(WHOOSH, 1, 0.5, { pitchJitter = 0.05, minDistance = 40, maxDistance = 260, cut = 0.9 }),
    smash = sound(ROCK_IMPACT, 1, 0.38, BOSS),
    -- Embers bursting into flame.
    burst = sound(ROCK_IMPACT, 0.7, 0.8, { pitchJitter = 0.12, minDistance = 30, maxDistance = 220, cut = 0.6 }),
    -- The flames that wrap him in the phase change.
    flare = sound(WHOOSH, 0.9, 0.35, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 1.6 }),
    -- Stone parting at the neck.
    behead = sound(ROCK_IMPACT, 1, 0.7, BOSS),
    -- The Warden's chains, and what's left of him crumbling.
    chains = sound(ROCK_IMPACT, 0.6, 1.7, { pitchJitter = 0.15, minDistance = 30, maxDistance = 220, cut = 0.3 }),
    crumble = sound(HOLLOW_RUMBLE, 0.9, 1.3, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 3 }),
}

--[[
    Experience: a chime for each XP orb you pick up (climbing in pitch through a quick run
    of them, so a burst of orbs plays like a little scale), a softer tick for XP from
    anything else (mining, crafting, discoveries), and a fanfare on reaching a new level.
    These play on the player themself, so they are never out of earshot.
]]
Sfx.xpOrb = sound(XP_BELL, 0.4, 1.15, { pitchJitter = 0.02, maxDistance = 80, cut = 0.8 })
Sfx.xpGain = sound(XP_BELL, 0.22, 1.3, { pitchJitter = 0.08, maxDistance = 80, cut = 0.5 })
Sfx.levelUp = sound(LEVEL_UP, 0.7, 1, { pitchJitter = 0, maxDistance = 200, cut = 2.5 })

-- Orbs picked up less than this many seconds apart count as one run.
Sfx.OrbRunGap = 0.6
-- Each orb in a run plays this much higher than the last, up to OrbRunMax steps.
Sfx.OrbRunStep = 0.05
Sfx.OrbRunMax = 10
-- Other XP within this many seconds of an orb is that orb's XP arriving: no extra tick.
Sfx.OrbXpWindow = 1.2

-- How long the run of orbs is after one more, picked up `gap` seconds after the last.
function Sfx.nextOrbRun(run: number, gap: number): number
    return if gap <= Sfx.OrbRunGap then run + 1 else 1
end

-- How much higher the `run`-th orb in a run plays (1 for the first).
function Sfx.orbPitchScale(run: number): number
    return 1 + math.clamp(run - 1, 0, Sfx.OrbRunMax) * Sfx.OrbRunStep
end

function Sfx.forCreature(id: Enemies.EnemyTypeId): CreatureSounds
    return creatures[id]
end

-- A pitch for one play: `roll` is a random number from 0 to 1.
function Sfx.pitchFor(s: Sound, roll: number): number
    return s.pitch + (roll * 2 - 1) * s.pitchJitter
end

-- Studs between footsteps for a creature of this size (bigger strides further apart).
function Sfx.stepDistance(creature: CreatureSounds, scale: number): number
    return creature.stepEvery * math.max(scale, 0.25)
end

return Sfx
