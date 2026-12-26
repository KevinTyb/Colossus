--!strict

local HudLayout = require("../src/shared/Ui/HudLayout")
local TestHelpers = require("./TestHelpers")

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

TestHelpers.finish("HudLayout")
