--!strict

--[[
    Echo's ability "Ancient Resonance" (GDD v2): when it tells you that something hidden is
    near. Pure: tested in Lune. What there is to feel, and what the owl does, is client
    EchoFinds.

    It calls for the nearest thing within reach, more often the nearer you get. If you take no
    notice of it, it leaves you alone for longer and longer; getting nearer makes it keen again.
]]

-- What it remembers of one hidden thing: the nearest you have been to it since it last called,
-- and how often it has called without your getting any nearer.
type Heed = { nearest: number, ignored: number }

export type Memory = {
    heeds: { [string]: Heed },
    -- What it feels now, when it last called, and when it may call again (seconds, on the
    -- caller's clock).
    key: string?,
    calledAt: number,
    nextAt: number,
}

local EchoSense = {}

-- How far away it can feel something (studs), and how near is near enough to see it yourself.
EchoSense.Reach = 110
EchoSense.Here = 9
-- Seconds between calls, close by and at the end of its reach.
local OFTEN, SELDOM = 6, 14
-- You have taken notice if you are this much nearer (studs).
local NEARER = 8
-- Each call you take no notice of makes the next wait this much longer, up to this much.
local PATIENCE, MOST = 1.7, 8
-- Something new is not called for on the spot, but after this long.
local NOTICES = 1.5

function EchoSense.new(): Memory
    return { heeds = {}, key = nil, calledAt = -math.huge, nextAt = 0 }
end

-- Seconds until it calls again.
function EchoSense.wait(distance: number, ignored: number): number
    local share = math.clamp(distance / EchoSense.Reach, 0, 1)
    return (OFTEN + (SELDOM - OFTEN) * share) * math.min(PATIENCE ^ ignored, MOST)
end

--[[
    Whether it calls now. `key` names the nearest hidden thing, or is nil if there is none;
    `distance` is how far off it is (studs).
]]
function EchoSense.calls(memory: Memory, key: string?, distance: number, now: number): boolean
    if key == nil or distance > EchoSense.Reach then
        return false
    end
    local heed = memory.heeds[key]
    if heed == nil then
        heed = { nearest = distance, ignored = 0 }
        memory.heeds[key] = heed
    end
    if key ~= memory.key then
        memory.key = key
        local since = if heed.ignored > 0 then EchoSense.wait(distance, heed.ignored - 1) else OFTEN
        memory.nextAt = math.max(now + NOTICES, memory.calledAt + since)
    end
    if distance < heed.nearest - NEARER then
        -- You are on your way.
        heed.nearest, heed.ignored = distance, 0
        memory.nextAt = math.min(memory.nextAt, memory.calledAt + EchoSense.wait(distance, 0))
    end
    if now < memory.nextAt or distance <= EchoSense.Here then
        return false
    end
    memory.calledAt = now
    memory.nextAt = now + EchoSense.wait(distance, heed.ignored)
    heed.ignored += 1
    return true
end

return table.freeze(EchoSense)
