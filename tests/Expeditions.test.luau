--!strict

local Areas = require("../src/shared/World/Areas")
local Enemies = require("../src/shared/Config/Enemies")
local ExpeditionBoard = require("../src/shared/Expeditions/ExpeditionBoard")
local Expeditions = require("../src/shared/Config/Expeditions")
local Items = require("../src/shared/Config/Items")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

type TemplateId = Expeditions.TemplateId

local TODAY = 20800
local YEAR = 366
local NAN: number = tonumber("nan") :: any

local SALVAGE: TemplateId, RESTORE: TemplateId = "Salvage", "Restore"

local function namedJob(id: string): Expeditions.Job
    return Expeditions.find(id) :: Expeditions.Job
end

-- The first day from TODAY on whose job of this kind has this id.
local function dayOf(kind: TemplateId, id: string): number
    for day = TODAY, TODAY + YEAR do
        if ExpeditionBoard.jobsOn(day)[kind].id == id then
            return day
        end
    end
    error(`{id} never hangs on the board`)
end

test("Every job makes sense", function()
    local seen: { [string]: boolean } = {}
    for _, kind: TemplateId in Expeditions.order do
        for _, job in Expeditions.pools[kind] do
            assert(not seen[job.id], `{job.id} is there twice`)
            seen[job.id] = true
            assertEqual(job.template, kind, `{job.id} is in the right pool`)
            assertEqual(Expeditions.find(job.id), job, "found by its id")
            assert(job.amount >= 1 and job.level >= 1 and #job.brief > 20, job.id)
            assert(job.pay.xp > 0 and job.pay.tokens >= 1, `{job.id} pays`)
            for item: Items.ItemId, amount in job.pay.items do
                assert(Items.isItemId(item) and amount >= 1, `{job.id} pays in real things`)
            end
            assertEqual(job.enemy ~= nil, kind == "Purge", `{job.id}: machines only to fight`)
            assertEqual(job.cost ~= nil, kind == "Restore", `{job.id}: materials only to mend`)
            local set = Expeditions.spotsOf(job)
            assertEqual(set ~= nil, kind ~= "Purge", `{job.id}: places`)
            if set ~= nil then
                assert(#set.spots >= job.amount, `{job.id} has too few places`)
            end
        end
    end
end)

test("Places are inside their area, and apart from each other", function()
    for _, sets in { Expeditions.pieces, Expeditions.pylons } do
        for area: Areas.AreaId, set in sets do
            for i, spot in set.spots do
                local x, z = set.x + spot.x, set.z + spot.z
                local at = Areas.at(x, set.y + 1, z)
                assertEqual(if at ~= nil then at.id else nil, area, `place {i} of {area}`)
                for j = i + 1, #set.spots do
                    local other = set.spots[j]
                    local apart = math.sqrt((spot.x - other.x) ^ 2 + (spot.z - other.z) ^ 2)
                    assert(apart > 24, `{area}: {i} and {j} are {apart} apart`)
                end
            end
        end
    end
end)

test("Each day has one job of each kind, in three different places", function()
    for day = TODAY, TODAY + YEAR do
        local jobs = ExpeditionBoard.jobsOn(day)
        local places: { [string]: boolean } = {}
        for _, kind: TemplateId in Expeditions.order do
            local job = jobs[kind]
            assert(job ~= nil, `day {day} has a {kind}`)
            assert(not places[job.area], `day {day} goes to {job.area} twice`)
            places[job.area] = true
        end
    end
end)

test("No kind has the same job two days running, and every job comes round", function()
    local count: { [string]: number } = {}
    for day = TODAY, TODAY + YEAR do
        local jobs, before = ExpeditionBoard.jobsOn(day), ExpeditionBoard.jobsOn(day - 1)
        for _, kind: TemplateId in Expeditions.order do
            assert(jobs[kind] ~= before[kind], `day {day}: {jobs[kind].id} again`)
            count[jobs[kind].id] = (count[jobs[kind].id] or 0) + 1
        end
    end
    for _, kind: TemplateId in Expeditions.order do
        for _, job in Expeditions.pools[kind] do
            assert((count[job.id] or 0) >= 10, `{job.id} came {count[job.id] or 0} times in a year`)
        end
    end
end)

test("A day's places are the same each time, and not the same each day", function()
    local entry = namedJob("SalvageGrove")
    local different = 0
    for day = TODAY, TODAY + 30 do
        local spots = ExpeditionBoard.spotsOn(entry, day)
        assertEqual(#spots, entry.amount, "how many")
        assertEqual(table.concat(spots, ","), table.concat(ExpeditionBoard.spotsOn(entry, day), ","), "same")
        for i = 2, #spots do
            assert(spots[i] > spots[i - 1], "each only once")
        end
        if table.concat(spots, ",") ~= table.concat(ExpeditionBoard.spotsOn(entry, day + 1), ",") then
            different += 1
        end
    end
    assert(different > 20, `only {different} changes`)
end)

test("A fight: take it, win it, be paid once", function()
    local state = ExpeditionBoard.new()
    local day = dayOf("Purge", "PurgeRuins")
    local entry = namedJob("PurgeRuins")
    assert(not ExpeditionBoard.defeated(state, "Sentinel", "Ruins", day), "nothing taken yet")
    assertEqual(ExpeditionBoard.view(state, "Purge", day).status, "New", "on the board")
    assert(ExpeditionBoard.take(state, "Purge", day), "taken")
    assert(not ExpeditionBoard.take(state, "Purge", day), "only once")
    assert(not ExpeditionBoard.defeated(state, "Scavenger", "Ruins", day), "the wrong machine")
    assert(not ExpeditionBoard.defeated(state, "Sentinel", "Quarry", day), "the wrong place")
    assert(not ExpeditionBoard.defeated(state, "Sentinel", nil, day), "nowhere")
    for _ = 1, entry.amount do
        assertEqual(ExpeditionBoard.hand(state, "Purge", day), nil, "not done yet")
        assert(ExpeditionBoard.defeated(state, "Sentinel", "Ruins", day), "counts")
    end
    assert(not ExpeditionBoard.defeated(state, "Sentinel", "Ruins", day), "enough is enough")
    assertEqual(ExpeditionBoard.view(state, "Purge", day).status, "Ready", "done")
    assertEqual(ExpeditionBoard.hand(state, "Purge", day), entry, "paid")
    assertEqual(ExpeditionBoard.hand(state, "Purge", day), nil, "paid once")
    assertEqual(state.tokens, entry.pay.tokens, "tokens")
    assertEqual(state.finished, 1, "finished")
    assertEqual(ExpeditionBoard.view(state, "Purge", day).status, "Paid", "nothing more today")
    assert(not ExpeditionBoard.take(state, "Purge", day), "not twice a day")
    assert(ExpeditionBoard.take(state, "Purge", day + 1), "the next one tomorrow")
end)

test("Places count once each, and only the day's own", function()
    local state = ExpeditionBoard.new()
    local day = dayOf("Salvage", "SalvageGrove")
    assert(ExpeditionBoard.take(state, "Salvage", day), "taken")
    local entry = namedJob("SalvageGrove")
    local spots = ExpeditionBoard.spotsOn(entry, day)
    for spot = 1, #(Expeditions.spotsOf(entry) :: Expeditions.SpotSet).spots do
        local wanted = table.find(spots, spot) ~= nil
        assertEqual(ExpeditionBoard.isOpen(state, "Salvage", spot, day), wanted, `open {spot}`)
        assertEqual(ExpeditionBoard.complete(state, "Salvage", spot, day), wanted, `place {spot}`)
        assert(not ExpeditionBoard.complete(state, "Salvage", spot, day), "only once")
    end
    assert(not ExpeditionBoard.complete(state, "Salvage", 99, day), "no such place")
    assertEqual(ExpeditionBoard.view(state, "Salvage", day).status, "Ready", "all found")
end)

test("A mended line stays lit until the next jobs hang there", function()
    local state = ExpeditionBoard.new()
    local day = dayOf("Restore", "RestoreBasin")
    assert(ExpeditionBoard.take(state, "Restore", day), "taken")
    assert(not ExpeditionBoard.isMended(state, "Basin", 1, day), "dark")
    for spot = 1, 3 do
        assert(ExpeditionBoard.complete(state, "Restore", spot, day), "mended")
        assert(ExpeditionBoard.isMended(state, "Basin", spot, day), "lit")
        assert(not ExpeditionBoard.isMended(state, "Grove", spot, day), "only there")
    end
    ExpeditionBoard.hand(state, "Restore", day)
    assert(ExpeditionBoard.isMended(state, "Basin", 1, day), "still lit")
    assert(not ExpeditionBoard.isMended(state, "Basin", 1, day + 1), "dark tomorrow")
end)

test("A taken job can be finished the day after, and a finished one waits", function()
    local state = ExpeditionBoard.new()
    local day = dayOf("Purge", "PurgeRuins")
    ExpeditionBoard.take(state, "Purge", day)
    ExpeditionBoard.defeated(state, "Sentinel", "Ruins", day)
    local later = ExpeditionBoard.view(state, "Purge", day + 1)
    assertEqual(later.status, "Taken", "still on")
    assertEqual(later.count, 1, "as far as it was")
    assertEqual(ExpeditionBoard.view(state, "Purge", day + 2).status, "New", "gone")
    ExpeditionBoard.defeated(state, "Sentinel", "Ruins", day + 1)
    ExpeditionBoard.defeated(state, "Sentinel", "Ruins", day + 1)
    assertEqual(ExpeditionBoard.view(state, "Purge", day + 40).status, "Ready", "waits")
    assert(ExpeditionBoard.hand(state, "Purge", day + 40) ~= nil, "paid late")
    assert(ExpeditionBoard.take(state, "Purge", day + 40), "and that day's own one after it")
end)

test("sanitize keeps a good state and drops nonsense", function()
    local state = ExpeditionBoard.new()
    local day = dayOf("Salvage", "SalvageGrove")
    ExpeditionBoard.take(state, "Salvage", day)
    local first = ExpeditionBoard.spotsOn(namedJob("SalvageGrove"), day)[1]
    ExpeditionBoard.complete(state, "Salvage", first, day)
    state.tokens = 7
    local again = ExpeditionBoard.sanitize(ExpeditionBoard.snapshot(state))
    assertEqual(again.tokens, 7, "tokens")
    assertEqual(again.jobs[SALVAGE].count, 1, "count")
    assert(not ExpeditionBoard.isOpen(again, "Salvage", first, day), "found stays found")

    local nonsense: { any } = {
        5,
        "x",
        { tokens = -4, finished = "many", jobs = 3 },
        {
            tokens = NAN,
            jobs = { Salvage = 5, Purge = { id = "SalvageGrove" }, Restore = { id = "Nothing" } },
        },
        { jobs = { Salvage = { id = "SalvageGrove", day = day, count = 3, spots = { ["99"] = true } } } },
        { jobs = { Purge = { id = "PurgeRuins", day = "today", count = math.huge } } },
    }
    for i, raw in nonsense do
        local clean = ExpeditionBoard.sanitize(raw)
        assertEqual(clean.tokens, 0, `tokens {i}`)
        assertEqual(clean.finished, 0, `finished {i}`)
        local salvage: ExpeditionBoard.Taken? = clean.jobs[SALVAGE]
        assert(salvage == nil or salvage.count == 0, `count {i}`)
        assertEqual((clean.jobs :: any)[RESTORE], nil, `restore {i}`)
        for _, kind: TemplateId in Expeditions.order do
            ExpeditionBoard.view(clean, kind, day)
        end
    end
end)

test("Days turn at midnight UTC", function()
    assertEqual(ExpeditionBoard.dayAt(86399), 0, "before")
    assertEqual(ExpeditionBoard.dayAt(86400), 1, "after")
    assertEqual(ExpeditionBoard.dayAt(86400, 2), 3, "for testing")
    assertEqual(ExpeditionBoard.secondsLeft(86400 - 60), 60, "a minute left")
    assertEqual(ExpeditionBoard.secondsLeft(86400), 86400, "a whole day")
end)

test("What there is to do is said properly", function()
    for _, kind: TemplateId in Expeditions.order do
        for _, job in Expeditions.pools[kind] do
            local enemy: Enemies.EnemyTypeId? = job.enemy
            assert(string.find(Expeditions.task(job), tostring(job.amount), 1, true) ~= nil, job.id)
            if enemy ~= nil then
                assertEqual(Expeditions.counted(job), `{Enemies.get(enemy).displayName}s`, job.id)
            end
        end
    end
end)

TestHelpers.finish("Expeditions")
