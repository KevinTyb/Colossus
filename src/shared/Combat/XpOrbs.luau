--!strict

--[[
    XP orbs: a defeated enemy bursts into small orbs of XP that float to the player
    once they come close, the way experience floats to you in many games. Each player
    who helped gets their own orbs, which only they can see and collect.

    Pure rules; the server keeps the orbs and checks every pickup.
]]

export type Orb = {
    id: number,
    owner: number,
    value: number,
    position: { x: number, y: number, z: number },
    expiresAt: number,
}

export type CollectFailReason = "NotYours" | "TooFar" | "Expired"

local XpOrbs = {}

-- Orbs start flying to the player inside this range (client side).
XpOrbs.MagnetRange = 16
-- The server accepts a pickup this far from the orb, allowing for lag and the flight.
XpOrbs.CollectRange = 28
-- Uncollected orbs fade after this long.
XpOrbs.LifetimeSeconds = 300
XpOrbs.MaxOrbs = 6
XpOrbs.MinOrbValue = 3

-- Splits an XP amount into a few orbs that add up to it exactly, larger ones first.
function XpOrbs.split(total: number): { number }
    if total < 1 then
        return {}
    end
    local count = math.clamp(math.floor(total / XpOrbs.MinOrbValue), 1, XpOrbs.MaxOrbs)
    local base = math.floor(total / count)
    local extra = total - base * count
    local values: { number } = {}
    for i = 1, count do
        table.insert(values, base + (if i <= extra then 1 else 0))
    end
    return values
end

function XpOrbs.canCollect(orb: Orb, userId: number, distance: number, now: number): (boolean, CollectFailReason?)
    if orb.owner ~= userId then
        return false, "NotYours"
    end
    if now >= orb.expiresAt then
        return false, "Expired"
    end
    if distance ~= distance or distance > XpOrbs.CollectRange then
        return false, "TooFar"
    end
    return true, nil
end

return table.freeze(XpOrbs)
