--!strict

--[[
    The shape of a trail: a smooth curve through a few control points on the ground,
    cut into equal-length pieces that tile it end to end. Pure maths on {x, z} points,
    so it runs (and is tested) outside Roblox.
]]

local TrailPath = {}

export type Point = { x: number, z: number }
-- One piece of trail: its middle, the unit direction it runs along, its length, and
-- how far along the trail its middle is.
export type Segment = { x: number, z: number, dx: number, dz: number, length: number, distance: number }

-- Samples per span between two control points; plenty for gentle valley curves.
local STEPS = 24

local function catmullRom(p0: Point, p1: Point, p2: Point, p3: Point, t: number): Point
    local t2, t3 = t * t, t * t * t
    local function axis(a: number, b: number, c: number, d: number): number
        return 0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
    end
    return { x = axis(p0.x, p1.x, p2.x, p3.x), z = axis(p0.z, p1.z, p2.z, p3.z) }
end

-- A dense polyline along the curve, passing through every control point.
function TrailPath.sample(points: { Point }): { Point }
    assert(#points >= 2, "a trail needs at least two points")
    local out: { Point } = { { x = points[1].x, z = points[1].z } }
    for i = 1, #points - 1 do
        local p0 = points[math.max(i - 1, 1)]
        local p1, p2 = points[i], points[i + 1]
        local p3 = points[math.min(i + 2, #points)]
        for step = 1, STEPS do
            table.insert(out, catmullRom(p0, p1, p2, p3, step / STEPS))
        end
    end
    return out
end

local function distance(a: Point, b: Point): number
    return math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
end

-- The total length of the curve.
function TrailPath.length(points: { Point }): number
    local samples = TrailPath.sample(points)
    local total = 0
    for i = 2, #samples do
        total += distance(samples[i - 1], samples[i])
    end
    return total
end

--[[
    Cuts the curve into pieces about `pieceLength` long. Every piece is the same length
    (the total divided evenly), so they meet end to end with no stub at the finish.
]]
function TrailPath.segments(points: { Point }, pieceLength: number): { Segment }
    assert(pieceLength > 0, "pieceLength must be positive")
    local samples = TrailPath.sample(points)
    local cumulative: { number } = { 0 }
    for i = 2, #samples do
        cumulative[i] = cumulative[i - 1] + distance(samples[i - 1], samples[i])
    end
    local total = cumulative[#samples]
    local count = math.max(1, math.floor(total / pieceLength + 0.5))
    local length = total / count

    -- The point `along` studs from the start, walking the samples.
    local cursor = 2
    local function at(along: number): Point
        while cursor < #samples and cumulative[cursor] < along do
            cursor += 1
        end
        local a, b = samples[cursor - 1], samples[cursor]
        local span = cumulative[cursor] - cumulative[cursor - 1]
        local t = if span > 0 then math.clamp((along - cumulative[cursor - 1]) / span, 0, 1) else 0
        return { x = a.x + (b.x - a.x) * t, z = a.z + (b.z - a.z) * t }
    end

    local segments: { Segment } = {}
    for i = 1, count do
        local startAt = at((i - 1) * length)
        local middle = at((i - 0.5) * length)
        local finish = at(i * length)
        local dx, dz = finish.x - startAt.x, finish.z - startAt.z
        local span = math.sqrt(dx * dx + dz * dz)
        if span < 1e-6 then
            dx, dz, span = 0, 1, 1
        end
        table.insert(segments, {
            x = middle.x,
            z = middle.z,
            dx = dx / span,
            dz = dz / span,
            length = length,
            distance = (i - 0.5) * length,
        })
    end
    return segments
end

return TrailPath
