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
    -- Other recordings of the same thing: each play picks one, never the one just heard.
    others: { string }?,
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
    -- Heard just as loud wherever you are, from no direction (thunder, a heartbeat).
    everywhere: boolean?,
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
    others: { string }?,
    everywhere: boolean?,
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
        others = nil,
        everywhere = nil,
    }
    if options ~= nil then
        result.others = options.others
        result.everywhere = options.everywhere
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
    The Gate Lion (M4 boss): his own sounds, so he never sounds like the Sentinel. All
    ProSoundEffects, picked from their descriptions and not yet heard: lion roars,
    growls and snarls, his own swings, metal, fire, chains and stone. Heard across the
    whole Undercroft.
]]
local BOSS = { minDistance = 40, maxDistance = 320 }
local LION_ROAR = "rbxassetid://9126101636" -- "Thunder With Lion Roar Searing Blast Growl 1", 5 s
local LION_ROAR_BLAST = "rbxassetid://9120029791" -- "... Searing Blast 5", 7.1 s, thunder crack
local LION_SNARL = "rbxassetid://9125629454" -- "Lion Roar Short Attack Lunge Jumping", 3.6 s
local LION_GROWL = "rbxassetid://9125470784" -- "Creature Growls Lion Deep Guttural Rumbling", 2.6 s
local LION_TIRED = "rbxassetid://9116306703" -- "Lion Roar Tired 2", 4 s
local LION_PAINED = "rbxassetid://9125628981" -- "Lion Roar Painful Bellows Cries Whines", 2.9 s
local SWISH = "rbxassetid://9125495638" -- "Dowel Swish Bamboo Thick Midrange", 1.2 s
local WHOOSH_THUD = "rbxassetid://9126229409" -- "Whoosh By Fast Airy Swooshing Whipping Thuds", 1.3 s
local WHOOSH_THUD_2 = "rbxassetid://9126229280" -- the same, 1.6 s
local AIRY_WHIP = "rbxassetid://9116398702" -- "Magic Movement Airy Whips Swooshes 7", 1.3 s
local DEEP_BOOM = "rbxassetid://9125484367" -- "Deep Hits Big Reverberant Booms Rumbling Tail", 5.1 s
local DEEP_IMPACT = "rbxassetid://9114036511" -- "Deep Impacts 7", 2.2 s
local ROCK_CRACK = "rbxassetid://9118585250" -- "Rock Cracks Big Boulder Hits 4", 3.3 s
local LOOSE_ROCKS = "rbxassetid://9116327951" -- "Loose Rocks 7", 3.2 s
local METAL_CLANG = "rbxassetid://9125672551" -- "Metal Impact Sledge Hammer Hits On I-Beam", 1.5 s
local FIRE_WHOOSH = "rbxassetid://9114439212" -- "Fire Whoosh 1", 9 s
local FIRE_BURST = "rbxassetid://9114444052" -- "Fire Whoosh 5", 1.3 s
local CHAINS = "rbxassetid://9113764228" -- "Chains And Metal Impacts 1", 3.8 s
local CHAIN_WINCH = "rbxassetid://9113766302" -- "Chain Winch 2", 1.4 s
local GIANT_STEP = "rbxassetid://9125404774" -- "Boomy Footsteps Giant Thumpy Dinosaur", 4.4 s
local BULL_BREATHS = "rbxassetid://9113629834" -- "Bull Breaths 6", 4.3 s: bestial breaths and grunts
local LION_BREATHY = "rbxassetid://9113973300" -- "Creature Growls Lion 10", 2.7 s: quiet, breathy, gurgling groan
local LION_BELLOW = "rbxassetid://9116296498" -- "Lion Roar Cu 6", 1.7 s: deep yawning bellow

Sfx.gateLion = {
    -- Waking and the end of the plea; the phase change's scream is the blast.
    roar = sound(LION_ROAR, 1, 0.95, { pitchJitter = 0.02, minDistance = 40, maxDistance = 320, cut = 4 }),
    roarBlast = sound(LION_ROAR_BLAST, 1, 0.9, { pitchJitter = 0, minDistance = 40, maxDistance = 360, cut = 5.5 }),
    -- A short snarl as he leaps or charges.
    snarl = sound(LION_SNARL, 0.85, 0.95, { pitchJitter = 0.05, minDistance = 40, maxDistance = 280, cut = 1.8 }),
    -- Low and rough, while he paws the floor before a charge.
    growl = sound(LION_GROWL, 0.9, 0.85, { pitchJitter = 0.04, minDistance = 40, maxDistance = 280, cut = 2.4 }),
    -- Felled, and his cry in the plea.
    tired = sound(LION_TIRED, 0.9, 0.85, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 3.5 }),
    pained = sound(LION_PAINED, 0.8, 0.9, { pitchJitter = 0.03, minDistance = 40, maxDistance = 280, cut = 2.8 }),
    -- Heaving for breath on his knee, with a wet groan under it; and the bellow under
    -- his shouted "Enough!".
    gasp = sound(BULL_BREATHS, 0.8, 0.85, { pitchJitter = 0, minDistance = 40, maxDistance = 240, cut = 4.6 }),
    groan = sound(LION_BREATHY, 0.5, 0.85, { pitchJitter = 0, minDistance = 40, maxDistance = 220 }),
    bellow = sound(LION_BELLOW, 0.9, 0.9, { pitchJitter = 0, minDistance = 40, maxDistance = 320 }),
    -- Claws scraping stone as he paws.
    paw = sound(ROCK_IMPACT, 0.45, 0.55, { pitchJitter = 0.1, minDistance = 30, maxDistance = 200, cut = 0.45 }),
    -- A quick jab, and the heavy charged one.
    jab = sound(SWISH, 0.8, 0.8, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.6 }),
    heavy = sound(WHOOSH_THUD, 1, 0.8, { pitchJitter = 0.04, minDistance = 40, maxDistance = 260, cut = 1.1 }),
    -- The charge hits someone, or he skids to a stop.
    impact = sound(DEEP_IMPACT, 1, 0.9, BOSS),
    skid = sound(ROCK_IMPACT, 0.6, 0.42, { pitchJitter = 0.05, minDistance = 40, maxDistance = 320, cut = 0.9 }),
    -- The spear thrown, and flying back to his hand.
    throw = sound(AIRY_WHIP, 0.9, 0.75, { pitchJitter = 0.05, minDistance = 40, maxDistance = 320, cut = 1.2 }),
    -- Heavy footfalls (a long sound, cut short).
    step = sound(GIANT_STEP, 0.2, 1.1, { pitchJitter = 0.08, minDistance = 20, maxDistance = 160, cut = 0.5 }),
    -- He falls still, and the rumble under it.
    felled = sound(HOLLOW_RUMBLE, 1, 0.8, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 3.5 }),
    -- The portcullis slams down behind you, or grinds back up.
    gate = sound(ROCK_IMPACT, 1, 0.45, BOSS),
    gateRumble = sound(HOLLOW_RUMBLE, 0.8, 1, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 2.2 }),
    -- A blow turned aside by his shield: metal ringing.
    block = sound(METAL_CLANG, 0.7, 1, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.9 }),
    -- He leaps aside.
    evade = sound(WHOOSH_THUD_2, 0.6, 1.2, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.6 }),
    -- The mace: a deep swing, and the smash into stone (a boom with cracking stone).
    swing = sound(WHOOSH_THUD_2, 1, 0.6, { pitchJitter = 0.05, minDistance = 40, maxDistance = 260, cut = 1.3 }),
    smash = sound(DEEP_BOOM, 1, 0.9, BOSS),
    smashStone = sound(ROCK_CRACK, 0.8, 0.85, { pitchJitter = 0.06, minDistance = 40, maxDistance = 280, cut = 2 }),
    -- Embers bursting into flame.
    burst = sound(FIRE_BURST, 0.8, 0.9, { pitchJitter = 0.12, minDistance = 30, maxDistance = 220, cut = 1.2 }),
    -- The flames that wrap him in the phase change.
    flare = sound(FIRE_WHOOSH, 1, 0.9, { pitchJitter = 0, minDistance = 40, maxDistance = 320, cut = 3.5 }),
    -- Stone parting at the neck.
    behead = sound(ROCK_CRACK, 1, 0.95, BOSS),
    -- The Warden's chains, dragging him down, and what's left of him crumbling.
    chains = sound(CHAINS, 0.8, 0.9, { pitchJitter = 0.1, minDistance = 30, maxDistance = 240, cut = 3 }),
    drag = sound(CHAIN_WINCH, 0.9, 0.8, { pitchJitter = 0.05, minDistance = 30, maxDistance = 240 }),
    crumble = sound(LOOSE_ROCKS, 0.9, 0.8, { pitchJitter = 0, minDistance = 40, maxDistance = 320 }),
}

--[[
    The Guardian's awakening (client GuardianAwakening). Stand-ins from the sounds above,
    Roblox-licensed ProSoundEffects and APMOfficial, unheard so far.
]]
local SCENE = { pitchJitter = 0, minDistance = 80, maxDistance = 900 }
Sfx.guardian = table.freeze({
    -- The Core sparking and failing, then catching with a deep swell.
    spark = sound(METAL_CLANG, 0.35, 1.7, { pitchJitter = 0.1, minDistance = 80, maxDistance = 900, cut = 0.35 }),
    ignite = sound(DEEP_BOOM, 0.9, 0.75, SCENE),
    -- The hum that builds as light runs up the conduits.
    hum = sound(HOLLOW_RUMBLE, 0.7, 1.3, SCENE),
    -- The ground shaking, and stone and moss falling into the Basin.
    quake = sound(HOLLOW_RUMBLE, 1, 0.7, SCENE),
    rocks = sound(LOOSE_ROCKS, 0.9, 0.7, SCENE),
    crack = sound(ROCK_CRACK, 0.8, 0.6, SCENE),
    -- His head lifting: stone grinding on stone. Then his eyes lighting.
    grind = sound(ROCK_CRACK, 0.9, 0.4, SCENE),
    eyes = sound(DEEP_IMPACT, 1, 0.7, SCENE),
    -- His arm swinging up through the waterfall.
    arm = sound(WHOOSH_THUD_2, 1, 0.35, SCENE),
    -- The World Gate answering, and each line of its message.
    gate = sound(LEVEL_UP, 0.7, 0.7, SCENE),
    line = sound(XP_BELL, 0.45, 0.6, { pitchJitter = 0, minDistance = 80, maxDistance = 900, cut = 0.9 }),
})

local THUNDER_CRACK = "rbxassetid://9126068434" -- "Synth Lightning Crack Sharp Some Rolling Tails 2", 4.6 s
local THUNDER_ROLL = "rbxassetid://9120017350" -- "Thunder Distant Boom Thud Rapid Hits 6", about 10 s
local BONE_CRACKS = "rbxassetid://9113540148" -- "Bone Cracks 26", 4.7 s: dry, uneven cracks
local ROBE_PASS = "rbxassetid://9113842873" -- "Cloth Whooshes Pass Bys 3", 6.3 s: slow, low rumble
local EERIE_WIND = "rbxassetid://9114228774" -- "Eerie Wind Constant 1", 36 s: steady, a ghostly groan
local ARCTIC_WIND = "rbxassetid://9118747853" -- "Rumble Ambience Interior Wind Turbo Shaft 5", 40 s: a distant howl

--[[
    The Warden (client WardenIntro and WardenArenaController). Roblox-licensed
    ProSoundEffects, picked from their descriptions, unheard so far.
]]
local WARDEN = { pitchJitter = 0.05, minDistance = 40, maxDistance = 420 }
local function warden(id: string, volume: number, pitch: number, cut: number): Sound
    return sound(id, volume, pitch, {
        pitchJitter = WARDEN.pitchJitter,
        minDistance = WARDEN.minDistance,
        maxDistance = WARDEN.maxDistance,
        cut = cut,
    })
end

Sfx.warden = table.freeze({
    -- The Vault door shutting behind you.
    door = sound(ROCK_IMPACT, 0.9, 0.4, SCENE),
    -- The low rumble under his words.
    voice = sound(HOLLOW_RUMBLE, 0.8, 0.7, { pitchJitter = 0, minDistance = 80, maxDistance = 900, cut = 4 }),
    -- Falling out of the sky, and landing.
    fall = sound(WHOOSH_THUD_2, 1, 0.35, SCENE),
    slam = sound(DEEP_BOOM, 1, 0.7, SCENE),
    slamStone = sound(ROCK_CRACK, 1, 0.7, SCENE),
    slamRocks = sound(LOOSE_ROCKS, 0.8, 0.8, SCENE),
    -- His head lifting (stone on stone), his eyes opening, and rising to his feet.
    grind = sound(ROCK_CRACK, 0.6, 0.35, SCENE),
    -- The fingers over his face coming apart.
    fingers = sound(BONE_CRACKS, 0.9, 0.8, SCENE),
    eyes = sound(DEEP_IMPACT, 1, 0.55, SCENE),
    rise = sound(CHAINS, 0.6, 0.7, SCENE),
    robe = sound(ROBE_PASS, 0.8, 0.85, SCENE),
    -- Thunder: the crack, and the long roll after it.
    thunder = sound(THUNDER_CRACK, 0.9, 0.85, SCENE),
    thunderRoll = sound(THUNDER_ROLL, 0.9, 1, SCENE),
    -- The fight. The scythe drawn back, and its cuts.
    draw = warden(ROBE_PASS, 0.7, 1.25, 1),
    cut = warden(WHOOSH_THUD_2, 1, 0.75, 1.2),
    cleave = warden(WHOOSH_THUD, 1, 0.6, 1.3),
    thrust = warden(WHOOSH_THUD, 0.9, 0.95, 0.8),
    hook = warden(CHAIN_WINCH, 0.9, 1.1, 1.1),
    -- Across the stone without a step.
    glide = warden(ROBE_PASS, 1, 1.5, 1.4),
    -- The scythe's foot on the stone; the chains stirring under it, then coming up.
    plant = warden(DEEP_IMPACT, 1, 0.8, 1.6),
    rattle = warden(CHAINS, 0.9, 0.75, 1.6),
    burst = warden(CHAINS, 1, 1.25, 1.8),
    burstStone = warden(ROCK_CRACK, 0.9, 0.8, 1.8),
    -- Gone, and back behind you.
    vanish = warden(AIRY_WHIP, 1, 0.5, 1.4),
    back = sound(BONE_CRACKS, 1, 1.15, { pitchJitter = 0.05, minDistance = 60, maxDistance = 420, cut = 0.9 }),
    -- Your blade, stopped between two of his fingers.
    caught = warden(METAL_CLANG, 0.9, 0.65, 1.6),
    -- Phase 2. His wings lifting, and the gust of them; the stone lighting up before a bolt,
    -- and the bolt; a wave of stone running out over the floor.
    wings = warden(ROBE_PASS, 1, 0.65, 1.6),
    gust = warden(AIRY_WHIP, 1, 0.55, 1.6),
    spark = warden(METAL_CLANG, 0.35, 1.9, 0.6),
    bolt = warden(THUNDER_CRACK, 0.75, 1.25, 1.2),
    wave = warden(LOOSE_ROCKS, 0.9, 0.7, 1.6),
    -- One of the fingers over his face coming open.
    finger = warden(BONE_CRACKS, 1, 0.85, 1.4),
})

--[[
    The wind circling his field, heard everywhere on it for as long as you are there. Two
    loops of different lengths play together, so the join in either one is covered by the
    other. Each goes from its `least` volume to its `most` as the storm grows.
]]
Sfx.wardenWind = table.freeze({
    { id = EERIE_WIND, least = 0.35, most = 0.7, pitch = 0.9 },
    { id = ARCTIC_WIND, least = 0.2, most = 0.8, pitch = 1 },
})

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

-- Which recording to play this time (1 is `id`, the rest are `others`), given the one that
-- was played last: `roll` is a random number from 0 to 1.
function Sfx.recordingFor(s: Sound, last: number?, roll: number): (string, number)
    local others: { string } = s.others or {}
    local count = #others + 1
    local index = if count == 1
        then 1
        elseif last == nil then math.min(math.floor(roll * count) + 1, count)
        else (last - 1 + math.min(math.floor(roll * (count - 1)) + 1, count - 1)) % count + 1
    return if index == 1 then s.id else others[index - 1], index
end

-- Studs between footsteps for a creature of this size (bigger strides further apart).
function Sfx.stepDistance(creature: CreatureSounds, scale: number): number
    return creature.stepEvery * math.max(scale, 0.25)
end

return Sfx
