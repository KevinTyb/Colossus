--!strict

local Armour = require("../src/shared/Dungeon/Armour")
local ArmourSets = require("../src/shared/Dungeon/ArmourSets")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("From the first day there is a set of every rarity", function()
    for tryOut = 0, 4 do
        local has: { [string]: boolean } = {}
        for _, set in ArmourSets.open(1, tryOut) do
            assert(not has[set.id], `{set.id}: twice`)
            has[set.id], has[set.rarity] = true, true
        end
        for _, rarity in Armour.rarities do
            assert(has[rarity.id], `{tryOut} weekly ones open, but none is {rarity.id}`)
        end
    end
    assertEqual(#ArmourSets.open(1, 99), #ArmourSets.all, "never more than there are")
end)

test("A piece is of a set of its rarity, and this week's comes twice as often", function()
    for tryOut = 0, 4 do
        for week = 1, 9 do
            local star = ArmourSets.ofWeek(week, tryOut)
            for _, rarity in Armour.rarities do
                local counts: { [string]: number } = {}
                for i = 0, 1199 do
                    local set = ArmourSets.pick(rarity.id, week, tryOut, i / 1200)
                    assertEqual(ArmourSets.rarity(set), rarity.id, set)
                    counts[set] = (counts[set] or 0) + 1
                end
                for _, set in ArmourSets.open(week, tryOut) do
                    if set.rarity ~= rarity.id then
                        continue
                    end
                    assert((counts[set.id] or 0) > 0, `{set.id} never comes`)
                    if star.rarity == rarity.id and set.id ~= star.id then
                        assert(math.abs(counts[star.id] / counts[set.id] - 2) < 0.02, `{star.id} and {set.id}`)
                    end
                end
            end
        end
    end
end)

test("The sets that no boss wears take turns at being this week's", function()
    local seen, many = {} :: { [string]: boolean }, 0
    for week = 1, 8 do
        local star = ArmourSets.ofWeek(week, 4)
        assert(star.id ~= "Restorer" and star.id ~= "ScrapKing", `{star.id} is nobody's turn`)
        if not seen[star.id] then
            many += 1
        end
        seen[star.id] = true
    end
    assertEqual(many, 8, "each of them once in eight weeks")
end)

TestHelpers.finish("ArmourSets")
