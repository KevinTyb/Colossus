--!strict

--[[
    Sound effects for fights: what each creature sounds like, and the player's punch.

    Only Roblox-licensed Creator Store audio (ProSoundEffects / APMOfficial), so every
    sound is free to use and never gets taken down. Sounds with no exact match reuse a
    close one at a different pitch; swap the id here when a better one turns up.
]]

local Enemies = require("./Enemies")
local Recordings = require("./Recordings")

-- One of the things heard out in the Warden's field now and then.
export type Passing = {
    sound: Sound,
    -- Seconds between one and the next: when the fight begins, and at its worst.
    slow: number,
    fast: number,
    -- How far from you, and whether it comes from the giant hand (or from anywhere).
    away: number,
    hand: boolean?,
    -- The wind swells with it.
    gust: boolean?,
    -- Only in this phase of the fight.
    phase: number?,
}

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
    -- Its volume is set against the others by how loud each recording really is
    -- (Config/Recordings).
    even: boolean?,
    -- Each recording starts where the moment it hits (Config/Recordings) is this many
    -- seconds away (nil: from its beginning).
    lead: number?,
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
    even: boolean?,
    lead: number?,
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
        even = nil,
        lead = nil,
    }
    if options ~= nil then
        result.others = options.others
        result.everywhere = options.everywhere
        result.even = options.even
        result.lead = options.lead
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
-- (The swings: "Swish Med High End Sharp Swords" twice, and "Sword Swishes 9".)
Sfx.swordSwing = sound("rbxassetid://9126013644", 0.5, 1, {
    others = { "rbxassetid://9126012986", "rbxassetid://9119750447" },
    even = true,
    pitchJitter = 0.1,
    maxDistance = 60,
    cut = 0.7,
})
Sfx.swordCharged = sound(WHOOSH, 0.9, 0.75, { pitchJitter = 0.05, maxDistance = 90, cut = 0.8 })
-- The pick striking rock while mining.
Sfx.pickHit = sound(ROCK_IMPACT, 0.45, 1.45, { pitchJitter = 0.12, maxDistance = 70, cut = 0.5 })
Sfx.swordDiveImpact = sound(ROCK_IMPACT, 0.9, 0.75, { pitchJitter = 0.05, minDistance = 16, maxDistance = 140 })
Sfx.swordChargeReady = sound(XP_BELL, 0.35, 0.7, { pitchJitter = 0.02, maxDistance = 60, cut = 0.8 })
-- The Salvager's bell, which he rings when he pays you.
Sfx.salvagerBell = sound(XP_BELL, 0.6, 0.55, { pitchJitter = 0.02, maxDistance = 90 })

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

local function asset(id: number): string
    return `rbxassetid://{id}`
end
local BONE_CRACKS = asset(9113540148) -- "Bone Cracks 26", 4.7 s: dry, uneven cracks
local ROBE_PASS = asset(9113842873) -- "Cloth Whooshes Pass Bys 3", 6.3 s: slow, low rumble
-- Lightning close by: a crack and a long roll. "Lightning Strike Sharp Hissing Crack 4", 9.5 s,
-- "Thunder Lightning 1", 8.3 s, and "Thunder Cracks Big Rumbling Blasts Booming 3", 7.4 s.
local LIGHTNING = asset(9116282791)
local LIGHTNING_MORE = { asset(9120020146), asset(9120016256) }
-- His own bolts: "Lightning Storm Zaps Sharp Hissing Bursts 4", 3.9 s, and "Synth Lightning
-- Crack Sharp Some Rolling Tails 2", 4.6 s.
local BOLT = asset(9116281103)
local BOLT_MORE = { asset(9126068434) }
-- Far off: "Thunder Distant Boom Thud Rapid Hits 23", 4 and 6, and "Thunder Airy Whomps 5".
local FAR_THUNDER = asset(9120018313)
local FAR_THUNDER_MORE = { asset(9120016483), asset(9120017350), asset(9120012454) }
local ZAPS = asset(9114469342) -- "Flashes Short Bouncy Clusters 14", 6.7 s: frantic, hissing
local SPARKS = asset(9116276946) -- "Lightning Flashes Quick Electrical Bursts 21", 1.5 s
-- "Whoosh By Howling Wind Light Rumbling" 1, 12 and 5, about 6 s each.
local GUST = asset(9120697823)
local GUST_MORE = { asset(9120698415), asset(9120697982) }
-- "Lung Wind Whoosh Breathy Blasts Arctic Chill", 5.5 s, "Wind Burst Alien Vortex Blasts 12".
local WIND_BLAST = asset(9125632814)
local WIND_BLAST_MORE = { asset(9120749622) }
local WIND_SUCK = asset(9126236071) -- "Wind Suck Slow Backwards Swooshing Build Up", 4.3 s
-- "Whoosh Vocal Flying Swooshy Heavy 2", 3 s, "Whoosh Creak Deep Rumbling Pass Bys Rattling",
-- 3.2 s, "Whoosh Deep Booming Blast Reversed At Tail 1", 3.1 s, and "Air Whoosh Heavy Bys
-- And Impacts 1", 3.3 s.
local HEAVY_SWING = asset(9120746010)
local CREAKING_SWING = asset(9126232192)
local BOOMING_SWING = asset(9120704346)
local LANDING_SWING = asset(9113077334)
-- "Shing Ringy 2", 1.9 s, and "Sword Whip 903", 2.7 s; "Blade Scrape 8", 6.4 s, on stone.
local SHING = asset(9119076600)
local SHING_MORE = { asset(9119752907) }
local BLADE_SCRAPE = asset(9113454278)
-- Giant wings: "Wing Flaps" 14 (one hard beat, 1.5 s), 19 and 6.
local WING_BEAT = asset(9120773999)
local WING_BEAT_MORE = { asset(9120771267), asset(9120777676) }
local EXPLOSION = asset(9114224354) -- "Earthquake Explosion 1", 8 s: hard rock, long decay
local ROCK_SMASH = asset(9118614998) -- "Rock Impact 3", 4.8 s: crunchy, debris rolling down
local METAL_CRASH = asset(9116546968) -- "Metal Crash 8", 4.1 s: huge, hollow
local AVALANCHE = asset(9113220485) -- "Avalanche Rocky Destruction 1", 12.4 s
local EARTH_CRACKING = asset(9114220520) -- "Earthquake Cracking 1", 17.8 s: slow waves of it
local FIREBALL = asset(9114428740) -- "Fireball Pass By 1", 4 s
local FIRE_LANDING = asset(9114429740) -- "Fire Burst 5", 8.8 s: a wave of flame, long tail
-- "Whisper Bursts Eerie Unintelligible Phrases", 3 s; "Eerie Whispering Constant 2", 38.9 s.
local WHISPER = asset(9126213744)
local WHISPERS = asset(9114228311)
-- "Goliath Vocal Deep Growling Voice 20", 2.5 s, and "Robot Vocals 2" (a low exhale), 1.8 s.
local GROWL = asset(9114628598)
local EXHALE = asset(9118484986)
local LAUGH = asset(9114037486) -- "Demonic Laugh 1", 6.4 s
local SCREAM = asset(9116454961) -- "Male Screams In Pain Injury Yells Agony 3", 3.1 s
-- "Power Explosions Big Heavy Searing Boom 2", 6.1 s, "Deep Hits Big Reverberant Booms", 7.2 s.
local CINEMATIC_HIT = asset(9117876706)
local CINEMATIC_HIT_MORE = { asset(9125484743) }
local SUB_BOOM = asset(9119661511) -- "Sub Boom Slapback Element 1", 4.7 s
local THUNDER_REVERSED = asset(9120020849) -- "Thunder Reverse 1", 9.1 s: building suction
local CLOTH_TEAR = asset(9125441795) -- "Cloth Rips Tears Scissor Slashes", 1 s
local ICE_GROWING = asset(9125611419) -- "Ice Freeze Large Piece Crackles", 2.5 s
local GLASS_CRASH = asset(9114600644) -- "Glass Crash 1", 10.9 s
local METAL_GROAN = asset(9116637795) -- "Metal Groans 9", 7.2 s: very low, under load
local CHAIN_RUNNING = asset(9113762317) -- "Chain Pull From Rafters 3", 4.8 s
local HEAVY_CHAIN = asset(9114792550) -- "Heavy Chain 7", 2.5 s
-- Something heavy hit: "Body Hits 6" (thick leather), 1.2 s, and "Rock Impacts 11" (bone on
-- rock), 0.8 s.
local STRUCK = asset(9113506634)
local STRUCK_MORE = { asset(9118627630) }
local SHIELD_CLANG = asset(9119072660) -- "Shield Clang As Hit Metal Sword Hubcap 1", 0.8 s

--[[
    The Warden (client WardenIntro, WardenFx, WardenStormFx, WardenChange, WardenFall and
    WardenArenaController). Roblox-licensed ProSoundEffects, picked from their descriptions
    and unheard so far; volumes and starts are from measurements (Config/Recordings). What
    repeats has more than one recording, and most of what he does is two or three of these
    at once.
]]
type Many = { string }
local function warden(id: string, volume: number, pitch: number, cut: number, others: Many?, lead: number?): Sound
    return sound(id, volume, pitch, {
        pitchJitter = 0.05,
        minDistance = 40,
        maxDistance = 420,
        even = true,
        others = others,
        lead = lead,
        cut = cut,
    })
end
-- One of his scenes', heard from the far side of the field; and one that is heard anywhere.
local function scene(id: string, volume: number, pitch: number, others: Many?, lead: number?, cut: number?): Sound
    return sound(id, volume, pitch, {
        pitchJitter = 0,
        minDistance = 80,
        maxDistance = 900,
        even = true,
        others = others,
        lead = lead,
        cut = cut,
    })
end
local function everywhere(id: string, volume: number, pitch: number, others: Many?, lead: number?, cut: number?): Sound
    local result = scene(id, volume, pitch, others, lead, cut)
    result.everywhere = true
    return result
end

Sfx.warden = table.freeze({
    -- The Vault door shutting behind you.
    door = scene(ROCK_IMPACT, 1.2, 0.4),
    -- Under his words: a breathy, monstrous whisper, and the rumble below it.
    voice = everywhere(WHISPER, 0.7, 0.9),
    murmur = everywhere(HOLLOW_RUMBLE, 0.5, 0.7, nil, nil, 3),
    -- Falling out of the sky, and landing.
    fall = scene(FIREBALL, 1.3, 0.8, nil, 0.65),
    slam = scene(EXPLOSION, 1.5, 0.9),
    slamStone = scene(ROCK_SMASH, 1.1, 0.8, { ROCK_CRACK }, 0.1),
    slamRocks = scene(AVALANCHE, 0.8, 0.9, nil, 0.3),
    -- His head lifting (stone on stone), his eyes opening, and rising to his feet.
    grind = scene(ROCK_CRACK, 0.7, 0.35),
    -- The fingers over his face coming apart.
    fingers = scene(BONE_CRACKS, 0.8, 0.8, { asset(9113540369) }, 0.8),
    eyes = scene(DEEP_IMPACT, 1.1, 0.55, nil, 0.08),
    rise = scene(CHAINS, 0.8, 0.7, nil, 0.1),
    robe = scene(ROBE_PASS, 0.8, 0.85, nil, 1),
    -- Thunder: the crack, and the long roll after it.
    thunder = everywhere(LIGHTNING, 1.5, 1, LIGHTNING_MORE, 0.15),
    thunderRoll = everywhere(FAR_THUNDER, 0.9, 1, FAR_THUNDER_MORE, 0.6),
    -- The fight. The scythe drawn back, scraping, and its cuts.
    draw = warden(ROBE_PASS, 0.5, 1.25, 1, nil, 0.5),
    scrape = warden(BLADE_SCRAPE, 0.35, 0.8, 1.3, nil, 0.6),
    cut = warden(HEAVY_SWING, 1, 1, 1.4, { WHOOSH_THUD_2, CREAKING_SWING }, 0.18),
    cleave = warden(BOOMING_SWING, 1.3, 0.95, 2.2, { CREAKING_SWING }, 0.2),
    thrust = warden(WHOOSH_THUD, 0.8, 0.95, 0.8, nil, 0.15),
    hook = warden(CHAIN_RUNNING, 0.9, 1.15, 1.6, { CHAIN_WINCH }, 0.1),
    -- Across the stone without a step.
    glide = warden(GUST, 0.9, 1.4, 2, GUST_MORE, 0.35),
    -- The scythe's foot on the stone; the chains stirring under it, then coming up.
    plant = warden(DEEP_IMPACT, 1, 0.8, 1.6, nil, 0.08),
    rattle = warden(HEAVY_CHAIN, 0.9, 0.75, 1.6, { CHAINS }, 1),
    burst = warden(CHAINS, 1, 1.25, 1.8, { CHAIN_RUNNING }, 0.1),
    burstStone = warden(ROCK_SMASH, 1, 0.9, 2.4, { ROCK_CRACK }, 0.1),
    -- Gone, and back behind you.
    vanish = warden(AIRY_WHIP, 1, 0.5, 1.4, { WIND_SUCK }, 0.4),
    back = warden(BONE_CRACKS, 0.9, 1.15, 1.2, nil, 0.4),
    -- Your blade, stopped between two of his fingers.
    caught = warden(SHIELD_CLANG, 1.2, 0.65, 1.6),
    -- Your blade landing on him.
    struck = warden(STRUCK, 0.8, 0.9, 1.2, STRUCK_MORE),
    -- Phase 2. His wings: a slow beat while he hangs there, the great one before a blow, and
    -- the blast of it.
    flap = warden(WING_BEAT, 0.35, 0.8, 0.95, WING_BEAT_MORE),
    wings = warden(WING_BEAT, 1.1, 0.7, 0.95, WING_BEAT_MORE, 0.1),
    gust = warden(WIND_BLAST, 1.2, 0.9, 3, WIND_BLAST_MORE, 0.25),
    -- The stone lighting up before a bolt, and the bolt; a wave of stone running out over
    -- the floor.
    spark = warden(ZAPS, 0.5, 1.2, 1, nil, 0.55),
    bolt = warden(BOLT, 1.4, 1.05, 2.5, BOLT_MORE, 0.12),
    wave = warden(LOOSE_ROCKS, 1.1, 0.7, 2.4, nil, 0.25),
    -- One of the fingers over his face coming open.
    finger = warden(BONE_CRACKS, 0.8, 0.85, 1.4, nil, 0.45),
    -- Under and over those: steel ringing after a cut, a heavy blow, his greatswords and the
    -- lightning in them, the crash as they hit the floor, a breath, a laugh, and something
    -- that whispers when he goes.
    edge = warden(SHING, 0.45, 0.8, 1.9, SHING_MORE, 0.2),
    impact = warden(DEEP_IMPACT, 1, 0.8, 2, nil, 0.08),
    greatCut = warden(BOOMING_SWING, 1.3, 0.85, 2.2, { CREAKING_SWING, LANDING_SWING }, 0.18),
    arc = warden(SPARKS, 0.7, 0.9, 1.5, { BOLT }, 0.15),
    crash = warden(METAL_CRASH, 0.9, 0.8, 2.6, nil, 0.12),
    breath = warden(EXHALE, 0.7, 0.8, 1.8, { GROWL }),
    laugh = warden(LAUGH, 0.9, 0.8, 5, nil, 0.9),
    pained = scene(SCREAM, 0.9, 0.55, nil, 0.1),
    whisper = warden(WHISPER, 0.7, 1.1, 3, nil, 0.6),
    -- His change: chains pulled tight, his back tearing, black glass growing and breaking, the
    -- blow it all climbs to, and the hand stirring.
    strain = scene(METAL_GROAN, 0.9, 0.9, nil, 0.85),
    rip = scene(CLOTH_TEAR, 1, 0.5),
    grow = scene(ICE_GROWING, 0.9, 0.75, nil, 0.3),
    shatter = scene(GLASS_CRASH, 1, 0.8, nil, 0.1, 3.5),
    doom = everywhere(CINEMATIC_HIT, 1.5, 0.85, CINEMATIC_HIT_MORE, 0.1),
    towers = everywhere(SUB_BOOM, 0.8, 0.8, nil, 0.12),
    quake = everywhere(EARTH_CRACKING, 0.9, 0.7, nil, 2),
    landing = scene(FIRE_LANDING, 1, 0.9, nil, 0.12),
})

--[[
    The stairs of light and the sanctuary (client StairsOfLight, SanctuaryController): the
    crystal's note, which each blade plays at its own pitch, stone moving, and water.
    Roblox-licensed (ProSoundEffects; APMOfficial where it says so), measured by their numbers
    in Config/Recordings.
]]
local CHIME = asset(9114132512) -- "Door Chime 10": one clean struck note that rings for 4 s (Kevin's pick)
local BOULDER = asset(9125883521) -- "Rock Scrape Huge Boulder Movement": one heavy blow
local STONE_SLIDE = asset(9125441158) -- "Cinder Block Slide On Stone Plate", 10.5 s
local LOW_RUMBLE = asset(9112824733) -- "Low Rumble 2", 46 s
local WARM_CHORD = asset(9048117400) -- APM "Into The Atmosphere (sting)": gone after 2.3 s
local BELL_TREE = asset(1842361194) -- APM "Tring"

-- The lowest blade is the note as recorded.
local NOTE = 1
Sfx.sanctuary = table.freeze({
    note = sound(CHIME, 0.9, NOTE, {
        even = true,
        lead = 0.05,
        pitchJitter = 0,
        minDistance = 60,
        maxDistance = 400,
    }),
    -- The same, softly, as the stairs come out of the light.
    stair = sound(CHIME, 0.45, NOTE, {
        even = true,
        lead = 0.05,
        pitchJitter = 0,
        minDistance = 120,
        maxDistance = 900,
    }),
    -- Not the right one: the note chokes.
    wrong = sound(CHIME, 0.8, NOTE * 0.47, {
        even = true,
        lead = 0.05,
        pitchJitter = 0,
        minDistance = 60,
        maxDistance = 400,
        cut = 0.5,
    }),
    -- The stones of the wall: one coming loose, one settling, and all of it moving, for as long
    -- as it moves, with the ground under it.
    loosen = sound(ROCK_CRACK, 0.35, 0.6, {
        even = true,
        pitchJitter = 0.1,
        minDistance = 50,
        maxDistance = 400,
        cut = 1.4,
    }),
    settle = sound(BOULDER, 0.5, 1.1, {
        even = true,
        lead = 0.05,
        pitchJitter = 0.1,
        minDistance = 50,
        maxDistance = 400,
        cut = 1.3,
    }),
    shift = sound(STONE_SLIDE, 1.2, 0.8, {
        even = true,
        lead = 0.05,
        pitchJitter = 0,
        minDistance = 60,
        maxDistance = 500,
    }),
    ground = sound(LOW_RUMBLE, 0.8, 0.9, { even = true, pitchJitter = 0, minDistance = 60, maxDistance = 500 }),
    -- The doorway is open: a warm chord, and a shimmer over it.
    opened = sound(WARM_CHORD, 1.4, 1, {
        even = true,
        lead = 0.03,
        pitchJitter = 0,
        minDistance = 80,
        maxDistance = 600,
    }),
    shimmer = sound(BELL_TREE, 0.5, 1, {
        even = true,
        lead = 0.03,
        pitchJitter = 0,
        minDistance = 80,
        maxDistance = 600,
    }),
})

-- Water, heard from where it is, round and round between these seconds of the recording.
export type Water = {
    id: string,
    volume: number,
    pitch: number,
    from: number,
    to: number,
    minDistance: number,
    maxDistance: number,
}
local falls: Water = {
    id = asset(9120552550), -- "Waterfall Steady Stream 1" (it has a stray click at its end)
    volume = 0.8,
    pitch = 1,
    from = 0,
    to = 26.7,
    minDistance = 12,
    maxDistance = 110,
}
local stream: Water = {
    id = asset(9120606523), -- "Water Stream 1"
    volume = 0.7,
    pitch = 1.05,
    from = 0,
    to = 40.9,
    minDistance = 8,
    maxDistance = 60,
}
Sfx.sanctuaryWater = table.freeze({ falls = falls, stream = stream })
-- What pours into the drowned halls of the dungeon.
local pours = table.clone(falls)
pours.volume, pours.pitch, pours.maxDistance = 0.4, 1.12, 70
Sfx.hallsFall = table.freeze(pours)

--[[
    Echo (client EchoAwakening, EchoFollow): it only ever makes owl noises (Kevin's call), and
    its clockwork can be heard. It is small, so everything is a little higher than recorded.
]]
local HOOTS = asset(9117181539) -- "Owl Hooting Reverberant Dry Several 6": short, long, long; twice
local HOOTS_MORE = asset(9117181886) -- "Owl Hooting Reverberant Several 2"
local KOO = asset(9114017276) -- "Cuckoo Clock 7": one short koo
local TRILL = asset(9125846808) -- "Robot Vocal Synth In Cookie Machine Trilling": one bright chirp
local PURR = asset(9113984526) -- "Creature Purring 5": one soft murmur
local CLICK = asset(9116321214) -- "Locking Wrench 8": one dry click
local WINDING = asset(9117044099) -- "Music Box Winding Up 4": six even clicks
local WOUND_UP = asset(9120769279) -- "Wind Up Toy 2": quiet clatter, 6 s
local CLUNKS = asset(9116470868) -- "Mantle Clock 28": uneven clunks for a second
local FLAPS = asset(9113444620) -- "Bird Wing Flaps Pigeon Two 1"

local SMALL = 1.3
Sfx.echo = table.freeze({
    -- What it says when you talk to it: something else every time.
    hello = sound(HOOTS, 1.2, SMALL, {
        others = { HOOTS_MORE, KOO, TRILL, PURR },
        even = true,
        lead = 0.04,
        pitchJitter = 0.06,
        minDistance = 14,
        maxDistance = 90,
        cut = 1.95,
    }),
    hoot = sound(HOOTS, 1.3, SMALL, {
        even = true,
        lead = 0.04,
        pitchJitter = 0,
        minDistance = 20,
        maxDistance = 160,
        cut = 1.95,
    }),
    -- Its works: the key going round, a joint, its ticking, all of it starting up, and its loose
    -- parts.
    wind = sound(WINDING, 0.6, 1, {
        even = true,
        lead = 0.03,
        pitchJitter = 0.03,
        minDistance = 14,
        maxDistance = 90,
        cut = 0.65,
    }),
    click = sound(CLICK, 0.5, 1.4, {
        even = true,
        lead = 0.02,
        pitchJitter = 0.05,
        minDistance = 14,
        maxDistance = 90,
    }),
    tick = sound(CLICK, 0.18, 2.2, {
        even = true,
        lead = 0.02,
        pitchJitter = 0.03,
        minDistance = 12,
        maxDistance = 60,
    }),
    works = sound(WOUND_UP, 1, 1.1, { even = true, pitchJitter = 0, minDistance = 14, maxDistance = 90, cut = 4.6 }),
    rattle = sound(CLUNKS, 0.5, 1.4, {
        even = true,
        lead = 0.02,
        pitchJitter = 0.1,
        minDistance = 14,
        maxDistance = 90,
        cut = 0.95,
    }),
    -- Its wings: opening, and each beat.
    feathers = sound(FLAPS, 0.6, 1, {
        even = true,
        lead = 0.03,
        pitchJitter = 0.08,
        minDistance = 14,
        maxDistance = 100,
        cut = 0.6,
    }),
    flap = sound(FLAPS, 0.35, 1.15, {
        even = true,
        lead = 0.03,
        pitchJitter = 0.1,
        minDistance = 14,
        maxDistance = 90,
        cut = 0.24,
    }),
})

-- What climbs to the strike that shows the hand, and is cut off just before it: how long it
-- climbs for (seconds, as played). It is loudest just before that, and then it stops.
Sfx.wardenRiser = table.freeze({ sound = everywhere(THUNDER_REVERSED, 1.2, 1), seconds = 8.45 })

-- A recording that plays round and round. Its volume is set against the others' by how loud
-- it really is, and so are `least` and `most` below.
export type Loop = { id: string, volume: number, pitch: number }

-- Loops under his change (WardenChange says how loud, 0 to 1): a deep steady note, and your
-- own heart (APMOfficial's "Heartbeat", slow and then faster).
local dread: Loop = { id = asset(9112795583), volume = 0.6, pitch = 0.8 } -- "Hollow Rumble 3"
local heart: Loop = { id = asset(1839998022), volume = 0.8, pitch = 1 }
Sfx.wardenDread = dread
Sfx.wardenHeart = heart

--[[
    The wind circling his field, heard everywhere on it for as long as you are there. Loops
    of different lengths play together, so the join in any one is covered by the others.
    Each goes from its `least` volume to its `most` as the storm grows (client
    WardenSoundscape makes them swell and sink). There was no recording of a real tornado,
    so it is built up: a deep ghostly wind that never stops, a high whistle, a rushing,
    groaning one that takes over with the storm, and airy blasts at its height. Under them,
    until the storm drowns it, there are voices.
]]
Sfx.wardenWind = table.freeze({
    { id = asset(9114625552), least = 0.4, most = 0.5, pitch = 0.85 }, -- "Gods Wind Spooky Eerie 3", 68 s
    { id = asset(9113203961), least = 0.12, most = 0.25, pitch = 0.95 }, -- "Attic Wind Whistley Cold Hollow 2"
    { id = asset(9114226611), least = 0.15, most = 0.5, pitch = 0.9 }, -- "Eerie Glowing Constant 2", 33 s
    { id = asset(9125742111), least = 0, most = 0.4, pitch = 0.8 }, -- "Plasma Trails Constant Airy", 18 s
    { id = WHISPERS, least = 0.12, most = 0, pitch = 0.9 },
})

-- What comes out of the dark out there now and then (client WardenSoundscape): a gust going
-- past, thunder far off, the hand's chains under load, and a voice close behind you.
local field: { Passing } = {
    { sound = scene(GUST, 1.3, 0.9, GUST_MORE, 1), slow = 10, fast = 4.5, away = 45, gust = true },
    { sound = everywhere(FAR_THUNDER, 0.6, 0.85, FAR_THUNDER_MORE), slow = 20, fast = 9, away = 0 },
    { sound = scene(METAL_GROAN, 0.7, 0.75, { CHAIN_RUNNING }), slow = 19, fast = 12, away = 90, hand = true },
    { sound = scene(WHISPER, 0.5, 0.95), slow = 27, fast = 20, away = 14, phase = 1 },
}
Sfx.wardenField = field

--[[
    The dungeon (client DungeonController, DungeonScenery). Roblox-licensed ProSoundEffects and
    APMOfficial, picked from their descriptions and unheard so far.
]]
local ROOM = { minDistance = 40, maxDistance = 260 }
local ALL_OVER = { everywhere = true, pitchJitter = 0 }
local function close(others: Many?, cut: number?): Options
    return { others = others, pitchJitter = 0.12, minDistance = 20, maxDistance = 160, cut = cut }
end
Sfx.dungeon = table.freeze({
    -- The gate falls shut behind you, and the one ahead is winched up.
    gateFalls = sound(asset(9116632786), 0.9, 0.85, ROOM), -- "Metal Gate Slam 2", 1.9 s
    gateLifts = sound(asset(9113762452), 0.9, 0.85, ROOM), -- "Chain Pull From Rafters 3": a drawbridge, 4.6 s
    -- Where a machine is about to come out: a hiss of hot metal, and then steam as it is there
    -- ("Sizzle Short And Explosive Sear 10" and "11", "Giant Steam Chuff" 7 and 3).
    heats = sound(asset(9119166195), 0.45, 0.85, close({ asset(9119166424) }, 1.2)),
    comesOut = sound(asset(9125579343), 0.5, 0.9, close({ asset(9125578903) }, 1.6)),
    -- The last one is down; the boss comes; the boss is down; the light that leads up. The first
    -- and the third are parts of the same piece, "Epic Sting 4".
    cleared = sound(asset(1846710931), 0.45, 1, ALL_OVER),
    bossRises = sound(asset(9113985604), 0.9, 0.75, ALL_OVER), -- "Creature Roar Mix Of Animals Gate Creaks 1"
    bossBeaten = sound(asset(1846710911), 0.6, 1, ALL_OVER),
    lightRises = sound(BELL_TREE, 0.6, 0.8, { pitchJitter = 0, minDistance = 40, maxDistance = 260 }),
    -- A blessing taken ("Magic Glows Soft Clusters Of Chiming Hits 4"), and what they do in a
    -- fight: the wave, the leap from one machine to the next, the burst, and the blow that should
    -- have felled you.
    blessed = sound(asset(9116395089), 0.8, 1, ALL_OVER),
    wave = sound(AIRY_WHIP, 0.7, 1.1, { pitchJitter = 0.08, minDistance = 30, maxDistance = 200, cut = 0.8 }),
    leap = sound(SPARKS, 0.45, 1.4, close(nil, 0.5)),
    burst = sound(FIRE_BURST, 0.7, 1.1, { pitchJitter = 0.12, minDistance = 25, maxDistance = 200, cut = 1 }),
    notYet = sound(WARM_CHORD, 1, 1.2, ALL_OVER),
    -- What a boss's twist does: the floor burns, its armour closes ("Anvil Hit Sharp Metallic
    -- Clanks Bouncing 6") and breaks ("Metal Crash" 4 and 2), the stones run out.
    burns = sound(FIRE_WHOOSH, 0.8, 0.9, { pitchJitter = 0.08, minDistance = 40, maxDistance = 240, cut = 5 }),
    closes = sound(asset(9113132828), 0.8, 0.7, ROOM),
    breaks = sound(
        asset(9116546593),
        0.9,
        1.1,
        { others = { asset(9116546326) }, minDistance = 40, maxDistance = 260, cut = 3 }
    ),
    quake = sound(LOOSE_ROCKS, 1, 0.7, ROOM),
})

-- The swordswoman of its third floor (client DuelistActor): the Warden's blades and stone at a
-- lighter pitch, and the swings of your own sword a little deeper.
local function duelist(id: string, volume: number, pitch: number, cut: number, others: Many?, lead: number?): Sound
    return sound(id, volume, pitch, {
        pitchJitter = 0.07,
        minDistance = 30,
        maxDistance = 220,
        even = true,
        others = others,
        lead = lead,
        cut = cut,
    })
end
Sfx.duelist = table.freeze({
    -- She steps out of the stone; the sword drawn back; the glint before it comes.
    wakes = duelist(ROCK_SMASH, 1, 1.15, 3, { ROCK_CRACK }, 0.1),
    draws = duelist(ROBE_PASS, 0.35, 1.7, 0.6, nil, 0.5),
    glint = duelist(SHING, 0.5, 1.35, 0.9, SHING_MORE, 0.1),
    cuts = duelist(asset(9126013644), 1.1, 0.85, 0.8, { asset(9126012986), asset(9119750447) }, 0.08),
    thrusts = duelist(WHOOSH_THUD, 0.9, 1.25, 0.8, nil, 0.12),
    -- Off the ground, down again, and away.
    leaps = duelist(GUST, 0.7, 1.8, 1.2, GUST_MORE, 0.3),
    lands = duelist(ROCK_SMASH, 1.2, 0.95, 2.4, { ROCK_CRACK }, 0.08),
    dances = duelist(AIRY_WHIP, 0.8, 1.15, 0.9, nil, 0.2),
    -- Your blade on her, hers on you, and what she takes from it.
    struck = duelist(STRUCK, 0.7, 1.15, 0.9, STRUCK_MORE),
    heals = duelist(XP_BELL, 0.35, 0.8, 1),
    step = sound(ROCK_IMPACT, 0.1, 1.5, { pitchJitter = 0.12, minDistance = 14, maxDistance = 90, cut = 0.25 }),
    -- She turns back to stone.
    ends = duelist(ROCK_CRACK, 0.9, 0.5, 4),
})

-- The Scrap King of its first floor (client KingActor): scrap, stone and a voice like a boiler.
local HAMMERED: Many = { asset(9125670024) }
local function king(id: string, volume: number, pitch: number, cut: number, others: Many?, lead: number?): Sound
    return sound(id, volume, pitch, {
        pitchJitter = 0.08,
        minDistance = 34,
        maxDistance = 240,
        others = others,
        lead = lead,
        cut = cut,
    })
end
Sfx.king = table.freeze({
    -- He wakes, and he roars before the worst of what he does.
    wakes = king(SENTINEL_ROAR, 1, 0.55, 4),
    roars = king(SCAVENGER_SCREECH, 0.8, 0.5, 2),
    -- He draws back, swings, comes down, digs in, slides and stops.
    draws = king(METAL_GROAN, 0.45, 0.8, 1.2),
    swings = king(WHOOSH, 0.9, 0.6, 1),
    lands = king(ROCK_IMPACT, 1, 0.55, 2),
    crashes = king(asset(9116675967), 0.7, 0.7, 1.6, HAMMERED),
    slides = king(BOULDER, 0.8, 1.1, 1.6),
    -- A fist set down as he walks, and the robe after it.
    fist = sound(ROCK_IMPACT, 0.3, 0.7, { pitchJitter = 0.1, minDistance = 18, maxDistance = 130, cut = 0.6 }),
    drags = sound(CHAINS, 0.16, 0.7, { pitchJitter = 0.15, minDistance = 14, maxDistance = 100, cut = 0.9 }),
    struck = king(asset(9116675967), 0.35, 1.3, 0.5, HAMMERED),
    -- One of the sleepers climbs out of the robe.
    climbs = king(SCAVENGER_SCREECH, 0.5, 1.5, 1),
    falls = king(METAL_GROAN, 0.9, 0.5, 4),
})

-- The Two Sentinels of its second room (client SentinelActor): stone on stone, a long blade through
-- the air, and the ring of the shield.
local function sentinel(id: string, volume: number, pitch: number, cut: number, others: Many?): Sound
    return sound(id, volume, pitch, {
        pitchJitter = 0.08,
        minDistance = 28,
        maxDistance = 220,
        others = others,
        cut = cut,
    })
end
Sfx.sentinels = table.freeze({
    wakes = sentinel(ROCK_CRACK, 0.9, 0.7, 3),
    roars = sentinel(SENTINEL_ROAR, 0.55, 0.8, 1.6),
    draws = sentinel(METAL_GROAN, 0.25, 1.3, 0.8),
    swings = sentinel(WHOOSH, 0.9, 0.75, 0.9),
    lands = sentinel(ROCK_IMPACT, 1, 0.7, 1.8),
    crashes = sentinel(asset(9116675967), 0.6, 0.9, 1.4, HAMMERED),
    slides = sentinel(BOULDER, 0.7, 1.4, 1.2),
    struck = sentinel(ROCK_IMPACT, 0.35, 1.4, 0.4),
    -- A foot set down.
    step = sound(ROCK_IMPACT, 0.22, 0.95, { pitchJitter = 0.1, minDistance = 16, maxDistance = 110, cut = 0.4 }),
    -- Your blow lands on the shield, and a charged one knocks it aside.
    guards = sentinel(SHIELD_CLANG, 0.8, 0.85, 0.8),
    opens = sentinel(SHIELD_CLANG, 1.1, 0.6, 1.6, HAMMERED),
    falls = sentinel(ROCK_CRACK, 1, 0.5, 4),
})

-- What a place of the dungeon sounds like while nothing else is going on: loops without end,
-- and things heard from far off now and then.
export type AirLoop = { id: string, volume: number, pitch: number }
export type Far = { sound: Sound, every: number, away: number }
export type Air = { loops: { AirLoop }, far: { Far } }

local function far(id: string, volume: number, pitch: number, others: Many?): Sound
    return sound(id, volume, pitch, { others = others, pitchJitter = 0.12, minDistance = 40, maxDistance = 400 })
end
local air: { [string]: Air } = {
    Foundry = {
        loops = {
            { id = asset(9112839913), volume = 0.16, pitch = 0.85 }, -- "Oil Refinery Ambience 2": burners, 37 s
            { id = asset(9112780462), volume = 0.2, pitch = 0.8 }, -- "Fireplace Constant Burning Flame 4", 43 s
            { id = LOW_RUMBLE, volume = 0.25, pitch = 0.9 },
        },
        far = {
            -- "Metal Impact Railroad Hammer 1", and one more.
            { sound = far(asset(9116675967), 0.35, 0.75, { asset(9125670024) }), every = 7, away = 130 },
            { sound = far(asset(9116495722), 0.25, 0.8), every = 17, away = 110 }, -- "Medium Pressure Air Release 2"
            { sound = far(CHAINS, 0.3, 0.7, { CHAIN_RUNNING }), every = 23, away = 110 },
            { sound = far(asset(9116637008), 0.3, 0.8), every = 37, away = 140 }, -- "Metal Groans 1"
        },
    },
    Drowned = {
        loops = {
            { id = asset(9120505513), volume = 0.3, pitch = 0.9 }, -- "Water Cave Trickle Very Thin 3", 27 s
            { id = asset(9114228832), volume = 0.12, pitch = 0.8 }, -- "Eerie Wind Constant 2", 36 s
        },
        far = {
            { sound = far(METAL_GROAN, 0.3, 0.55), every = 23, away = 140 },
            { sound = far(LOOSE_ROCKS, 0.25, 0.7), every = 29, away = 110 },
        },
    },
    Giants = {
        loops = {
            { id = asset(9114625745), volume = 0.2, pitch = 0.85 }, -- "Gods Wind Spooky Eerie 2", 66 s
            { id = asset(9113286969), volume = 0.12, pitch = 0.85 }, -- "Barstow Wind Light Blustery Low Howl 2"
        },
        far = {
            { sound = far(ROCK_CRACK, 0.3, 0.55), every = 21, away = 130 },
            { sound = far(BOULDER, 0.35, 0.6), every = 33, away = 150 },
        },
    },
}
Sfx.dungeonAir = table.freeze(air)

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

-- A list of recordings, each once, and what puts one and all those of a sound into it.
local function collection(): ({ string }, (id: string) -> (), (s: Sound) -> ())
    local ids: { string } = {}
    local function add(id: string)
        if table.find(ids, id) == nil then
            table.insert(ids, id)
        end
    end
    local function addSound(s: Sound)
        add(s.id)
        local others: { string } = s.others or {}
        for _, id in others do
            add(id)
        end
    end
    return ids, add, addSound
end

-- Every recording heard in the sanctuary, Echo's among them, each once.
function Sfx.sanctuaryRecordings(): { string }
    local ids, add, addSound = collection()
    for _, s in Sfx.sanctuary :: any do
        addSound(s)
    end
    for _, s in Sfx.echo :: any do
        addSound(s)
    end
    for _, water in Sfx.sanctuaryWater :: any do
        add(water.id)
    end
    return ids
end

-- Every recording heard on the Warden's field, each once.
function Sfx.wardenRecordings(): { string }
    local ids, add, addSound = collection()
    for _, s in Sfx.warden :: any do
        addSound(s)
    end
    for _, passing in Sfx.wardenField do
        addSound(passing.sound)
    end
    addSound(Sfx.wardenRiser.sound)
    for _, wind in Sfx.wardenWind do
        add(wind.id)
    end
    add(Sfx.wardenDread.id)
    add(Sfx.wardenHeart.id)
    return ids
end

-- The number of the recording behind an id.
function Sfx.numberOf(id: string): number
    return tonumber(string.match(id, "%d+")) or 0
end

-- How to play one recording of a sound: its volume, and how far into it to start. `roll` (a random
-- number from 0 to 1) picks one if it holds more than one take.
function Sfx.playing(s: Sound, id: string, roll: number?): (number, number)
    local number = Sfx.numberOf(id)
    local lead = s.lead
    return if s.even then s.volume * Recordings.gain(number) else s.volume,
        if lead ~= nil then Recordings.startFor(number, lead, roll) else 0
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
