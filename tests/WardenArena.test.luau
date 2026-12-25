--!strict

local TestHelpers = require("./TestHelpers")
local WardenArena = require("../src/shared/World/WardenArena")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local sides = WardenArena.Sides

-- Every strike of a storm this long, in order.
local function strikes(seconds: number): { WardenArena.Strike }
    local found: { WardenArena.Strike } = {}
    local last: WardenArena.Strike? = nil
    for i = 0, seconds * 10 do
        local now = WardenArena.strikeAt(i / 10, last)
        if now ~= nil and (last == nil or now.index ~= last.index) then
            table.insert(found, now)
        end
        last = now
    end
    return found
end

test("Nothing strikes before the storm's first moment", function()
    assertEqual(WardenArena.strikeAt(0), nil, "at once")
    local first = WardenArena.strikeAt(WardenArena.FirstStrike)
    assert(first ~= nil and first.index == 1, "the first strike")
end)

test("The first strikes show each side in turn, then the whole hand", function()
    local found = strikes(60)
    local order = { sides.Giant, sides.Thumb, sides.Door, sides.Hand, sides.All }
    for i, side in order do
        assertEqual(found[i].side, side, `strike {i}`)
    end
end)

test("Strikes are never closer than the gap allows, so it's never a strobe", function()
    local found = strikes(600)
    assert(#found > 60, `a long storm ({#found} strikes)`)
    for i = 2, #found do
        local gap = found[i].at - found[i - 1].at
        assert(gap >= WardenArena.GapMin - 1e-6 and gap <= WardenArena.GapMax + 1e-6, `gap {gap}`)
        assert(found[i].index == found[i - 1].index + 1, "none skipped")
        local bothOneSide = found[i].side ~= sides.All and found[i].side == found[i - 1].side
        assert(not bothOneSide, `strike {i} lights the same side twice running`)
        assert(found[i].side >= 0 and found[i].side <= 4, "a real side")
        assert(found[i].power > 0 and found[i].power <= 1, "power")
    end
    assert(WardenArena.FlashRise + WardenArena.FlashFade < WardenArena.GapMin, "each dies before the next")
end)

test("Joining a storm part way through finds the same strike as watching it all", function()
    local last: WardenArena.Strike? = nil
    for i = 0, 2000 do
        local t = i / 5
        last = WardenArena.strikeAt(t, last)
        local fresh = WardenArena.strikeAt(t)
        if last == nil or fresh == nil then
            assert(last == nil and fresh == nil, "both before the first")
        else
            assertEqual(last.index, fresh.index, `at {t}`)
            assertEqual(last.side, fresh.side, `side at {t}`)
        end
    end
end)

test("A flash climbs once and dies away once", function()
    assertEqual(WardenArena.flash(-1), 0, "before")
    assertEqual(WardenArena.flash(WardenArena.FlashRise), 1, "the top")
    assertEqual(WardenArena.flash(10), 0, "after")
    local last = 1
    for i = 0, 40 do
        local now = WardenArena.flash(WardenArena.FlashRise + i * WardenArena.FlashFade / 40)
        assert(now <= last + 1e-9, "only ever dimmer")
        last = now
    end
end)

test("The fingers keep their secret until the fifth strike", function()
    local towers: WardenArena.Strike = { index = 4, at = 0, side = sides.Hand, power = 1 }
    assert(WardenArena.shows(towers, sides.Hand, 1), "the towers show")
    assert(not WardenArena.shows(towers, sides.Hand, 5), "their joints don't")
    assert(not WardenArena.shows(towers, sides.Giant, 1), "nor do other sides")
    local all: WardenArena.Strike = { index = 5, at = 0, side = sides.All, power = 1 }
    for side = 1, 4 do
        assert(WardenArena.shows(all, side, 5), `the fifth shows side {side}`)
    end
end)

test("He lands on the field, well clear of where you come in", function()
    local half = WardenArena.HalfSize
    assert(math.abs(WardenArena.EntryZ) < half and math.abs(WardenArena.WardenZ) < half, "both inside the walls")
    assert(WardenArena.EntryZ - WardenArena.WardenZ > 80, "room to walk in")
end)

TestHelpers.finish("WardenArena")
