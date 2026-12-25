--!strict

--[[
    How loud the recordings the Warden uses really are, so that they can be set against each
    other by number: some of Roblox's library is fifty times quieter than the rest.

    Measured in Studio on 25 Dec 2026 from the recordings themselves
    (AudioPlayer:GetWaveformAsync). `level` is the loudness over the whole recording (RMS),
    `peak` about how many seconds in its loudest half second is (nil: it hits at once), and
    `seconds` how long it really is.
]]

export type Recording = { level: number, peak: number?, seconds: number }

local Recordings = {}

-- What a volume of 1 sounds like: about as loud as the Restorer's Blade's old whoosh.
local REFERENCE = 0.1
-- A quiet recording is mostly silence between sharp sounds, which are louder than its level
-- says, so it is only brought this much of the way up.
local SHARE = 0.75
-- Roblox plays nothing louder than a volume of 10.
local MOST = 10

local measured: { [number]: Recording } = {
    -- Lightning and thunder.
    [9116282791] = { level = 0.064, peak = 2.3, seconds = 9.48 },
    [9120016256] = { level = 0.054, peak = 1.1, seconds = 7.44 },
    [9120012454] = { level = 0.045, peak = 2.7, seconds = 9.88 },
    [9126068434] = { level = 0.043, peak = 0.5, seconds = 4.59 },
    [9120016483] = { level = 0.039, peak = 1.2, seconds = 8.96 },
    [9120018313] = { level = 0.038, peak = 2.1, seconds = 9.3 },
    [9120020146] = { level = 0.027, peak = 1, seconds = 8.27 },
    [9120017350] = { level = 0.021, peak = 1, seconds = 9.77 },
    [9120020849] = { level = 0.089, peak = 7.8, seconds = 9.09 },
    -- Electric.
    [9116276946] = { level = 0.144, seconds = 1.55 },
    [9116281103] = { level = 0.062, peak = 1.1, seconds = 3.94 },
    [9114469342] = { level = 0.051, peak = 4.8, seconds = 6.67 },
    -- Gusts.
    [9120749622] = { level = 0.084, peak = 0.7, seconds = 5.25 },
    [9120698415] = { level = 0.063, peak = 1.2, seconds = 5.62 },
    [9120697823] = { level = 0.055, peak = 1.3, seconds = 6.58 },
    [9120697982] = { level = 0.048, peak = 1.2, seconds = 6.24 },
    [9126236071] = { level = 0.032, peak = 3.9, seconds = 4.29 },
    [9125632814] = { level = 0.012, peak = 2.1, seconds = 5.47 },
    -- Swings.
    [9126229409] = { level = 0.146, seconds = 1.04 },
    [9126229280] = { level = 0.137, seconds = 1.45 },
    [9120704346] = { level = 0.093, peak = 0.6, seconds = 3.09 },
    [9120746010] = { level = 0.047, peak = 2, seconds = 2.95 },
    [9116398702] = { level = 0.047, seconds = 1.32 },
    [9113842873] = { level = 0.035, peak = 4.6, seconds = 6.33 },
    [9113077334] = { level = 0.03, peak = 1.2, seconds = 3.33 },
    [9126232192] = { level = 0.02, peak = 0.6, seconds = 2.3 },
    -- Blades.
    [9119072660] = { level = 0.21, seconds = 0.74 },
    [9119076600] = { level = 0.11, seconds = 1.77 },
    [9119750447] = { level = 0.056, seconds = 0.41 },
    [9126012986] = { level = 0.039, seconds = 0.47 },
    [9126013644] = { level = 0.029, seconds = 0.46 },
    [9113454278] = { level = 0.024, peak = 4.2, seconds = 6.36 },
    [9119752907] = { level = 0.015, peak = 0.8, seconds = 2.7 },
    -- Wings.
    [9120773999] = { level = 0.097, seconds = 1.5 },
    [9120771267] = { level = 0.087, peak = 0.4, seconds = 2.36 },
    [9120777676] = { level = 0.046, seconds = 1.97 },
    -- Impacts.
    [9118617344] = { level = 0.3, seconds = 1.08 },
    [9113220485] = { level = 0.174, peak = 9.2, seconds = 12.36 },
    [9114036511] = { level = 0.139, seconds = 1.3 },
    [9114224354] = { level = 0.121, peak = 0.9, seconds = 7.39 },
    [9125484743] = { level = 0.113, peak = 0.3, seconds = 5.33 },
    [9116546968] = { level = 0.097, peak = 0.5, seconds = 4.15 },
    [9118614998] = { level = 0.09, peak = 0.4, seconds = 4.81 },
    [9117876706] = { level = 0.079, peak = 0.4, seconds = 4.86 },
    [9119661511] = { level = 0.068, peak = 0.4, seconds = 4.71 },
    [9118585250] = { level = 0.015, peak = 0.3, seconds = 3.18 },
    [9118627630] = { level = 0.015, seconds = 0.79 },
    [9113506634] = { level = 0.011, seconds = 1.06 },
    [9116327951] = { level = 0.01, peak = 2.3, seconds = 3.17 },
    -- Fire.
    [9114429740] = { level = 0.102, peak = 1.4, seconds = 8.77 },
    [9114428740] = { level = 0.065, peak = 1, seconds = 3.99 },
    -- Voices.
    [9114628598] = { level = 0.134, seconds = 1.83 },
    [9126213744] = { level = 0.051, peak = 0.8, seconds = 2.97 },
    [9116454961] = { level = 0.025, peak = 2.2, seconds = 3.11 },
    [9118484986] = { level = 0.02, seconds = 1.67 },
    [9114037486] = { level = 0.019, peak = 3.1, seconds = 6.43 },
    -- Tearing, stone and glass.
    [9125611419] = { level = 0.234, peak = 1.3, seconds = 2.47 },
    [9114600644] = { level = 0.116, peak = 0.5, seconds = 10.9 },
    [9114220520] = { level = 0.078, peak = 10.8, seconds = 17.77 },
    [9125441795] = { level = 0.031, seconds = 0.78 },
    [9113540148] = { level = 0.009, peak = 2, seconds = 4.69 },
    [9113540369] = { level = 0.007, peak = 0.8, seconds = 3.48 },
    -- Chains and metal.
    [9113766302] = { level = 0.129, seconds = 1.36 },
    [9113762317] = { level = 0.108, peak = 0.5, seconds = 4.81 },
    [9113764228] = { level = 0.077, peak = 0.3, seconds = 3.79 },
    [9114792550] = { level = 0.027, peak = 1.9, seconds = 2.47 },
    [9116637795] = { level = 0.015, peak = 1.5, seconds = 7.18 },
    -- Loops.
    [9114625552] = { level = 0.071, seconds = 68.13 },
    [9112795583] = { level = 0.065, seconds = 122.5 },
    [9125742111] = { level = 0.058, seconds = 18.02 },
    [9112795463] = { level = 0.054, seconds = 106.32 },
    [9114226611] = { level = 0.05, seconds = 32.63 },
    [9114228311] = { level = 0.016, seconds = 38.91 },
    [9113203961] = { level = 0.015, seconds = 172.06 },
    [1839998022] = { level = 0.006, seconds = 94.06 },
}
table.freeze(measured)

-- What was measured of a recording (its asset number), if it was.
function Recordings.of(id: number): Recording?
    return (measured :: { [number]: Recording? })[id]
end

-- How much to turn a recording up or down so that the same volume sounds the same.
function Recordings.gain(id: number): number
    local recording = Recordings.of(id)
    return if recording ~= nil then math.min((REFERENCE / recording.level) ^ SHARE, MOST) else 1
end

-- Where to start it so that its loudest moment comes `lead` seconds later.
function Recordings.startFor(id: number, lead: number): number
    local recording = Recordings.of(id)
    local peak: number? = if recording ~= nil then recording.peak else nil
    return if peak ~= nil then math.max(peak - lead, 0) else 0
end

return table.freeze(Recordings)
