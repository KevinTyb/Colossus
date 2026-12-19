--!strict

local Colossi = require("../src/shared/Config/Colossi")
local Dialogue = require("../src/shared/Config/Dialogue")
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
        assert(#speaker.topics <= 6, `{id} has at most 6 questions in all`)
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

test("Ids are checked", function()
    assertEqual(Dialogue.isDialogueId("Tinker"), true, "Tinker")
    assertEqual(Dialogue.isDialogueId("Nobody"), false, "unknown")
    assertEqual(Dialogue.isDialogueId(7), false, "not a string")
end)

TestHelpers.finish("Dialogue")
