--!strict

--[[
    The Salvager, who hands out the expeditions in the Camp and sells his weekly goods: the
    short things he calls out as you come and go, and how his head and his brass arm move. Pure:
    tested in Lune.
]]

local Expeditions = require("./Expeditions")

type TemplateId = Expeditions.TemplateId

-- What he has for you as you walk up: nothing yet (the Grove still sleeps), your pay, jobs you
-- haven't taken, jobs you are still on, or nothing more today.
export type Mood = "Closed" | "Pay" | "New" | "Busy" | "Over"

local met: { [Mood]: { string } } = {
    Closed = { "No work while the Grove's asleep. Go and wake the Groundskeeper first." },
    Pay = {
        "You've the look of somebody who's done. Come and get your pay.",
        "Done already? Then I owe you something.",
    },
    New = {
        "There's work today, if you want it.",
        "Fresh jobs on the wall. Take your pick.",
        "Ah, there you are. The valley broke a few more things.",
    },
    Busy = { "Still at it? Good. Things worth finding are never on top." },
    Over = {
        "That's the lot for today. Come back tomorrow.",
        "No more work today. The jars are still for sale, mind.",
    },
}

local taken: { [TemplateId]: { string } } = {
    Salvage = {
        "Bring a bag. And if it ticks, put it down.",
        "If it glints, it's mine. If it moves, it's yours.",
    },
    Purge = {
        "They'll be cross. They're always cross. Go in swinging.",
        "Leave me a cog or two, if you can.",
    },
    Restore = {
        "Those old lines want mending, not hitting. Mostly.",
        "When the light runs across, look up. It's worth it.",
    },
}

local paid: { string } = {
    "There's your pay. Count it. I would.",
    "Good work. The river thanks you. So do I.",
    "Back in one piece? Then that's two good things today.",
}

local sold: { string } = {
    "Rub it in along the edge. Not with your thumb.",
    "Heavy bags in, one small jar out. A fair trade.",
    "It suits you. I'd say that anyway, but it does.",
}

local Salvager = {}

Salvager.met = met
Salvager.taken = taken
Salvager.paid = paid
Salvager.sold = sold

-- He sees you from this near (studs), and calls out to you when you come this near. The next
-- time not before this many seconds have passed.
Salvager.SeesAt, Salvager.CallsAt, Salvager.CallsAgain = 34, 20, 150
-- How far his head turns to a side, and up or down (degrees).
Salvager.HeadTurn, Salvager.HeadNod = 32, 14

-- One of the lines, another one every day.
function Salvager.pick(lines: { string }, day: number): string
    return lines[day % #lines + 1]
end

-- How long a line stays over his head.
function Salvager.secondsFor(line: string): number
    return 1.8 + #line / 17
end

export type JobStatus = "New" | "Taken" | "Ready" | "Paid"

function Salvager.moodOf(isUnlocked: boolean, statuses: { JobStatus }): Mood
    if not isUnlocked then
        return "Closed"
    elseif table.find(statuses, "Ready") ~= nil then
        return "Pay"
    elseif table.find(statuses, "New") ~= nil then
        return "New"
    end
    return if table.find(statuses, "Taken") ~= nil then "Busy" else "Over"
end

--[[
    How far his forearm is turned at the elbow, `seconds` after he began to wave (degrees, to
    the side): two easy waves that swell and die away. Before and after it, 0.
]]
Salvager.WaveSeconds = 2.4
function Salvager.wave(seconds: number): number
    local part = seconds / Salvager.WaveSeconds
    if part <= 0 or part >= 1 then
        return 0
    end
    return math.sin(part * math.pi) ^ 2 * math.sin(part * math.pi * 5) * 24
end

-- How far the bell hangs from straight down, `seconds` after it was struck (degrees).
Salvager.BellSeconds = 5
function Salvager.bell(seconds: number): number
    if seconds <= 0 or seconds >= Salvager.BellSeconds then
        return 0
    end
    local left = 1 - seconds / Salvager.BellSeconds
    return math.sin(seconds * 5.2) * 26 * left * left
end

return table.freeze(Salvager)
