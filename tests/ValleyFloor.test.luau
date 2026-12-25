--!strict

local TestHelpers = require("./TestHelpers")
local ValleyFloor = require("../src/server/World/ValleyFloor")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function count(floor: ValleyFloor.Floor<string>, value: string): number
    local n = 0
    for _, cell in floor.cells do
        if cell == value then
            n += 1
        end
    end
    return n
end

test("A new floor covers its area out to whole voxels, all one material", function()
    local floor = ValleyFloor.new(0, 0, 41, 40, "grass")
    assertEqual(floor.minX, -24)
    assertEqual(floor.minZ, -20)
    assertEqual(floor.nx, 12)
    assertEqual(floor.nz, 10)
    assertEqual(count(floor, "grass"), 120)
end)

test("at reads the column under a point, and nothing off the floor", function()
    local floor = ValleyFloor.new(0, 0, 40, 40, "grass")
    floor.cells[1] = "stone"
    assertEqual(ValleyFloor.at(floor, -19, -19), "stone")
    assertEqual(ValleyFloor.at(floor, -15, -19), "grass")
    assertEqual(ValleyFloor.at(floor, 25, 0), nil)
end)

test("A disc paints the columns whose centres are inside it", function()
    local floor = ValleyFloor.new(0, 0, 80, 80, "grass")
    ValleyFloor.disc(floor, 0, 0, 10, "cobble")
    assertEqual(ValleyFloor.at(floor, 1, 1), "cobble")
    assertEqual(ValleyFloor.at(floor, 7, 7), "cobble") -- centre (6, 6) is 8.5 away
    assertEqual(ValleyFloor.at(floor, 9, 9), "grass") -- centre (10, 10) is 14 away
    -- Centres at 2 and 6 either side are inside; (10, 2) is just over 10 away.
    assertEqual(count(floor, "cobble"), 16)
end)

test("A disc off the edge of the floor paints only what is on it", function()
    local floor = ValleyFloor.new(0, 0, 40, 40, "grass")
    ValleyFloor.disc(floor, 30, 0, 14, "sand")
    assert(count(floor, "sand") > 0, "the overlap should be painted")
    assertEqual(ValleyFloor.at(floor, -18, 0), "grass")
end)

test("A lane paints a band along its line and stops round at its ends", function()
    local floor = ValleyFloor.new(0, 0, 100, 100, "grass")
    ValleyFloor.lane(floor, -30, 0, 30, 0, 4, "earth")
    assertEqual(ValleyFloor.at(floor, 0, 1), "earth")
    assertEqual(ValleyFloor.at(floor, 29, -1), "earth")
    assertEqual(ValleyFloor.at(floor, 0, 9), "grass")
    assertEqual(ValleyFloor.at(floor, 41, 1), "grass")
end)

test("A turned rectangle paints along its own axes", function()
    local floor = ValleyFloor.new(0, 0, 100, 100, "grass")
    -- 40 long along X and 6 wide, turned 90 degrees: now long along Z.
    ValleyFloor.rect(floor, 0, 0, 40, 6, math.pi / 2, "slate")
    assertEqual(ValleyFloor.at(floor, 1, 17), "slate")
    assertEqual(ValleyFloor.at(floor, 17, 1), "grass")
end)

test("Painting only changes materials, so the column count never changes", function()
    local floor = ValleyFloor.new(0, 0, 60, 60, "grass")
    local before = #floor.cells
    ValleyFloor.disc(floor, 0, 0, 100, "air")
    assertEqual(#floor.cells, before)
    assertEqual(count(floor, "air"), before)
end)

TestHelpers.finish("ValleyFloor")
