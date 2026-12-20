--!strict

--[[
    The valley's day, night and weather, worked out from the server's clock so every
    player in every server sees the same sky at the same moment, with nothing sent over
    the network. Pure maths, tested in Lune; WeatherController turns it into light.

    A full day takes DayMinutes of real time: most of it daylight, a shorter night.
    Weather comes in slots of WeatherSlotMinutes: each slot is either fair or rainy
    (about one in RainChance), and rain fades in and out at the slot's edges.
]]

local DayCycle = {}

DayCycle.DayMinutes = 24
-- Share of the cycle that is day (06:00 to 19:00); the rest is the night (19:00 to 06:00).
DayCycle.DayShare = 0.7
DayCycle.WeatherSlotMinutes = 6
DayCycle.RainChance = 0.22
-- Seconds rain takes to build up or clear at a slot's edge.
DayCycle.RainFadeSeconds = 45

-- The time of day (0 to 24, as Lighting.ClockTime) at a server time in seconds.
function DayCycle.clockAt(serverTime: number): number
    local cycle = DayCycle.DayMinutes * 60
    local phase = (serverTime % cycle) / cycle
    if phase < DayCycle.DayShare then
        return 6 + (phase / DayCycle.DayShare) * 13
    end
    local night = (phase - DayCycle.DayShare) / (1 - DayCycle.DayShare)
    return (19 + night * 11) % 24
end

local function smooth(edge0: number, edge1: number, x: number): number
    local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)
end

-- How much night it is at a time of day: 0 in daylight, 1 in the deep night, easing
-- through dusk (18:00 to 20:30) and dawn (05:00 to 07:00).
function DayCycle.nightAt(clock: number): number
    if clock >= 12 then
        return smooth(18, 20.5, clock)
    end
    return 1 - smooth(5, 7, clock)
end

-- How lit the wayside lanterns are at a clock time (0 to 1): they come on as the sun
-- goes down at the end of the sunset, well before full night, and go out after sunrise.
function DayCycle.lampsAt(clock: number): number
    if clock >= 12 then
        return smooth(18.1, 18.7, clock)
    end
    return 1 - smooth(5.9, 6.5, clock)
end

-- A steady pseudo-random number from 0 to 1 for a whole number (the weather slot).
function DayCycle.roll(slot: number): number
    local x = math.sin(slot * 12.9898 + 78.233) * 43758.5453
    return x - math.floor(x)
end

-- How hard it is raining at a server time: 0 (dry) to 1 (full rain).
function DayCycle.rainAt(serverTime: number): number
    local length = DayCycle.WeatherSlotMinutes * 60
    local slot = math.floor(serverTime / length)
    if DayCycle.roll(slot) >= DayCycle.RainChance then
        return 0
    end
    local into = serverTime - slot * length
    local fade = DayCycle.RainFadeSeconds
    return smooth(0, fade, into) * (1 - smooth(length - fade, length, into))
end

-- Wind strength in studs per second: a gentle breeze with slow gusts, stronger in rain.
function DayCycle.windAt(serverTime: number, rain: number): number
    local gust = math.sin(serverTime * 0.07) * 0.5 + math.sin(serverTime * 0.23 + 1.3) * 0.3
    return 9 + gust * 4 + rain * 12
end

return table.freeze(DayCycle)
