--!strict

--[[
    Going down into the dungeon with friends (docs 20-Dungeon.md): how they gather at the door,
    how much more the machines stand, and how somebody who has been felled gets up again.
    Pure: tested in Lune. The server (DungeonService, Downed) carries it out.
]]

local Party = {}

-- As many as can go down together, and how near the door whoever wants to come has to be.
Party.Most, Party.Near = 4, 30
-- So long whoever wants to go down waits for the others (seconds).
Party.GatherSeconds = 12
-- What the door says while they gather (attributes): the first one's UserId and name, when they
-- go (server time), and how many come.
Party.Leader, Party.LeaderName, Party.Goes, Party.Count = "Leader", "LeaderName", "Goes", "Count"
-- Once one of them is through a gate, the rest are brought after them in so many seconds.
Party.FollowSeconds = 10

-- Whoever is felled while a friend still stands lies there: the attribute of their character, and
-- the tag that shows it on every screen.
Party.Down = "DungeonDown"
-- A friend helps them up: for so many seconds, from so near, with this share of their health.
Party.HelpSeconds, Party.HelpReach, Party.HelpShare = 2.5, 9, 0.4
-- And nothing hurts them for so long.
Party.UpSeconds = 2

-- Each further one makes the machines last so much longer. (They don't strike harder.)
local EACH = 0.65
-- How likely a boss goes for the nearest of them.
local NEAREST = 0.65

function Party.health(count: number): number
    return 1 + EACH * (math.clamp(count, 1, Party.Most) - 1)
end

-- Whom a boss goes for next, from how far away each of them is: mostly the nearest, sometimes
-- another one. Its number in the list, or nil if nobody stands. `roll` is in [0, 1).
function Party.pick(distances: { number }, roll: number): number?
    local nearest: number? = nil
    for i, distance in distances do
        if nearest == nil or distance < distances[nearest] then
            nearest = i
        end
    end
    if nearest == nil or #distances == 1 or roll < NEAREST then
        return nearest
    end
    local others = #distances - 1
    local other = math.min(math.floor((roll - NEAREST) / (1 - NEAREST) * others) + 1, others)
    return if other >= nearest then other + 1 else other
end

return table.freeze(Party)
