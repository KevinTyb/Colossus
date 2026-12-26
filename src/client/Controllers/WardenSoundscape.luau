--!strict

--[[
    What the Warden's field sounds like while nothing else is going on: the wind of the
    tornado round it, which never blows evenly, and what comes out of the dark now and
    then: a gust going past, thunder far off, the hand's chains straining, something that
    might be a voice. What they are is Sfx.wardenWind and Sfx.wardenField; the thunder of
    a flash you see is WardenArenaController's.

    Heard on this screen only. All of it grows with the fight (`fury`, 0 to 1).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Recordings = require(Config:WaitForChild("Recordings"))
local Sfx = require(Config:WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

-- The wind swells and sinks by this much either way, over about this long (seconds); and
-- its pitch goes a little with it.
local SWELL, SWELL_SECONDS = 0.35, 7
local PITCH_SWELL = 0.07
-- How much louder it is as a gust goes past, and how quickly that comes and goes.
local GUST_SWELL, GUST_RISE, GUST_FALL = 0.8, 0.9, 2.2
-- Nothing comes out of the dark while the wind is held below this share of itself.
local HELD = 0.5

export type Scape = {
    loops: { Sound },
    -- What makes a volume of 1 as loud for one as for another.
    gains: { number },
    -- When each of Sfx.wardenField is next heard (by `clock`).
    due: { number },
    clock: number,
    -- When the last gust went past.
    gustAt: number,
    rng: Random,
}

local WardenSoundscape = {}

local function lerp(a: number, b: number, k: number): number
    return a + (b - a) * k
end

-- Seconds until something is heard again.
local function wait(rng: Random, passing: Sfx.Passing, fury: number): number
    return lerp(passing.slow, passing.fast, fury) * rng:NextNumber(0.65, 1.35)
end

-- Starts it, silent. It ends with `parent`.
function WardenSoundscape.build(parent: Instance): Scape
    local rng = Random.new()
    local loops: { Sound }, gains: { number } = {}, {}
    for i, wind in Sfx.wardenWind do
        loops[i] = SoundPlayer.loop(wind.id, wind.pitch, parent)
        gains[i] = Recordings.gain(Sfx.numberOf(wind.id))
    end
    local due: { number } = {}
    for i, passing in Sfx.wardenField do
        due[i] = wait(rng, passing, 0) * rng:NextNumber(0.3, 1)
    end
    return { loops = loops, gains = gains, due = due, clock = 0, gustAt = -100, rng = rng }
end

-- How much of a gust is going past now, 0 to 1.
local function gustNow(scape: Scape): number
    local since = scape.clock - scape.gustAt
    return if since < GUST_RISE
        then math.max(since, 0) / GUST_RISE
        else math.max(1 - (since - GUST_RISE) / GUST_FALL, 0)
end

--[[
    Moves it on by `dt`. `loud` (0 to 1) is how much of it is let through (it fades in, dies
    with the storm, and is held during his scenes). `eye` is where you hear it from, and
    `hand` which way the giant hand stands. Returns how hard it blows this moment (about 1),
    for what drifts in it.
]]
function WardenSoundscape.update(
    scape: Scape,
    dt: number,
    fury: number,
    storm: boolean,
    loud: number,
    eye: Vector3,
    hand: Vector3
): number
    scape.clock += dt
    local gust = gustNow(scape)
    local breath = math.noise(scape.clock / SWELL_SECONDS, 3.7) * 2
    local swell = 1 + SWELL * math.clamp(breath, -1, 1) + GUST_SWELL * gust
    for i, wind in Sfx.wardenWind do
        local loop = scape.loops[i]
        loop.Volume = lerp(wind.least, wind.most, fury) * scape.gains[i] * swell * loud
        loop.PlaybackSpeed = wind.pitch * (1 + PITCH_SWELL * (swell - 1))
    end
    if loud < HELD then
        return swell
    end
    for i, passing in Sfx.wardenField do
        if scape.clock < scape.due[i] then
            continue
        end
        scape.due[i] = scape.clock + wait(scape.rng, passing, fury)
        if storm and passing.phase == 1 or not storm and passing.phase == 2 then
            continue
        end
        local angle = scape.rng:NextNumber(0, math.pi * 2)
        local way = if passing.hand
            then (hand + Vector3.new(scape.rng:NextNumber(-0.5, 0.5), 0.5, 0)).Unit
            else Vector3.new(math.cos(angle), 0.15, math.sin(angle))
        SoundPlayer.play(passing.sound, eye + way * passing.away, lerp(0.7, 1, fury) * loud)
        if passing.gust then
            scape.gustAt = scape.clock
        end
    end
    return swell
end

return WardenSoundscape
