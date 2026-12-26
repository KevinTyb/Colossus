--!strict

local Areas = require("../src/shared/World/Areas")
local PlayerFlags = require("../src/shared/Config/PlayerFlags")
local HeartPulse = require("../src/shared/World/HeartPulse")
local Shaft = require("../src/shared/World/Shaft")
local Sanctuary = require("../src/shared/World/Sanctuary")
local TestHelpers = require("./TestHelpers")
local WardenArena = require("../src/shared/World/WardenArena")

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

test("Under the Archive's west edge is the Vault, not the Caverns", function()
    assertEqual(idAt(-322, -20, -226), "Vault", "the landing")
    assertEqual(idAt(-322, 0, -226), nil, "the valley above it")
    assertEqual(idAt(400, -30, 195), "Caverns", "the Caverns are still the Caverns")
end)

test("Under the temple is the Undercroft", function()
    assertEqual(idAt(-275, -48, -341), "Undercroft", "the arena floor")
    assertEqual(idAt(-212, -20, -300), "Undercroft", "the descent")
    assertEqual(idAt(-230, 5, -289), "Complex", "the temple above")
end)

test("Through the Vault door is the Warden's field, far from everything else", function()
    assertEqual(idAt(WardenArena.X, WardenArena.Y + 3, WardenArena.Z), "WardenArena", "the field")
    assertEqual(idAt(WardenArena.X, WardenArena.Y - 40, WardenArena.Z), "WardenArena", "just under it")
    for _, area in Areas.surface do
        assert(not WardenArena.contains(area.x, 0, area.z), `{area.id} is outside the Warden's night`)
    end
end)

test("At the top of the stairs of light is the sanctuary", function()
    assertEqual(idAt(Sanctuary.X, Sanctuary.Y + 3, Sanctuary.Z + Sanctuary.ArriveZ), "Sanctuary", "where you arrive")
    for _, area in Areas.surface do
        assert(not Sanctuary.contains(area.x, 0, area.z), `{area.id} is nowhere near it`)
    end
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
    assertEqual(withFlags, 4, "Quarry, Caverns, Ruins and the Archive")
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

test("The heart beats twice, then rests, staying within its range", function()
    local lowest, highest = 1, 0
    for i = 0, 259 do
        local level = HeartPulse.level(i / 100)
        lowest = math.min(lowest, level)
        highest = math.max(highest, level)
    end
    assert(highest > 0.95, `peaks near full ({highest})`)
    assert(lowest >= HeartPulse.Rest - 1e-6 and lowest < HeartPulse.Rest + 0.01, `rests at Rest ({lowest})`)
    local period = HeartPulse.Period
    assert(math.abs(HeartPulse.level(0.5) - HeartPulse.level(0.5 + period)) < 1e-9, "repeats every period")
    assert(HeartPulse.level(period * 0.12) > HeartPulse.level(period * 0.21), "a dip between the two beats")
    assert(HeartPulse.level(period * 0.3) > HeartPulse.level(period * 0.21), "the second beat")
end)

TestHelpers.finish("Areas")
