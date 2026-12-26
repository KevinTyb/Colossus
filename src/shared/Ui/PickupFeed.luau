--!strict

--[[
    The short lines that show what you just gained, such as "Iron  +3  312 / 500".

    The lines come from comparing what you hold now with what you held before, so every way
    of gaining something shows the same way. Gaining more of the same thing while its line is
    still up adds to that line. Pure timing logic; the HUD passes in the clock.
]]

local Items = require("../Config/Items")

export type Line = {
    id: Items.ItemId,
    gained: number,
    total: number,
    -- When it was last added to.
    at: number,
}

export type Feed = {
    -- What was held last time. Nil until the first state: loading in isn't gaining.
    known: { [Items.ItemId]: number }?,
    lines: { Line },
}

local PickupFeed = {}

PickupFeed.HoldSeconds = 3.5
PickupFeed.MaxLines = 4

function PickupFeed.new(): Feed
    return { known = nil, lines = {} }
end

local function lineOf(feed: Feed, id: Items.ItemId): Line?
    for _, line in feed.lines do
        if line.id == id then
            return line
        end
    end
    return nil
end

-- Takes in what the player holds now. Returns true if any line is new or has changed.
function PickupFeed.update(feed: Feed, inventory: { [Items.ItemId]: number }, now: number): boolean
    local known = feed.known
    feed.known = table.clone(inventory)
    if known == nil then
        return false
    end
    local changed = false
    for _, id: Items.ItemId in Items.order do
        local total = inventory[id] or 0
        local gained = total - (known[id] or 0)
        local line = lineOf(feed, id)
        if gained > 0 then
            changed = true
            if line ~= nil then
                line.gained += gained
                line.total = total
                line.at = now
            else
                table.insert(feed.lines, { id = id, gained = gained, total = total, at = now })
            end
        elseif gained < 0 and line ~= nil then
            -- Spent while its line is up: the count stays right.
            line.total = total
            changed = true
        end
    end
    while #feed.lines > PickupFeed.MaxLines do
        table.remove(feed.lines, 1)
    end
    return changed
end

-- Takes away the lines that have been up long enough. Returns true if any went.
function PickupFeed.expire(feed: Feed, now: number): boolean
    local gone = false
    for i = #feed.lines, 1, -1 do
        if now - feed.lines[i].at >= PickupFeed.HoldSeconds then
            table.remove(feed.lines, i)
            gone = true
        end
    end
    return gone
end

return table.freeze(PickupFeed)
