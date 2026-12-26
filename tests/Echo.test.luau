--!strict

-- What Echo does for whoever has woken it: a little more from gathering, a feeling for what is
-- hidden, the old writing, and the title.

local Discoveries = require("../src/shared/Config/Discoveries")
local EchoGifts = require("../src/shared/Config/EchoGifts")
local EchoSense = require("../src/shared/World/EchoSense")
local Items = require("../src/shared/Config/Items")
local Journal = require("../src/shared/Discoveries/Journal")
local MaterialInsight = require("../src/shared/Gathering/MaterialInsight")
local OldWriting = require("../src/shared/World/OldWriting")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local ResourceNodes = require("../src/shared/Config/ResourceNodes")
local SwordLooks = require("../src/shared/Config/SwordLooks")
local TestHelpers = require("./TestHelpers")
local Titles = require("../src/shared/Progression/Titles")
local Wearing = require("../src/shared/PlayerData/Wearing")
local Writings = require("../src/shared/Config/Writings")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local AWAKE: PlayerFlags.Flags = { EchoAwake = true }

test("Material Insight gives exactly one more for every ten gathered", function()
    for _, yield in { 1, 3, 4, 6, 10 } do
        local saved: MaterialInsight.Saved = {}
        local gathered, more = 0, 0
        for _ = 1, 50 do
            gathered += yield
            more += MaterialInsight.extra(saved, AWAKE, "Iron", yield)
        end
        assertEqual(more, math.floor(gathered / 10), `{yield} at a time`)
    end
end)

test("Each material is counted by itself", function()
    local saved: MaterialInsight.Saved = {}
    assertEqual(MaterialInsight.extra(saved, AWAKE, "Iron", 9), 0, "nine iron")
    assertEqual(MaterialInsight.extra(saved, AWAKE, "Copper", 9), 0, "nine copper")
    assertEqual(MaterialInsight.extra(saved, AWAKE, "Iron", 1), 1, "the tenth iron")
end)

test("Nothing before Echo is awake counts, not even later", function()
    local saved: MaterialInsight.Saved = {}
    assertEqual(MaterialInsight.extra(saved, {}, "Iron", 9), 0, "asleep")
    assertEqual(next(saved), nil, "nothing is saved up")
    assertEqual(MaterialInsight.extra(saved, AWAKE, "Iron", 1), 0, "and it starts from nothing")
end)

test("Only raw materials: nothing that can be crafted", function()
    local eligible: { [string]: boolean } = {}
    for _, id: Items.ItemId in Items.order do
        eligible[id] = MaterialInsight.isEligible(id)
    end
    for _, id in { "Iron", "Copper", "MechanicalScrap", "EnergyCrystal", "CircuitFragment" } do
        assertEqual(eligible[id], true, id)
    end
    for _, id in { "AncientAlloy", "ReinforcedFrame", "EnergyConduit", "AdvancedCircuit" } do
        assertEqual(eligible[id], false, id)
    end
    -- The hidden seams give Ancient Alloy, so they give no more than they did.
    local seam = ResourceNodes.get("AncientAlloyDeposit")
    assertEqual(MaterialInsight.extra({}, AWAKE, seam.item, 100), 0, "hidden seams")
end)

test("Echo calls more often the nearer you get, and gives up on who takes no notice", function()
    assert(EchoSense.wait(10, 0) < EchoSense.wait(100, 0), "nearer is more often")
    assert(EchoSense.wait(50, 3) > 3 * EchoSense.wait(50, 0), "ignored is seldom")
    local memory = EchoSense.new()
    local function callsIn(from: number, to: number, distance: number): number
        local count = 0
        for now = from, to, 0.5 do
            if EchoSense.calls(memory, "a", distance, now) then
                count += 1
            end
        end
        return count
    end
    local first = callsIn(0, 60, 60)
    local later = callsIn(60.5, 240, 60)
    assert(first >= 2 and first <= 4, `{first} calls in the first minute`)
    assert(later <= 3, `{later} in the next three`)
    -- You turn round and go there after all.
    assert(callsIn(240.5, 262, 30) >= 1, "keen again")
    assertEqual(callsIn(263, 330, 5), 0, "you are there: you can see it yourself")
end)

test("Echo doesn't call for what isn't there, and never twice at once", function()
    local memory = EchoSense.new()
    assertEqual(EchoSense.calls(memory, nil, math.huge, 5), false, "nothing")
    assertEqual(EchoSense.calls(memory, "a", EchoSense.Reach + 1, 5), false, "too far")
    -- Between two things that are as near as each other.
    local last, count = -math.huge, 0
    for i = 0, 400 do
        local now = 10 + i * 0.5
        if EchoSense.calls(memory, if i % 7 < 4 then "a" else "b", 40, now) then
            assert(now - last >= 5, `{now - last} s after the last one`)
            last, count = now, count + 1
        end
    end
    assert(count >= 1, "it does call")
end)

test("The old writing shows only with Echo, and the letter only at the end", function()
    local flags: PlayerFlags.Flags = {}
    for _, writing in Writings.all do
        assertEqual(Writings.isShown(flags, writing.id), false, `{writing.id} without Echo`)
    end
    local awake: PlayerFlags.FlagId = "EchoAwake"
    flags[awake] = true
    local last: Writings.WritingId = "Letter"
    for i, writing in Writings.all do
        assertEqual(Writings.isShown(flags, writing.id), true, writing.id)
        if i < Writings.total then
            assertEqual(Writings.isShown(flags, last), false, "no letter yet")
        end
        assertEqual(Writings.count(flags), i - 1, "read so far")
        flags[writing.flag] = true
        assertEqual(Writings.isRead(flags, writing.id), true, "read")
    end
    assertEqual(Writings.count(flags), Writings.total, "all of it")
    assertEqual(Writings.all[Writings.total].id, Writings.Last, "the letter is last")
end)

test("Every piece of writing has its own flag, a hint and words that fit on a card", function()
    local seen: { [string]: boolean } = {}
    for _, writing in Writings.all do
        assert(not seen[writing.flag], `{writing.flag} is used once`)
        seen[writing.flag] = true
        assert(PlayerFlags.isFlagId(writing.flag), "a known flag")
        assert(not PlayerFlags.isClientSettable(writing.flag), "only the server says it is read")
        assert(#writing.title > 0 and #writing.hint > 0 and #writing.place > 0, writing.id)
        assert(#writing.lines >= 2 and #writing.lines <= 4, `{writing.id}: {#writing.lines} lines`)
        for _, line in writing.lines do
            assert(#line <= 180, `{writing.id}: {#line} letters`)
        end
    end
    assertEqual(Writings.isWritingId("Camp"), true, "Camp")
    assertEqual(Writings.isWritingId("Nowhere"), false, "unknown")
    assertEqual(Writings.isWritingId(3), false, "not a string")
end)

test("The writing stays on its page, and no two pieces look the same", function()
    local pages: { [string]: boolean } = {}
    for seed = 1, Writings.total do
        local strokes = OldWriting.strokes(seed)
        assert(#strokes > 50 and #strokes < 110, `{#strokes} strokes`)
        local all: { string } = {}
        for _, stroke in strokes do
            for _, x in { stroke.x1, stroke.x2 } do
                assert(math.abs(x) <= OldWriting.HalfWide + 1e-6, `x {x}`)
            end
            for _, y in { stroke.y1, stroke.y2 } do
                assert(math.abs(y) <= OldWriting.HalfDeep + 1e-6, `y {y}`)
            end
            assert(math.abs(stroke.x1 - stroke.x2) + math.abs(stroke.y1 - stroke.y2) > 0.02, "a stroke has a length")
            table.insert(all, string.format("%.2f %.2f", stroke.x1, stroke.y1))
        end
        local page = table.concat(all, ",")
        assert(not pages[page], `piece {seed} is its own`)
        pages[page] = true
    end
end)

test("Titles: earned from the save, the rarest worn until they choose", function()
    local found: Journal.Found = {}
    assertEqual(Titles.worn(nil, {}, found), nil, "none earned")
    assertEqual(Titles.worn("LostKnowledge", {}, found), nil, "choosing doesn't earn it")
    local title = Titles.worn(nil, AWAKE, found)
    assertEqual(if title ~= nil then title.name else "", "Keeper of Lost Knowledge", "Echo's")
    for _, id: Discoveries.DiscoveryId in Discoveries.order do
        found[id] = true
    end
    assertEqual(#Titles.earned(AWAKE, found), 2, "both")
    local worn = Titles.worn("Memories", AWAKE, found)
    assertEqual(if worn ~= nil then worn.name else "", Discoveries.CollectionTitle, "the one they chose")
    assertEqual(Titles.worn("None", AWAKE, found), nil, "or none at all")
end)

test("What they wear is cleaned on load", function()
    local garbage: { any } = { 5, "text", { title = "King" }, { title = 3 } }
    for _, raw in garbage do
        assertEqual(next(Wearing.sanitize(raw)), nil, tostring(raw))
    end
    assertEqual(Wearing.sanitize({ title = "Memories", hat = "big" }).title, "Memories" :: any, "kept")
    assertEqual((Wearing.sanitize({ title = "Memories", hat = "big" }) :: any).hat, nil, "only what we know")
end)

test("The look of the sword: their own until they choose, and only what they have earned", function()
    assertEqual(SwordLooks.worn(nil, AWAKE).id, "Own" :: any, "not chosen")
    assertEqual(SwordLooks.worn("Echo", {}).id, "Own" :: any, "without Echo")
    assertEqual(SwordLooks.worn("Echo", AWAKE).id, "Echo" :: any, "Echo's")
    assertEqual(SwordLooks.worn("Own", AWAKE).id, "Own" :: any, "and back")
    assertEqual(SwordLooks.isLookId("Excalibur"), false, "unknown")
    assertEqual(Wearing.sanitize({ blade = "Echo" }).blade, "Echo" :: any, "saved")
    assertEqual(Wearing.sanitize({ blade = "Excalibur" }).blade, nil, "nonsense isn't")
    for _, look in SwordLooks.all do
        for _, hex in { look.aura or "#FFFFFF", look.glow or "#FFFFFF", look.second or "#FFFFFF" } do
            assert(string.match(hex, "^#%x%x%x%x%x%x$") ~= nil, `{look.id}: {hex}`)
        end
    end
end)

test("Echo's gifts are told in a line each", function()
    assertEqual(#EchoGifts.all, 4, "three abilities and a sword")
    for _, gift in EchoGifts.all do
        assert(#gift.name > 0 and #gift.line > 0 and #gift.line <= 110, `{gift.name}: {#gift.line} letters`)
    end
end)

TestHelpers.finish("Echo")
