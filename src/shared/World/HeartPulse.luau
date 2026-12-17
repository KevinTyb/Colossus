--!strict

--[[
    The Luminous Heart's beat: every crystal in the Caverns brightens in time with it.
    A slow double beat ("lub-dub") then a rest, like a sleeping heart.
]]

local HeartPulse = {
    -- Seconds per beat.
    Period = 2.6,
    -- Brightness between beats, as a share of full (0 to 1).
    Rest = 0.35,
}

local function bump(phase: number, at: number, width: number): number
    local d = (phase - at) / width
    return math.exp(-d * d)
end

-- The brightness at time `t` (seconds), from Rest up to 1.
function HeartPulse.level(t: number): number
    local phase = (t % HeartPulse.Period) / HeartPulse.Period
    local beat = math.min(1, bump(phase, 0.12, 0.06) + 0.7 * bump(phase, 0.3, 0.06))
    return HeartPulse.Rest + (1 - HeartPulse.Rest) * beat
end

return table.freeze(HeartPulse)
