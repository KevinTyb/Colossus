--!strict

local EchoMoves = require("../src/shared/World/EchoMoves")
local EchoScenes = require("../src/shared/Config/EchoScenes")
local FeatherWall = require("../src/shared/World/FeatherWall")
local LightPictures = require("../src/shared/World/LightPictures")
local Sanctuary = require("../src/shared/World/Sanctuary")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local marks = EchoScenes.marks

test("Now and then it tips its head right over, and mostly it does not", function()
    for seed = 1, 6 do
        local tilted, count, before = 0, 0, false
        for i = 0, 6000 do
            local look = EchoMoves.idle(i * 0.1, seed)
            local now = math.abs(look.roll) > 20
            tilted += if now then 1 else 0
            count += if now and not before then 1 else 0
            before = now
        end
        -- Ten minutes of it.
        assert(count >= 20 and count <= 70, `owl {seed}: {count} head tilts`)
        assert(tilted / 6000 < 0.45, `owl {seed} holds its head straight most of the time`)
    end
end)

test("Its neck never goes further than it can, and never jumps", function()
    for seed = 1, 4 do
        local last = EchoMoves.idle(0, seed)
        for i = 1, 40000 do
            local look = EchoMoves.idle(i / 120, seed)
            local held = EchoMoves.within(look)
            assert(
                math.abs(held.yaw - look.yaw) + math.abs(held.pitch - look.pitch) + math.abs(held.roll - look.roll)
                    < 1e-9,
                "within its neck's reach"
            )
            -- From one side right over to the other in a quarter of a second, and no quicker.
            assert(math.abs(look.yaw - last.yaw) < 9 and math.abs(look.roll - last.roll) < 7, `a jump at {i / 120}`)
            last = look
        end
    end
end)

test("Two owls do not move together", function()
    local same = 0
    for i = 1, 200 do
        same += if math.abs(EchoMoves.idle(i, 1).yaw - EchoMoves.idle(i, 2).yaw) < 0.5 then 1 else 0
    end
    assert(same < 40, `the same {same} times out of 200`)
end)

test("It looks straight at you: ahead of it, to its left, and over it", function()
    assertEqual(EchoMoves.at(0, 0, -5).yaw, 0, "ahead")
    assert(math.abs(EchoMoves.at(-5, 0, -5).yaw - 45) < 1e-6, "left is more")
    assert(EchoMoves.at(0, 1, -5).pitch > 0, "up is more")
    assertEqual(math.abs(EchoMoves.at(1, 0, 5).yaw), EchoMoves.MostYaw, "behind it, as far as it can")
end)

test("Its wings beat down faster than they come up, without a jump", function()
    local last = EchoMoves.flap(0)
    local down = 0
    for i = 1, 200 do
        local now = EchoMoves.flap(i / 200)
        down += if now < last then 1 else 0
        assert(math.abs(now - last) < 3, "smooth")
        last = now
    end
    assert(down > 60 and down < 90, `{down} of 200 on the way down`)
end)

test("Everything in the scene comes in its order", function()
    local order = {
        marks.reach,
        marks.inLock,
        marks.turns[1],
        marks.turns[2],
        marks.turns[3],
        marks.face,
        marks.ticks,
        marks.stirs,
        marks.goodEye,
        marks.crackedEye,
        marks.crackedFree,
        marks.tilts[1],
        marks.tilts[2],
        marks.wings[1],
        marks.wings[2],
        marks.wings[3],
        marks.mended[1],
        marks.mended[2],
        marks.tugs[1],
        marks.tugs[2],
        marks.free,
        marks.flies,
        marks.lands,
        marks.song,
        EchoScenes.noteAt(#EchoScenes.songNotes),
        marks.message,
        EchoScenes.toYou,
        EchoScenes.onYou,
        EchoScenes.seconds,
    }
    for i = 2, #order do
        assert(order[i] > order[i - 1], `mark {i} comes after the one before`)
    end
end)

test("It wakes: asleep, then one eye, then both, and both wings", function()
    local asleep = EchoScenes.pose(marks.face + 1)
    assertEqual(asleep.lidL + asleep.lidR + asleep.openL + asleep.openR + asleep.core, 0, "nothing happens")
    assertEqual(asleep.sag, 1, "its head is down")
    local one = EchoScenes.pose(marks.crackedEye)
    assert(one.lidR > 0.99 and one.lidL == 0, "the good eye first")
    local stuck = EchoScenes.pose(marks.crackedFree)
    assert(stuck.lidL > 0.3 and stuck.lidL < 0.5, "the cracked one sticks halfway")
    local before = EchoScenes.pose(marks.free - 0.05)
    assert(before.openR > 0.99 and before.openL < 0.6, "the mended wing sticks")
    local open = EchoScenes.pose(marks.flies - 0.1)
    assert(open.openL > 0.99 and open.openR > 0.99 and open.sag < 1e-6, "and then it is awake")
    local tipped = EchoScenes.pose(marks.tilts[2] + 1)
    assertEqual(tipped.head.roll, EchoMoves.MostRoll, "it tips its head as far as it goes")
end)

test("Its body never jumps", function()
    local last = EchoScenes.pose(0)
    for i = 1, math.floor(EchoScenes.seconds * 120) do
        local t = i / 120
        local now = EchoScenes.pose(t)
        for _, name in { "sag", "lidL", "lidR", "openL", "openR", "flight", "core", "shake" } do
            local a, b = (last :: any)[name], (now :: any)[name]
            assert(b >= 0 and b <= 1.0001, `{name} is {b} at {t}`)
            assert(math.abs(a - b) < 0.2, `{name} jumps at {t}`)
        end
        assert(math.abs(now.head.yaw - last.head.yaw) < 9, `its head jumps at {t}`)
        last = now
    end
    local after = EchoScenes.pose(EchoScenes.seconds)
    assert(after.openL < 0.01 and after.flight < 0.01 and after.lidL == 1, "it sits on your shoulder, awake")
end)

test("It flies out through the doorway, and down onto the crystal", function()
    local x, y, z = EchoScenes.flight(0)
    assert(x == 0 and y == EchoScenes.PerchHigh and z == Sanctuary.EchoZ, "from its perch")
    x, y, z = EchoScenes.flight(1)
    assert(math.abs(x) + math.abs(z) + math.abs(y - EchoScenes.CrystalHigh) < 1e-6, "to the top of the crystal")
    local wide, high = FeatherWall.Door.wide, FeatherWall.Door.sides
    local seconds = marks.lands - marks.flies
    local lx, ly, lz = EchoScenes.flight(0)
    for i = 1, 600 do
        x, y, z = EchoScenes.flight(i / 600)
        -- (Its wings are 3 studs across; the wall's upper feathers hang out in front of it.)
        if z < Sanctuary.WallZ + 5 then
            assert(math.abs(x) < wide / 2 - 2.5 and y > 2 and y < high - 2.5, `clear of the doorway at {x}, {y}, {z}`)
        end
        if y < EchoScenes.CrystalHigh - 0.5 then
            assert(math.sqrt(x * x + z * z) > 8, "round the crystal, not through it")
        end
        local speed = math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2 + (z - lz) ^ 2) * 600 / seconds
        assert(speed < 52, `{speed} studs a second is a cannonball, not an owl`)
        lx, ly, lz = x, y, z
    end
end)

test("Every line of the message has a picture, and time to be read", function()
    for i, line in EchoScenes.message do
        assert(table.find(LightPictures.ids, line.picture) ~= nil, `line {i} has a picture`)
        assert(line.seconds >= 1.4 + #line.text * 0.045, `line {i} stays long enough to read`)
        assert(EchoScenes.lineAt(i + 1) > EchoScenes.lineAt(i), "one after another")
    end
end)

test("A picture keeps its lines, stays in its frame, and moves smoothly", function()
    for _, id: LightPictures.PictureId in LightPictures.ids do
        local last = LightPictures.draw(id, 0)
        for i = 1, 100 do
            local now = LightPictures.draw(id, i / 100)
            assertEqual(#now, #last, `{id} has as many lines all the way`)
            for n, stroke in now do
                for _, at in { stroke.x1, stroke.x2 } do
                    assert(math.abs(at) <= 1.75, `{id}: line {n} is out at {at}`)
                end
                for _, at in { stroke.y1, stroke.y2 } do
                    assert(math.abs(at) <= 1.25, `{id}: line {n} is out at {at}, up or down`)
                end
                local moved = math.abs(stroke.x2 - last[n].x2) + math.abs(stroke.y2 - last[n].y2)
                assert(moved < 0.13, `{id}: line {n} jumps`)
                assertEqual(stroke.gold, last[n].gold, "and its colour")
            end
            last = now
        end
    end
end)

TestHelpers.finish("EchoScenes")
