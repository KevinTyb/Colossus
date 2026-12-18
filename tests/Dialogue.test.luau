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
        assert(#speaker.topics >= 2 and #speaker.topics <= 4, `{id} has 2-4 questions`)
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

test("Ids are checked", function()
    assertEqual(Dialogue.isDialogueId("Tinker"), true, "Tinker")
    assertEqual(Dialogue.isDialogueId("Nobody"), false, "unknown")
    assertEqual(Dialogue.isDialogueId(7), false, "not a string")
end)

TestHelpers.finish("Dialogue")
