--!strict

local TrailPath = require("../src/shared/World/TrailPath")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function near(a: number, b: number, tolerance: number?): boolean
    return math.abs(a - b) <= (tolerance or 1e-3)
end

test("A straight trail is cut into equal pieces that add up to its length", function()
    local segments = TrailPath.segments({ { x = 0, z = 0 }, { x = 0, z = 100 } }, 10)
    assertEqual(#segments, 10)
    local total = 0
    for i, segment in segments do
        assert(near(segment.length, 10), `piece {i} is {segment.length} long`)
        assert(near(segment.x, 0) and near(segment.z, (i - 0.5) * 10), `piece {i} is off the line`)
        assert(near(segment.dx, 0) and near(segment.dz, 1), `piece {i} points the wrong way`)
        total += segment.length
    end
    assert(near(total, 100), "pieces don't add up to the trail")
end)

test("Pieces stretch evenly so there is no stub at the end", function()
    local segments = TrailPath.segments({ { x = 0, z = 0 }, { x = 104, z = 0 } }, 10)
    assertEqual(#segments, 10)
    assert(near(segments[1].length, 10.4), "pieces should share the extra length")
end)

test("A short trail is one piece", function()
    local segments = TrailPath.segments({ { x = 0, z = 0 }, { x = 3, z = 0 } }, 10)
    assertEqual(#segments, 1)
    assert(near(segments[1].length, 3), "the one piece covers the whole trail")
end)

test("The curve passes through every control point", function()
    local points = { { x = 0, z = 0 }, { x = 40, z = 30 }, { x = 80, z = 0 }, { x = 120, z = 40 } }
    local samples = TrailPath.sample(points)
    for _, point in points do
        local found = false
        for _, sample in samples do
            if near(sample.x, point.x) and near(sample.z, point.z) then
                found = true
            end
        end
        assert(found, `curve misses ({point.x}, {point.z})`)
    end
end)

test("Directions along a curve are unit length and pieces join up", function()
    local points = { { x = 0, z = 0 }, { x = 50, z = 40 }, { x = 120, z = 20 } }
    local segments = TrailPath.segments(points, 10)
    assert(TrailPath.length(points) > 120, "a curve is longer than its straight span")
    for i, segment in segments do
        assert(near(segment.dx * segment.dx + segment.dz * segment.dz, 1), `piece {i} direction is not unit`)
        if i > 1 then
            local previous = segments[i - 1]
            local gap = math.sqrt((segment.x - previous.x) ^ 2 + (segment.z - previous.z) ^ 2)
            assert(gap <= segment.length + 0.01, `pieces {i - 1} and {i} are too far apart`)
        end
    end
end)

test("A trail needs two points", function()
    local ok = pcall(TrailPath.sample, { { x = 0, z = 0 } })
    assert(not ok, "one point should error")
end)

TestHelpers.finish("TrailPath")
