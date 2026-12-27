--!strict

local Armour = require("../src/shared/Dungeon/Armour")
local ArmourLooks = require("../src/shared/Config/ArmourLooks")
local ArmourSets = require("../src/shared/Dungeon/ArmourSets")
local Dungeon = require("../src/shared/Dungeon/Dungeon")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local WEEK: Armour.Week = { number = 1, tryOut = 0 }

local function rolls(seed: number): () -> number
    local state = seed
    return function()
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end
end

test("The chances are the ones Kevin fixed", function()
    local fixed = { { 40, 20, 9, 2, 1, 0 }, { 35, 27, 16, 5, 1.5, 0.1 }, { 28, 30, 24, 10, 2, 0.2 } }
    local only = { 28, 15.4, 5.8 }
    for floor, chances in fixed do
        local all = 0
        for i, chance in chances do
            assertEqual(Armour.chances(floor)[i], chance, `floor {floor}, {Armour.rarities[i].id}`)
            all += chance
        end
        assert(math.abs(100 - all - only[floor]) < 1e-9, `floor {floor}: only resources {100 - all}`)
    end
    assertEqual(Armour.chances(9), Armour.chances(3), "deeper is like the third")
end)

test("And that is what comes, piece by piece", function()
    local next = rolls(20261227)
    local many = 200000
    for floor = 1, 3 do
        local counts: { [string]: number } = {}
        local bySlot: { [string]: number } = {}
        for _ = 1, many do
            -- (A fresh player each time, so that bad luck never ends early.)
            local drop = Armour.drop(Armour.new(), WEEK, floor, next)
            local piece = drop.piece
            local id = if piece ~= nil then piece.rarity else "Only"
            counts[id] = (counts[id] or 0) + 1
            if piece ~= nil then
                bySlot[piece.slot] = (bySlot[piece.slot] or 0) + 1
                assertEqual(ArmourSets.rarity(piece.set), id, `{piece.set}: a set of this rarity`)
            end
        end
        for i, rarity in Armour.rarities do
            local came = (counts[rarity.id] or 0) / many * 100
            assert(math.abs(came - Armour.chances(floor)[i]) < 0.45, `floor {floor}, {rarity.id}: {came}`)
        end
        assertEqual((counts.Restorer or 0) > 0, floor > 1, `floor {floor}: Restorer`)
        local pieces = many - counts.Only
        for _, slot in Armour.slots do
            assert(math.abs(bySlot[slot] / pieces - 0.25) < 0.01, `{slot}: an even draw`)
        end
    end
end)

test("Bad luck ends", function()
    local state = Armour.new()
    local worst = function()
        return 0.9999
    end
    for i = 1, Armour.CertainAfter do
        assertEqual(Armour.drop(state, WEEK, 1, worst).piece, nil, `boss {i}`)
    end
    local piece = Armour.drop(state, WEEK, 1, worst).piece
    assert(piece ~= nil and piece.rarity == "Legendary", "the next one is certain")
    assertEqual(state.dry, 0, "and it begins again")
end)

test("A piece is new once, and then it breaks up into more, the rarer it is", function()
    local state = Armour.new()
    local common = function()
        return 0.5
    end
    local first = Armour.drop(state, WEEK, 1, common)
    assert(first.piece ~= nil and first.isNew and first.resources == nil, "new")
    local second = Armour.drop(state, WEEK, 1, common)
    assert(second.piece ~= nil and not second.isNew and second.resources ~= nil, "not new")
    assert(first.piece ~= nil and Armour.count(state, first.piece.set) == 1, "one of the set")
    local nothing = Armour.drop(state, WEEK, 2, function()
        return 0.9999
    end)
    assert(nothing.piece == nil and nothing.resources ~= nil, "only resources")
end)

test("The rarest pieces never come twice while one is missing", function()
    local next = rolls(77)
    local state = Armour.new()
    local pieces = #Armour.ofSet("Swordswoman")
    local legendary = 0
    for _ = 1, 3000 do
        local drop = Armour.drop(state, WEEK, 3, next)
        local piece = drop.piece
        if piece ~= nil and piece.rarity == "Legendary" then
            legendary += 1
            assertEqual(drop.isNew, legendary <= pieces, `Legendary piece number {legendary}`)
        end
    end
    assert(legendary > pieces, "and after that they break up like the others")
    assertEqual(Armour.count(state, "Swordswoman"), pieces, "the whole set")
end)

test("You wear what you have, one in each place", function()
    local state = Armour.new()
    assertEqual(Armour.wear(state, "ScrapKing.Helmet"), false, "not theirs")
    state.owned["ScrapKing.Helmet"] = true
    state.owned["Restorer.Helmet"] = true
    assertEqual(Armour.wear(state, "ScrapKing.Helmet"), true, "theirs")
    assertEqual(Armour.wear(state, "Restorer.Helmet"), true, "this one instead")
    assertEqual(state.worn["Helmet" :: Armour.SlotId], "Restorer.Helmet", "on their head")
    Armour.takeOff(state, "Helmet")
    assertEqual(state.worn["Helmet" :: Armour.SlotId] == nil, true, "and off")
end)

test("Only real pieces are saved", function()
    for _, key in { "", "ScrapKing", "Nobody.Helmet", "ScrapKing.Shoes", "ScrapKing.Helmet.Rare", "a.b.c" } do
        assertEqual(Armour.piece(key), nil, key)
    end
    local back = Armour.sanitize({
        owned = { ["ScrapKing.Legs"] = true, ["Nobody.Legs"] = true, ["ScrapKing.Arms"] = 1 },
        worn = { Legs = "ScrapKing.Legs", Arms = "ScrapKing.Arms", Helmet = "ScrapKing.Legs" },
        dry = 12.7,
    })
    assertEqual(back.owned["ScrapKing.Legs"], true, "kept")
    assertEqual(back.owned["Nobody.Legs"] == nil, true, "no such piece")
    assertEqual(back.worn["Legs" :: Armour.SlotId], "ScrapKing.Legs", "worn")
    assertEqual(back.worn["Arms" :: Armour.SlotId] == nil, true, "not theirs")
    assertEqual(back.worn["Helmet" :: Armour.SlotId] == nil, true, "not for the head")
    assertEqual(back.dry, 12, "counted")
    assertEqual(Armour.sanitize("nonsense").dry, 0, "nonsense")
    assert(#Dungeon.bosses >= 2, "sets to win")
end)

test("Every piece has a name, a line and a look", function()
    local seen: { [string]: true? } = {}
    for _, set in ArmourSets.all do
        local pieces = Armour.ofSet(set.id)
        assertEqual(#pieces, #Armour.slots, `{set.id}: one for each place`)
        assert(#ArmourLooks.looks[set.id].name > 0, `{set.id}: a name`)
        for _, piece in pieces do
            local key = Armour.key(piece)
            assert(seen[key] == nil, `{key}: twice`)
            seen[key] = true
            local real = Armour.piece(key)
            assert(real ~= nil and real.rarity == set.rarity, `{key}: a real one`)
            assert(#ArmourLooks.name(piece) > 0 and #ArmourLooks.line(piece) > 0, `{key}: a name and a line`)
            for _, id: ArmourLooks.LimbId in ArmourLooks.Covers[piece.slot] do
                assert(#ArmourLooks.blocks(set.id, id) > 0, `{key}: nothing on {id}`)
            end
        end
    end
end)

test("No limb belongs to two pieces", function()
    local whose: { [string]: string } = {}
    for _, slot: Armour.SlotId in Armour.slots do
        for _, id in ArmourLooks.Covers[slot] do
            assert(whose[id] == nil, `{id}: {slot} and {whose[id]}`)
            whose[id] = slot
        end
    end
    for id in ArmourLooks.Limbs do
        assert(whose[id] ~= nil, `{id}: bare`)
    end
end)

test("Armour stays close to the body", function()
    -- The sword and the pick hang this far behind the middle of the back.
    local back = 0.68
    for set: Armour.SetId in ArmourLooks.looks do
        for _, block in ArmourLooks.blocks(set, "UpperTorso") do
            if block.at[2] < 0.7 then
                assert(block.at[3] + block.size[3] / 2 <= back, `{set}: the sword would hang in it`)
            end
        end
        for id: ArmourLooks.LimbId, limb in ArmourLooks.Limbs do
            for _, block in ArmourLooks.blocks(set, id) do
                for i = 1, 3 do
                    local far = math.abs(block.at[i]) + block.size[i] / 2 - limb.size[i] / 2
                    assert(far <= 1.2, `{set}, {id}: stands out {far}`)
                end
            end
        end
    end
end)

test("A piece from the test aid is what it should be", function()
    local function last(): number
        return 0.99
    end
    for _, rarity in Armour.rarities do
        local piece = Armour.pieceOf(rarity.id, WEEK, last)
        assertEqual(piece.rarity, rarity.id, "the rarity")
        assertEqual(ArmourSets.rarity(piece.set), rarity.id, "and its set's")
        assertEqual(piece.slot, "Legs", "the last place")
    end
    assert(Armour.isRarity("Epic") and not Armour.isRarity("") and not Armour.isRarity(nil), "names")
end)

TestHelpers.finish("Armour")
