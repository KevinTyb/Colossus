--!strict

local SlabCut = require("../src/shared/World/SlabCut")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local AREA: SlabCut.Rect = { x0 = 0, z0 = 0, x1 = 100, z1 = 100 }

local function inside(rect: SlabCut.Rect, x: number, z: number): boolean
    return x > rect.x0 and x < rect.x1 and z > rect.z0 and z < rect.z1
end

local function covered(pieces: { SlabCut.Rect }, x: number, z: number): boolean
    for _, piece in pieces do
        if inside(piece, x, z) then
            return true
        end
    end
    return false
end

local function noOverlaps(pieces: { SlabCut.Rect })
    for i, a in pieces do
        for j, b in pieces do
            if i < j then
                local overlapX = math.min(a.x1, b.x1) - math.max(a.x0, b.x0)
                local overlapZ = math.min(a.z1, b.z1) - math.max(a.z0, b.z0)
                assert(overlapX <= 0.01 or overlapZ <= 0.01, `pieces {i} and {j} overlap`)
            end
        end
    end
end

test("No holes leaves the whole area as one piece", function()
    local pieces = SlabCut.cut(AREA, {})
    assertEqual(#pieces, 1, "one piece")
    assertEqual(SlabCut.area(pieces), 10000, "full area")
end)

test("One hole in the middle makes a ring of pieces with the hole open", function()
    local hole: SlabCut.Rect = { x0 = 40, z0 = 30, x1 = 60, z1 = 50 }
    local pieces = SlabCut.cut(AREA, { hole })
    noOverlaps(pieces)
    assertEqual(SlabCut.area(pieces), 10000 - 400, "area minus the hole")
    assert(not covered(pieces, 50, 40), "hole open")
    assert(covered(pieces, 10, 10) and covered(pieces, 50, 80) and covered(pieces, 90, 40), "rest covered")
end)

test("Two holes, one running off the edge, stay open", function()
    local shaft: SlabCut.Rect = { x0 = 60, z0 = 60, x1 = 80, z1 = 70 }
    local stream: SlabCut.Rect = { x0 = 20, z0 = -10, x1 = 30, z1 = 80 }
    local pieces = SlabCut.cut(AREA, { shaft, stream })
    noOverlaps(pieces)
    assertEqual(SlabCut.area(pieces), 10000 - 200 - 800, "both holes taken out, clipped to the area")
    assert(not covered(pieces, 70, 65), "shaft open")
    assert(not covered(pieces, 25, 5) and not covered(pieces, 25, 75), "stream open")
    assert(covered(pieces, 25, 90), "ground past the stream's end")
    assert(covered(pieces, 45, 50) and covered(pieces, 90, 90), "rest covered")
end)

test("Holes that share columns don't make extra pieces", function()
    local a: SlabCut.Rect = { x0 = 10, z0 = 10, x1 = 20, z1 = 20 }
    local b: SlabCut.Rect = { x0 = 10, z0 = 50, x1 = 20, z1 = 60 }
    local pieces = SlabCut.cut(AREA, { a, b })
    noOverlaps(pieces)
    assertEqual(#pieces, 5, "left, three around the holes, right")
end)

TestHelpers.finish("SlabCut")
