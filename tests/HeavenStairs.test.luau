--!strict

local HeavenStairs = require("../src/shared/World/HeavenStairs")
local TestHelpers = require("./TestHelpers")
local WardenArena = require("../src/shared/World/WardenArena")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function apart(a: HeavenStairs.Place, b: HeavenStairs.Place): number
    return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

test("They begin behind where the Warden stood and lead away from the door", function()
    local foot = HeavenStairs.along(0)
    assertEqual(foot.y, 0, "on the ground")
    assert(foot.z < WardenArena.WardenZ - 20, "clear of him, and of his head")
    assert(HeavenStairs.along(0.1).z < foot.z, "away from the door")
end)

test("All of them are inside the field's unseen walls", function()
    local reach = WardenArena.HalfSize - HeavenStairs.Width / 2
    for index = 1, HeavenStairs.Steps do
        local place = HeavenStairs.step(index)
        assert(math.abs(place.x) < reach and math.abs(place.z) < reach, `step {index}`)
    end
    local middle, gate = HeavenStairs.landing()
    for _, place in { middle, gate } do
        assert(math.abs(place.x) < reach and math.abs(place.z) < reach, "the top")
    end
end)

test("Each step is one higher than the last and close enough to touch it", function()
    for index = 2, HeavenStairs.Steps do
        local last, place = HeavenStairs.step(index - 1), HeavenStairs.step(index)
        assertEqual(place.y - last.y, HeavenStairs.Rise, `step {index}`)
        assert(apart(last, place) <= HeavenStairs.depth(), `step {index} has no gap`)
    end
end)

test("What you walk on follows the steps, all the way up", function()
    local count = HeavenStairs.ramps()
    local first = HeavenStairs.ramp(1)
    assertEqual(first.y, 0, "from the ground")
    for index = 2, count do
        local _, before = HeavenStairs.ramp(index - 1)
        local from = HeavenStairs.ramp(index)
        assert(apart(before, from) < 0.001 and math.abs(before.y - from.y) < 0.001, `piece {index} joins on`)
    end
    local _, top = HeavenStairs.ramp(count)
    local middle, gate, edge = HeavenStairs.landing()
    assertEqual(edge.y, top.y + HeavenStairs.Rise, "one step up to the flat part at the top")
    assertEqual(edge.y, HeavenStairs.step(HeavenStairs.Steps).y + HeavenStairs.Rise, "higher than the last step")
    assert(apart(top, edge) < 0.001, "which begins where they end")
    assert(apart(edge, gate) > apart(edge, middle) and apart(edge, gate) < HeavenStairs.Landing, "the gate is on it")
end)

test("The way up points up the stairs", function()
    for i = 0, 9 do
        local here, on = HeavenStairs.along(i / 10), HeavenStairs.along(i / 10 + 0.001)
        local far = apart(here, on)
        assert(math.abs((on.x - here.x) / far + math.sin(here.yaw)) < 0.01, `x at {i}`)
        assert(math.abs((on.z - here.z) / far + math.cos(here.yaw)) < 0.01, `z at {i}`)
    end
end)

test("They come out of the light one after another, from the ground up", function()
    assertEqual(HeavenStairs.growth(0), 0, "none yet")
    assertEqual(HeavenStairs.growth(1), 1, "all of them")
    assertEqual(HeavenStairs.shown(1, 0), 0, "none yet")
    for index = 1, HeavenStairs.Steps do
        assert(HeavenStairs.shown(index, 1) > 0.999, `step {index} is there at the end`)
    end
    for grown = 1, 9 do
        for index = 2, HeavenStairs.Steps do
            assert(
                HeavenStairs.shown(index, grown / 10) <= HeavenStairs.shown(index - 1, grown / 10),
                "never before the one below it"
            )
        end
    end
end)

TestHelpers.finish("HeavenStairs")
