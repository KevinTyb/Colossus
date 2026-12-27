--!strict

local Expeditions = require("../src/shared/Config/Expeditions")
local Salvager = require("../src/shared/Config/Salvager")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

-- What fits over his head in three rows.
local LONGEST = 90

test("He has something to say for every mood and every job, short enough to read", function()
    local lists: { { string } } = { Salvager.paid, Salvager.sold }
    for _, lines in Salvager.met do
        table.insert(lists, lines)
    end
    for _, id: Expeditions.TemplateId in Expeditions.order do
        assert(Salvager.taken[id] ~= nil, `{id} has lines`)
        table.insert(lists, Salvager.taken[id])
    end
    assertEqual(#lists, 2 + 5 + #Expeditions.order, "every list")
    for _, lines in lists do
        assert(#lines > 0, "not empty")
        for _, line in lines do
            assert(#line > 0 and #line <= LONGEST, line)
            local seconds = Salvager.secondsFor(line)
            assert(seconds > 2 and seconds < 8, `{line}: {seconds}`)
        end
    end
end)

test("Another line every day, and always one", function()
    local job: Expeditions.TemplateId = "Salvage"
    local lines = Salvager.taken[job]
    assert(Salvager.pick(lines, 20000) ~= Salvager.pick(lines, 20001), "the next day another")
    for day = 0, 10 do
        assert(table.find(Salvager.paid, Salvager.pick(Salvager.paid, day)) ~= nil, "one of them")
    end
end)

test("What he has for you: your pay first, then new jobs", function()
    assertEqual(Salvager.moodOf(false, {}), "Closed" :: Salvager.Mood, "the Grove sleeps")
    assertEqual(Salvager.moodOf(true, { "New", "Ready", "Taken" }), "Pay" :: Salvager.Mood, "pay")
    assertEqual(Salvager.moodOf(true, { "Paid", "New", "Taken" }), "New" :: Salvager.Mood, "new")
    assertEqual(Salvager.moodOf(true, { "Paid", "Taken", "Taken" }), "Busy" :: Salvager.Mood, "busy")
    assertEqual(Salvager.moodOf(true, { "Paid", "Paid", "Paid" }), "Over" :: Salvager.Mood, "over")
end)

test("His wave and his bell begin and end at rest, without a jump", function()
    local moves: { { of: (number) -> number, seconds: number, most: number } } = {
        { of = Salvager.wave, seconds = Salvager.WaveSeconds, most = 30 },
        { of = Salvager.bell, seconds = Salvager.BellSeconds, most = 30 },
    }
    for _, move in moves do
        assertEqual(move.of(-1), 0, "before")
        assertEqual(move.of(math.huge), 0, "long after")
        assertEqual(move.of(-math.huge), 0, "never yet")
        local last, widest = 0, 0
        for i = 0, math.ceil(move.seconds * 60) + 2 do
            local now = move.of(i / 60)
            assert(math.abs(now - last) < 5, `a jump at {i / 60}`)
            widest = math.max(widest, math.abs(now))
            last = now
        end
        assertEqual(last, 0, "after")
        assert(widest > 10 and widest <= move.most, `goes as far as {widest}`)
    end
end)

TestHelpers.finish("Salvager")
