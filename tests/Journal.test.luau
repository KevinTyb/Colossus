--!strict

local Discoveries = require("../src/shared/Config/Discoveries")
local Journal = require("../src/shared/Discoveries/Journal")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("There are ten discoveries, eight placed in M3", function()
    assertEqual(#Discoveries.order, 10, "ten in the Journal")
    local placed = 0
    local seen: { [string]: boolean } = {}
    for _, id: Discoveries.DiscoveryId in Discoveries.order do
        assert(not seen[id], `{id} listed twice`)
        seen[id] = true
        local definition = Discoveries.get(id)
        assertEqual(definition.id, id, `{id} stored under its id`)
        assert(definition.xp > 0 and math.floor(definition.xp) == definition.xp, `{id} needs whole XP`)
        assert(definition.entry ~= "" and definition.hint ~= "" and definition.location ~= "", `{id} needs text`)
        assert(table.isfrozen(definition), `{id} is not frozen`)
        if definition.placed then
            placed += 1
        end
    end
    for id in Discoveries.definitions do
        assert(seen[id], `{id} is missing from the Journal order`)
    end
    assertEqual(placed, 8, "eight placed now, the Archive and Vault in M4")
end)

test("The first find gives its XP, a repeat gives nothing", function()
    local found = Journal.new()
    local first = Journal.record(found, "RestorersJournal")
    assertEqual(first.isNew, true, "new")
    assertEqual(first.xp, Discoveries.get("RestorersJournal").xp, "its XP")
    assertEqual(first.completed, false, "not complete")
    local again = Journal.record(found, "RestorersJournal")
    assertEqual(again.isNew, false, "not new again")
    assertEqual(again.xp, 0, "no XP again")
    assertEqual(Journal.count(found), 1, "one found")
end)

test("The last find completes the collection with bonus XP and a title", function()
    local found = Journal.new()
    assertEqual(Journal.title(found), nil, "no title yet")
    for i, id: Discoveries.DiscoveryId in Discoveries.order do
        local result = Journal.record(found, id)
        if i < #Discoveries.order then
            assertEqual(result.completed, false, `not complete at {i}`)
        else
            assertEqual(result.completed, true, "complete on the last")
            assertEqual(result.xp, Discoveries.get(id).xp + Discoveries.CollectionXp, "bonus XP")
        end
    end
    assertEqual(Journal.isComplete(found), true, "complete")
    assertEqual(Journal.title(found), Discoveries.CollectionTitle, "title earned")
end)

test("Unknown ids are a programmer error", function()
    local ok = pcall(function()
        Journal.record(Journal.new(), "Nope" :: any)
    end)
    assertEqual(ok, false, "errors")
end)

test("sanitize keeps only real, found discoveries", function()
    local found = Journal.sanitize({ LuminousHeart = true, Nope = true, MiningInsignia = 1, [3] = true })
    assertEqual(Journal.count(found), 1, "one kept")
    assertEqual(next(Journal.sanitize("garbage")), nil, "garbage gives none")
end)

test("A snapshot is a copy", function()
    local found = Journal.new()
    Journal.record(found, "MiningInsignia")
    local copy = Journal.snapshot(found)
    Journal.record(found, "LuminousHeart")
    assertEqual(Journal.count(copy), 1, "the copy didn't change")
end)

TestHelpers.finish("Journal")
