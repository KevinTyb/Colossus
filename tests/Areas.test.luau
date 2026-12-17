--!strict

local Areas = require("../src/shared/World/Areas")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local Shaft = require("../src/shared/World/Shaft")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function idAt(x: number, y: number, z: number): string?
    local area = Areas.at(x, y, z)
    return if area ~= nil then area.id else nil
end

test("Area centres are inside their own area", function()
    for _, area in Areas.surface do
        assertEqual(idAt(area.x, 0, area.z), area.id, `{area.id} centre`)
    end
end)

test("Open valley between areas is no area", function()
    assertEqual(idAt(120, 0, 400), nil, "south of the Camp road")
    assertEqual(idAt(450, 0, -100), nil, "far east")
end)

test("Anywhere underground is the Caverns", function()
    assertEqual(idAt(400, -30, 195), "Caverns", "in the cave")
    assertEqual(idAt(260, Areas.UndergroundY - 1, 155), "Caverns", "just down the shaft")
    assertEqual(idAt(220, 0, 195), "Quarry", "the Quarry floor above")
end)

test("Visit flags are real flags", function()
    local withFlags = 0
    for _, id in { "Camp", "Grove", "Quarry", "Caverns", "Basin", "Ruins", "Complex" } do
        local area = Areas.get(id :: Areas.AreaId)
        if area.visitFlag ~= nil then
            withFlags += 1
            assert(PlayerFlags.isFlagId(area.visitFlag), `{id} has an unknown flag`)
            assert(not PlayerFlags.isClientSettable(area.visitFlag), `{id}'s flag must be server-only`)
        end
    end
    assertEqual(withFlags, 3, "Quarry, Caverns and Ruins")
end)

test("Surface areas don't overlap", function()
    for i, a in Areas.surface do
        for j = i + 1, #Areas.surface do
            local b = Areas.surface[j]
            local gap = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
            assert(gap >= a.radius + b.radius, `{a.id} and {b.id} overlap`)
        end
    end
end)

test("Only a Tier II strike clears the shaft, once", function()
    assertEqual(Shaft.strike(1, false), "TooWeak", "Basic Gauntlet")
    assertEqual(Shaft.strike(2, false), "Cleared", "Reinforced Gauntlet")
    assertEqual(Shaft.strike(3, false), "Cleared", "a later tier")
    assertEqual(Shaft.strike(2, true), "AlreadyClear", "already cleared")
    assert(PlayerFlags.isFlagId(Shaft.Flag), "shaft flag is a real flag")
    assert(not PlayerFlags.isClientSettable(Shaft.Flag), "only the server clears the shaft")
end)

TestHelpers.finish("Areas")
