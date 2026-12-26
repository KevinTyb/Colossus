--!strict

--[[
    The rules of the expedition board (jobs: Config/Expeditions). Pure: tested in Lune.

    - Every day the board has one job of each kind. Which ones follows from the date alone, so
      every player on every server has the same three, and each is in another place.
    - A job is taken at the board, done in the valley, and paid at the board again.
    - A job you have taken can still be finished the day after. One that is finished waits for
      you as long as it takes.
    - One job of a kind at a time, and each day's job only once.

    Days turn at midnight UTC.
]]

local Areas = require("../World/Areas")
local Colossi = require("../Config/Colossi")
local Enemies = require("../Config/Enemies")
local Expeditions = require("../Config/Expeditions")
local Restoration = require("../Restoration/Restoration")

type TemplateId = Expeditions.TemplateId
type Job = Expeditions.Job

-- A job a player has taken, as saved.
export type Taken = {
    -- The job, and the day it was on the board.
    id: string,
    day: number,
    count: number,
    -- The pieces found or pylons mended, by their number (as text: saves want text keys).
    spots: { [string]: boolean },
    paid: boolean,
}

export type State = {
    tokens: number,
    -- How many expeditions this player has finished, ever.
    finished: number,
    jobs: { [TemplateId]: Taken },
}

export type Status = "New" | "Taken" | "Ready" | "Paid"

-- What hangs on the board for a player now.
export type View = {
    job: Job,
    day: number,
    status: Status,
    count: number,
}

local SECONDS_PER_DAY = 86400
-- A job can be finished this many days after its own.
local GRACE_DAYS = 1
local MAX_TOKENS = 99999
-- After this many days the jobs come round in the same order again.
local ROUND_DAYS = 60

type Jobs = { [TemplateId]: Job }

--[[
    The jobs of a whole round. Each day every kind hangs up the job that has been away the
    longest, as long as nobody else is sent there that day. The fights choose first, because
    they have the fewest places to go.
]]
local function makeRound(): { Jobs }
    local round: { Jobs } = {}
    local last: { [string]: number } = {}
    local choosing: { TemplateId } = { "Purge", "Restore", "Salvage" }
    for day = 1, ROUND_DAYS do
        local jobs: Jobs = {}
        local used: { [Areas.AreaId]: boolean } = {}
        for _, id: TemplateId in choosing do
            local best: Job? = nil
            for _, entry in Expeditions.pools[id] do
                if not used[entry.area] and (best == nil or (last[entry.id] or 0) < (last[best.id] or 0)) then
                    best = entry
                end
            end
            assert(best ~= nil, "every kind has more places than the others can take")
            used[best.area] = true
            last[best.id] = day
            jobs[id] = best
        end
        table.insert(round, table.freeze(jobs))
    end
    return round
end

local round = makeRound()

-- The Colossus whose awakening opens the board: it hangs the jobs there.
local OPENED_BY: Colossi.ColossusId = "Groundskeeper"
local PYLONS: TemplateId = "Restore"

local ExpeditionBoard = {}

ExpeditionBoard.MaxTokens = MAX_TOKENS
ExpeditionBoard.OpenedBy = OPENED_BY

function ExpeditionBoard.isUnlocked(restoration: Restoration.RestorationState): boolean
    return Restoration.isAwakened(restoration, OPENED_BY)
end

function ExpeditionBoard.new(): State
    return { tokens = 0, finished = 0, jobs = {} }
end

-- The number of the day at `unix` (seconds). `extra` days more, for testing.
function ExpeditionBoard.dayAt(unix: number, extra: number?): number
    return math.floor(unix / SECONDS_PER_DAY) + math.floor(extra or 0)
end

-- Seconds until the next jobs are put up.
function ExpeditionBoard.secondsLeft(unix: number): number
    return SECONDS_PER_DAY - unix % SECONDS_PER_DAY
end

-- That day's jobs.
function ExpeditionBoard.jobsOn(day: number): Jobs
    return round[day % ROUND_DAYS + 1]
end

--[[
    Which of its area's spots a job uses that day, in order. With more spots than it needs,
    another handful each day.
]]
function ExpeditionBoard.spotsOn(entry: Job, day: number): { number }
    local set = Expeditions.spotsOf(entry)
    if set == nil then
        return {}
    end
    local total = #set.spots
    local left: { number } = {}
    for i = 1, total do
        table.insert(left, i)
    end
    -- A small scramble of the day, the same on every machine.
    local seed = (day * 7919 + #entry.id * 31) % 2147483647
    local chosen: { number } = {}
    for _ = 1, math.min(entry.amount, total) do
        seed = (seed * 16807 + 11) % 2147483647
        table.insert(chosen, table.remove(left, seed % #left + 1) :: number)
    end
    table.sort(chosen)
    return chosen
end

-- What hangs on the board for this player, of this kind.
function ExpeditionBoard.view(state: State, id: TemplateId, today: number): View
    local taken: Taken? = state.jobs[id]
    if taken ~= nil then
        local entry = Expeditions.find(taken.id)
        if entry ~= nil then
            local status: Status? = nil
            if taken.paid then
                status = if taken.day >= today then "Paid" else nil
            elseif taken.count >= entry.amount then
                status = "Ready"
            elseif taken.day >= today - GRACE_DAYS then
                status = "Taken"
            end
            if status ~= nil then
                return { job = entry, day = taken.day, status = status, count = taken.count }
            end
        end
    end
    return { job = ExpeditionBoard.jobsOn(today)[id], day = today, status = "New", count = 0 }
end

-- Takes today's job of this kind. No if there is one on already, or today's is done.
function ExpeditionBoard.take(state: State, id: TemplateId, today: number): boolean
    local view = ExpeditionBoard.view(state, id, today)
    if view.status ~= "New" then
        return false
    end
    state.jobs[id] = { id = view.job.id, day = today, count = 0, spots = {}, paid = false }
    return true
end

-- The job of this kind that is being worked on, or nil.
local function working(state: State, id: TemplateId, today: number): (Job?, Taken?)
    local view = ExpeditionBoard.view(state, id, today)
    if view.status ~= "Taken" then
        return nil, nil
    end
    return view.job, state.jobs[id]
end

-- A machine that came from `area` went down. True if it counts for the job.
function ExpeditionBoard.defeated(state: State, enemy: Enemies.EnemyTypeId, area: Areas.AreaId?, today: number): boolean
    local entry, taken = working(state, "Purge", today)
    if entry == nil or taken == nil or entry.enemy ~= enemy or entry.area ~= area then
        return false
    end
    taken.count += 1
    return true
end

-- Whether this piece or pylon is still to be done for the job that is on.
function ExpeditionBoard.isOpen(state: State, id: TemplateId, spot: number, today: number): boolean
    local entry, taken = working(state, id, today)
    if entry == nil or taken == nil or taken.spots[tostring(spot)] == true then
        return false
    end
    return table.find(ExpeditionBoard.spotsOn(entry, taken.day), spot) ~= nil
end

-- Whether this pylon has been mended, by the job that hangs on the board now.
function ExpeditionBoard.isMended(state: State, area: Areas.AreaId, spot: number, today: number): boolean
    local view = ExpeditionBoard.view(state, PYLONS, today)
    local taken: Taken? = state.jobs[PYLONS]
    return view.status ~= "New" and taken ~= nil and view.job.area == area and taken.spots[tostring(spot)] == true
end

-- A piece was found or a pylon mended. True if it counts.
function ExpeditionBoard.complete(state: State, id: TemplateId, spot: number, today: number): boolean
    if not ExpeditionBoard.isOpen(state, id, spot, today) then
        return false
    end
    local taken = state.jobs[id]
    taken.spots[tostring(spot)] = true
    taken.count += 1
    return true
end

-- Hands in a finished job: marks it paid, adds its tokens, and says which job it was, so the
-- caller can give the rest.
function ExpeditionBoard.hand(state: State, id: TemplateId, today: number): Job?
    local view = ExpeditionBoard.view(state, id, today)
    if view.status ~= "Ready" then
        return nil
    end
    state.jobs[id].paid = true
    state.finished += 1
    state.tokens = math.min(state.tokens + view.job.pay.tokens, MAX_TOKENS)
    return view.job
end

function ExpeditionBoard.snapshot(state: State): State
    local jobs: { [TemplateId]: Taken } = {}
    for id: TemplateId, taken in state.jobs do
        local copy = table.clone(taken)
        copy.spots = table.clone(taken.spots)
        jobs[id] = copy
    end
    return { tokens = state.tokens, finished = state.finished, jobs = jobs }
end

local function whole(value: unknown, most: number): number
    if type(value) ~= "number" or value ~= value or value < 0 then
        return 0
    end
    return math.floor(math.min(value, most))
end

-- A clean state from whatever was loaded. Never errors.
function ExpeditionBoard.sanitize(raw: unknown): State
    local state = ExpeditionBoard.new()
    if type(raw) ~= "table" then
        return state
    end
    local source = raw :: { [any]: any }
    state.tokens = whole(source.tokens, MAX_TOKENS)
    state.finished = whole(source.finished, 1e9)
    if type(source.jobs) ~= "table" then
        return state
    end
    for _, id: TemplateId in Expeditions.order do
        local saved = source.jobs[id]
        local entry = if type(saved) == "table" then Expeditions.find(saved.id) else nil
        if entry == nil or entry.template ~= id then
            continue
        end
        local day = whole(saved.day, 1e9)
        local taken: Taken = { id = entry.id, day = day, count = 0, spots = {}, paid = saved.paid == true }
        if Expeditions.spotsOf(entry) == nil then
            taken.count = whole(saved.count, entry.amount)
        else
            -- Counted again from what was really done.
            for _, spot in ExpeditionBoard.spotsOn(entry, day) do
                if type(saved.spots) == "table" and saved.spots[tostring(spot)] == true then
                    taken.spots[tostring(spot)] = true
                    taken.count += 1
                end
            end
        end
        state.jobs[id] = taken
    end
    return state
end

return table.freeze(ExpeditionBoard)
