--!strict

local TestHelpers = require("./TestHelpers")
local WardenArena = require("../src/shared/World/WardenArena")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local sides = WardenArena.Sides

local function mustFlash(phase: number, health: number, index: number): WardenArena.Flash
    local flash = WardenArena.flashFor(phase, health, index)
    if flash == nil then
        error(`no flash {index} in phase {phase} at {health}`)
    end
    return flash
end

test("Phase 1 is wholly dark until he is hurt, then only the sky stirs", function()
    assertEqual(WardenArena.flashFor(1, 1, 1), nil, "at full health")
    for index = 1, 40 do
        local flash = mustFlash(1, 0.4, index)
        assertEqual(flash.kind, "Sky", "nothing strikes the ground yet")
        assert(not WardenArena.shows(flash, sides.Hand, 1), "and nothing is shown")
    end
end)

test("The sky grows stronger and faster as phase 1 goes on", function()
    for index = 1, 20 do
        local early, late = mustFlash(1, 0.85, index), mustFlash(1, 0.05, index)
        assert(late.power > early.power, "brighter")
        assert(late.gap < early.gap, "closer together")
    end
end)

test("Phase 2 opens by showing each side in turn, then the whole hand", function()
    local order = { sides.Giant, sides.Thumb, sides.Door, sides.Hand, sides.All }
    for i, side in order do
        local flash = mustFlash(2, 1, i)
        assertEqual(flash.kind, "Strike", `strike {i}`)
        assertEqual(flash.side, side, `strike {i}`)
    end
end)

test("After that the strikes and the sky take turns, faster as he weakens", function()
    local wholeHand = 0
    local lastSide: number? = nil
    for index = 6, 105 do
        local flash = mustFlash(2, 0.6, index)
        assertEqual(flash.kind, if index % 2 == 0 then "Sky" else "Strike", `flash {index}`)
        if flash.kind == "Strike" then
            assert(flash.side ~= lastSide, "never the same side twice running")
            lastSide = flash.side
            wholeHand += if flash.side == sides.All then 1 else 0
        end
        assert(mustFlash(2, 0.05, index).gap < mustFlash(2, 1, index).gap, "closer together")
    end
    assertEqual(wholeHand, 10, "every fifth strike shows everything")
end)

test("It is never a strobe, however the fight goes", function()
    for phase = 1, 2 do
        for index = 1, 120 do
            for _, health in { 1, 0.9, 0.5, 0.1, 0 } do
                local flash = WardenArena.flashFor(phase, health, index)
                if flash ~= nil then
                    assert(flash.gap >= WardenArena.GapLeast - 1e-6, `gap {flash.gap}`)
                    assert(flash.power > 0 and flash.power <= 1, `power {flash.power}`)
                    assert(flash.heading >= 0 and flash.heading <= 1, "heading")
                end
            end
        end
    end
    assert(WardenArena.FlashRise + WardenArena.FlashFade < WardenArena.GapLeast, "each dies before the next")
end)

test("A flash climbs once and dies away once", function()
    assertEqual(WardenArena.brightness(-1), 0, "before")
    assertEqual(WardenArena.brightness(WardenArena.FlashRise), 1, "the top")
    assertEqual(WardenArena.brightness(10), 0, "after")
    local last = 1
    for i = 0, 40 do
        local now = WardenArena.brightness(WardenArena.FlashRise + i * WardenArena.FlashFade / 40)
        assert(now <= last + 1e-9, "only ever dimmer")
        last = now
    end
end)

test("The fingers keep their secret until the fifth strike", function()
    local towers, all = mustFlash(2, 1, 4), mustFlash(2, 1, 5)
    assert(WardenArena.shows(towers, sides.Hand, 1), "the towers show")
    assert(not WardenArena.shows(towers, sides.Hand, 5), "their joints don't")
    assert(not WardenArena.shows(towers, sides.Giant, 1), "nor do other sides")
    for side = 1, 4 do
        assert(WardenArena.shows(all, side, 5), `the fifth shows side {side}`)
    end
end)

test("The wind only ever grows, and leaps up with phase 2", function()
    local last = -1
    for phase = 1, 2 do
        for i = 0, 10 do
            local now = WardenArena.fury(phase, 1 - i / 10)
            assert(now > last or (phase == 1 and i == 0), `phase {phase}, step {i}`)
            assert(now >= 0 and now <= 1, "0 to 1")
            last = now
        end
    end
    assert(WardenArena.fury(2, 1) - WardenArena.fury(1, 0) > 0.2, "the leap")
    assertEqual(WardenArena.fury(1, 1), 0, "still at first")
    assertEqual(WardenArena.fury(2, 0), 1, "its worst at the end")
end)

test("He lands on the field, well clear of where you come in", function()
    local half = WardenArena.HalfSize
    assert(math.abs(WardenArena.EntryZ) < half and math.abs(WardenArena.WardenZ) < half, "both inside the walls")
    assert(WardenArena.EntryZ - WardenArena.WardenZ > 80, "room to walk in")
    assert(WardenArena.DoorZ > WardenArena.EntryZ and WardenArena.DoorZ < half, "the door stands out in the field")
end)

test("The strikes carry on past the opening, once the change has shown everything", function()
    for index = WardenArena.Opening + 1, WardenArena.Opening + 20 do
        assert(WardenArena.flashFor(2, 1, index) ~= nil, `flash {index}`)
    end
end)

TestHelpers.finish("WardenArena")
