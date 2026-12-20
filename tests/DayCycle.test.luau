--!strict

local DayCycle = require("../src/shared/World/DayCycle")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local CYCLE = DayCycle.DayMinutes * 60

local function near(a: number, b: number): boolean
    return math.abs(a - b) < 1e-6
end

test("The day starts at 06:00, ends at 19:00, and the night runs round to 06:00", function()
    assert(near(DayCycle.clockAt(0), 6), "start of the day")
    assert(near(DayCycle.clockAt(CYCLE * DayCycle.DayShare), 19), "dusk")
    assert(near(DayCycle.clockAt(CYCLE * 0.99999), 6) or DayCycle.clockAt(CYCLE * 0.99999) > 5.9, "back to dawn")
    assert(near(DayCycle.clockAt(CYCLE * 3.25), DayCycle.clockAt(CYCLE * 0.25)), "repeats every cycle")
end)

test("The night is shorter than the day", function()
    assert(DayCycle.DayShare > 0.5, "more day than night")
end)

test("Night is 0 at noon, 1 at midnight, and eases in between", function()
    assertEqual(DayCycle.nightAt(12), 0, "noon")
    assertEqual(DayCycle.nightAt(0), 1, "midnight")
    assertEqual(DayCycle.nightAt(23), 1, "late night")
    local dusk = DayCycle.nightAt(19.2)
    assert(dusk > 0 and dusk < 1, "dusk is in between")
    local dawn = DayCycle.nightAt(6)
    assert(dawn > 0 and dawn < 1, "dawn is in between")
end)

test("Rain stays between 0 and 1, comes now and then, and fades at the edges", function()
    local slot = DayCycle.WeatherSlotMinutes * 60
    local rainy, checked = 0, 0
    for s = 0, 499 do
        checked += 1
        local middle = DayCycle.rainAt(s * slot + slot / 2)
        assert(middle >= 0 and middle <= 1, "in range")
        if middle > 0.99 then
            rainy += 1
            assert(DayCycle.rainAt(s * slot + 1) < 0.05, "starts light")
        end
    end
    local share = rainy / checked
    assert(share > 0.1 and share < 0.35, `rains now and then ({share})`)
end)

test("Wind is a breeze that picks up in the rain", function()
    for t = 0, 600, 37 do
        local calm = DayCycle.windAt(t, 0)
        assert(calm > 2 and calm < 16, "a breeze")
        assert(DayCycle.windAt(t, 1) > calm, "stronger in rain")
    end
end)

test("Lanterns light at the end of the sunset and go out after sunrise", function()
    assertEqual(DayCycle.lampsAt(14), 0, "off in the afternoon")
    assert(DayCycle.lampsAt(18.7) > 0.99, "on as the sun goes down")
    assert(DayCycle.lampsAt(18.7) > DayCycle.nightAt(18.7), "before full night")
    assertEqual(DayCycle.lampsAt(0), 1, "on at midnight")
    assertEqual(DayCycle.lampsAt(8), 0, "off in the morning")
end)

TestHelpers.finish("DayCycle")
