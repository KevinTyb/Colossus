--!strict

local Colossi = require("../src/shared/Config/Colossi")
local Dialogue = require("../src/shared/Config/Dialogue")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Every speaker has a name, a greeting and two to four questions", function()
    for _, id: Dialogue.DialogueId in Dialogue.order do
        local speaker = Dialogue.get(id)
        assertEqual(speaker.id, id, "id matches")
        assert(#speaker.name > 0 and #speaker.greeting > 0, `{id} has a name and greeting`)
        local always = Dialogue.topicsFor(speaker, 1, {})
        assert(#always >= 2 and #always <= 4, `{id} has 2-4 questions from the start`)
        local everything: PlayerFlags.Flags = {}
        for _, flag: PlayerFlags.FlagId in PlayerFlags.ids do
            everything[flag] = true
        end
        assert(#Dialogue.topicsFor(speaker, 3, everything) <= 8, `{id} has at most 8 questions at the end`)
        local seen: { [string]: boolean } = {}
        for _, topic in speaker.topics do
            assert(not seen[topic.id], `{id}.{topic.id} is unique`)
            seen[topic.id] = true
            assert(#topic.question > 0 and #topic.answer > 0, `{id}.{topic.id} has a question and answer`)
        end
    end
end)

test("Speakers that wait for an awakening name a real Colossus", function()
    for _, id: Dialogue.DialogueId in Dialogue.order do
        local requires = Dialogue.get(id).requiresAwakened
        if requires ~= nil then
            assert(Colossi.isColossusId(requires), `{id} waits for a known Colossus`)
        end
    end
end)

test("Later questions and greetings wait for the blade and its awakening", function()
    local tinker = Dialogue.get("Tinker")
    local start = #Dialogue.topicsFor(tinker, 1, {})
    local withBlade = #Dialogue.topicsFor(tinker, 2, {})
    local awakened = #Dialogue.topicsFor(tinker, 2, { SeenBladeAwakening = true })
    assertEqual(withBlade, start + 1, "the relic question")
    assertEqual(awakened, start + 2, "the chosen-one question")
    assertEqual(Dialogue.greetingFor(tinker, 1, {}), tinker.greeting, "plain greeting")
    assert(Dialogue.greetingFor(tinker, 2, { SeenBladeAwakening = true }) ~= tinker.greeting, "awakened greeting")
end)

test("After the awakening only the new questions show until they're asked", function()
    local keeper = Dialogue.get("Groundskeeper")
    local flags = { SeenBladeAwakening = true }
    local first = Dialogue.offered(keeper, 2, flags, {})
    assertEqual(#first, 1, "only the new question")
    assertEqual(first[1].id, "Darkness", "the dark blade")
    local after = Dialogue.offered(keeper, 2, flags, { Darkness = true })
    assertEqual(#after, #Dialogue.topicsFor(keeper, 2, flags), "everything once asked")
    assertEqual(#Dialogue.offered(keeper, 2, {}, {}), #Dialogue.topicsFor(keeper, 2, {}), "no moment, the full list")
end)

test("The Tinker and the Groundskeeper speak of the Guardian once he wakes", function()
    for _, id in { "Tinker", "Groundskeeper" } do
        local speaker = Dialogue.get(id :: Dialogue.DialogueId)
        local function asks(flags: PlayerFlags.Flags, wanted: string): boolean
            for _, topic in Dialogue.topicsFor(speaker, 3, flags) do
                if topic.id == wanted then
                    return true
                end
            end
            return false
        end
        local before: PlayerFlags.Flags = { SeenBladeAwakening = true }
        local after: PlayerFlags.Flags = { SeenBladeAwakening = true, GuardianAwakened = true }
        local new = if id == "Tinker" then "Gate" else "GuardianAwake"
        assert(asks(after, new) and not asks(before, new), `{id} can be asked about him`)
        assert(not asks(after, "WhatNow"), "nobody is told to wake him any more")
        local greeting = Dialogue.greetingFor(speaker, 3, { SeenBladeAwakening = true, GuardianAwakened = true })
        assert(string.find(greeting, "awake") ~= nil or string.find(greeting, "felt") ~= nil, `{id}: {greeting}`)
    end
end)

test("The Warden's head can be shown to the Tinker and the Groundskeeper, once each", function()
    local flags = { GuardianAwakened = true, WardenDefeated = true, WardenHeadTaken = true }
    local asked: Dialogue.Asked = {}
    assertEqual(table.concat(Dialogue.unshown("WardensHead", asked), ", "), "The Tinker, The Groundskeeper", "both")
    local both: { Dialogue.DialogueId } = { "Tinker", "Groundskeeper" }
    for _, id: Dialogue.DialogueId in both do
        local speaker = Dialogue.get(id)
        local shows: Dialogue.Topic? = nil
        for _, topic in Dialogue.topicsFor(speaker, 3, flags) do
            if topic.shows == "WardensHead" then
                shows = topic
            end
        end
        assert(shows ~= nil, `{id} can be shown it`)
        assertEqual(
            #Dialogue.offered(speaker, 3, flags, { [shows.id] = true, Gate = true, GuardianAwake = true }) > 2,
            true,
            "then the full list"
        )
        asked[Dialogue.askedKey(id, shows.id)] = true
        assert(
            Dialogue.greetingFor(speaker, 3, flags) ~= Dialogue.greetingFor(speaker, 3, { GuardianAwakened = true }),
            id
        )
    end
    assertEqual(#Dialogue.unshown("WardensHead", asked), 0, "nobody left")
    -- Without it, nobody speaks of it.
    for _, topic in Dialogue.topicsFor(Dialogue.get("Tinker"), 3, { WardenDefeated = true }) do
        assert(topic.shows == nil, "not taken yet")
    end
end)

test("The Salvager has no work before the Groundskeeper is awake", function()
    local salvager = Dialogue.get("Salvager")
    assertEqual(salvager.requiresAwakened, nil, "he can be talked to from the start")
    assert(string.find(Dialogue.greetingFor(salvager, 1, {}), "no work") ~= nil, "and says so")
    -- (The Groundskeeper's gift is the second tier.)
    assert(string.find(Dialogue.greetingFor(salvager, 2, {}), "three jobs") ~= nil, "then he has three jobs")
end)

test("Ids are checked", function()
    assertEqual(Dialogue.isDialogueId("Tinker"), true, "Tinker")
    assertEqual(Dialogue.isDialogueId("Nobody"), false, "unknown")
    assertEqual(Dialogue.isDialogueId(7), false, "not a string")
end)

test("Asked questions are saved per speaker and cleaned on load", function()
    local key = Dialogue.askedKey("Groundskeeper", "Darkness")
    assertEqual(key, "Groundskeeper/Darkness", "key")
    local raw: { [any]: any } = {
        [key] = true,
        ["Tinker/Nope"] = true,
        ["Nobody/Darkness"] = true,
        ["Tinker/Relic"] = false,
        [5] = true,
    }
    local clean = Dialogue.sanitizeAsked(raw)
    assertEqual(clean[key], true, "real question kept")
    local count = 0
    for _ in clean do
        count += 1
    end
    assertEqual(count, 1, "junk dropped")
    assertEqual(Dialogue.askedOf(clean, "Groundskeeper").Darkness, true, "keeper memory")
    assertEqual(next(Dialogue.askedOf(clean, "Tinker")), nil, "tinker memory empty")
    assertEqual(next(Dialogue.sanitizeAsked("bad")), nil, "non-table")
end)

TestHelpers.finish("Dialogue")
