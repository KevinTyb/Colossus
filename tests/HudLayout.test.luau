--!strict

local HudLayout = require("../src/shared/Ui/HudLayout")
local TestHelpers = require("./TestHelpers")
local TouchPlaces = require("../src/shared/Ui/TouchPlaces")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Desktop keeps full size and the wide layout", function()
    local layout = HudLayout.compute(1920, 1080)
    assertEqual(layout.scale, HudLayout.MaxScale, "a little larger than designed")
    assertEqual(layout.compact, false, "not compact")
    assertEqual(layout.portrait, false, "landscape")
end)

test("A landscape phone scales down and goes compact", function()
    -- A Galaxy S25 in landscape is roughly 915 x 412 points.
    local layout = HudLayout.compute(915, 412)
    assertEqual(layout.scale, HudLayout.MinScale, "scaled to the minimum")
    assertEqual(layout.compact, true, "compact")
    assertEqual(layout.portrait, false, "landscape")
end)

test("A portrait phone stacks the panels", function()
    local layout = HudLayout.compute(412, 915)
    assertEqual(layout.portrait, true, "portrait")
    assertEqual(layout.compact, true, "compact")
    assert(layout.scale >= HudLayout.MinScale and layout.scale <= 1, "scale in range")
end)

test("A tablet in between scales but stays readable", function()
    local layout = HudLayout.compute(1024, 768)
    assert(layout.scale > HudLayout.MinScale and layout.scale < 1, "partial scale")
    assertEqual(layout.compact, true, "narrower than the compact width")
end)

test("Unscaled width grows as the scale shrinks", function()
    local layout = HudLayout.compute(915, 412)
    assertEqual(HudLayout.unscaledWidth(915, layout), 915 / HudLayout.MinScale, "unscaled width")
end)

local SCREENS = {
    { 1920, 1080 },
    { 1280, 720 },
    { 1366, 768 },
    { 1100, 600 },
    { 1024, 768 },
    { 915, 412 },
    { 667, 375 },
    { 740, 340 },
    { 390, 844 },
    { 768, 1024 },
}

test("A boss's bar is on the screen and clear of the buttons", function()
    for _, screen in SCREENS do
        local width, height = screen[1], screen[2]
        local name = `{width} x {height}`
        local layout = HudLayout.compute(width, height)
        local wide, high = width / layout.scale, height / layout.scale
        local bar = HudLayout.bossBar(width, height)
        local left, right, foot = bar.x - bar.width / 2, bar.x + bar.width / 2, bar.y + HudLayout.BossBarHeight
        assert(left >= 20 and right <= wide - 20, `{name}: from {left} to {right} of {wide}`)
        assert(bar.y >= 0 and foot <= high - 10, `{name}: down to {foot} of {high}`)
        if layout.compact then
            -- Over the buttons for the right thumb.
            local jumpSize, _, fromBottom = TouchPlaces.jumpOn(width, height)
            for _, id: TouchPlaces.ButtonId in TouchPlaces.order do
                local place = TouchPlaces.of(id, jumpSize)
                local top = (height - fromBottom + place.y - place.size / 2) / layout.scale
                assert(foot < top, `{name}: down to {foot}, over the {id :: string} button at {top}`)
            end
        else
            -- The four stones in the corner start 260 from the right.
            assert(right < wide - 260, `{name}: over the stones in the corner`)
        end
    end
end)

test("The letters across the screen fit on one line", function()
    local count = #"THE CORRUPTED WARDEN IS NO MORE"
    for _, screen in SCREENS do
        local wide = screen[1] / HudLayout.compute(screen[1], screen[2]).scale
        local letters = HudLayout.bannerLetters(screen[1], screen[2], count)
        assert(letters >= 26 and letters <= 50, `{screen[1]} wide: letters of {letters}`)
        -- Measured: .52 of their size each; they grow by 7 in 100 while they show.
        assert(count * letters * 1.07 * 0.52 <= wide, `{screen[1]} wide: too long`)
    end
end)

test("A card of writing is on the screen, with room for its lines", function()
    for _, screen in SCREENS do
        local wide = screen[1] / HudLayout.compute(screen[1], screen[2]).scale
        local short = HudLayout.cardWidth(screen[1], screen[2], 10)
        local long = HudLayout.cardWidth(screen[1], screen[2], 400)
        assert(short >= math.min(540, wide - 32) and short <= long, `{screen[1]} wide: {short} for a short line`)
        assert(long <= wide - 30 and long <= 820, `{screen[1]} wide: {long} for a long line`)
    end
end)

TestHelpers.finish("HudLayout")
