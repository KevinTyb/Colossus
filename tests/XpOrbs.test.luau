--!strict

local TestHelpers = require("./TestHelpers")
local XpOrbs = require("../src/shared/Combat/XpOrbs")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function sum(values: { number }): number
    local total = 0
    for _, value in values do
        total += value
    end
    return total
end

test("XP splits into orbs that add up exactly", function()
    for _, total in { 1, 2, 3, 7, 12, 20, 40, 120 } do
        local orbs = XpOrbs.split(total)
        assertEqual(sum(orbs), total, `total {total}`)
        assert(#orbs >= 1 and #orbs <= XpOrbs.MaxOrbs, `orb count for {total}`)
    end
    assertEqual(#XpOrbs.split(0), 0, "no XP, no orbs")
end)

test("Orbs are even, larger first", function()
    local orbs = XpOrbs.split(20)
    assertEqual(#orbs, 6, "six orbs")
    assertEqual(orbs[1], 4, "first gets the remainder")
    assertEqual(orbs[6], 3, "last is the base")
end)

local function orb(): XpOrbs.Orb
    return { id = 1, owner = 42, value = 5, position = { x = 0, y = 0, z = 0 }, expiresAt = 100 }
end

test("Only the owner can collect, close by, before it fades", function()
    assertEqual((XpOrbs.canCollect(orb(), 42, 5, 10)), true, "owner close by")
    local ok, reason = XpOrbs.canCollect(orb(), 7, 5, 10)
    assertEqual(ok, false, "someone else")
    assertEqual(reason, "NotYours", "reason")
    ok, reason = XpOrbs.canCollect(orb(), 42, XpOrbs.CollectRange + 1, 10)
    assertEqual(reason, "TooFar", "too far")
    ok, reason = XpOrbs.canCollect(orb(), 42, 5, 100)
    assertEqual(reason, "Expired", "faded")
    ok, reason = XpOrbs.canCollect(orb(), 42, 0 / 0, 10)
    assertEqual(reason, "TooFar", "NaN distance")
end)

TestHelpers.finish("XpOrbs")
