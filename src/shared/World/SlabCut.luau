--!strict

--[[
    Splits a flat rectangle into the fewest simple strips that leave given holes open,
    so the ground can be one set of parts with gaps for the Caverns shaft and the Camp
    stream. Pure maths on numbers (no Roblox types), so Lune tests can check it.

    Works in columns: every hole edge along x starts a new column, and each column is
    cut into pieces along z around the holes that cross it. Neighbouring columns with
    the same pieces are merged back into one.
]]

export type Rect = { x0: number, z0: number, x1: number, z1: number }

local SlabCut = {}

local EPSILON = 0.01

local function sortedUnique(values: { number }): { number }
    table.sort(values)
    local out: { number } = {}
    for _, value in values do
        if #out == 0 or value - out[#out] > EPSILON then
            table.insert(out, value)
        end
    end
    return out
end

-- The z ranges of [z0, z1] not covered by the holes that span the column [x0, x1].
local function openRanges(area: Rect, holes: { Rect }, x0: number, x1: number): { { number } }
    local covered: { { number } } = {}
    for _, hole in holes do
        if hole.x0 < x1 - EPSILON and hole.x1 > x0 + EPSILON then
            table.insert(covered, { math.max(hole.z0, area.z0), math.min(hole.z1, area.z1) })
        end
    end
    table.sort(covered, function(a, b)
        return a[1] < b[1]
    end)
    local ranges: { { number } } = {}
    local z = area.z0
    for _, range in covered do
        if range[1] - z > EPSILON then
            table.insert(ranges, { z, range[1] })
        end
        z = math.max(z, range[2])
    end
    if area.z1 - z > EPSILON then
        table.insert(ranges, { z, area.z1 })
    end
    return ranges
end

local function sameRanges(a: { { number } }, b: { { number } }): boolean
    if #a ~= #b then
        return false
    end
    for i, range in a do
        if math.abs(range[1] - b[i][1]) > EPSILON or math.abs(range[2] - b[i][2]) > EPSILON then
            return false
        end
    end
    return true
end

-- Rectangles covering `area` except the holes (holes may stick out past the area).
function SlabCut.cut(area: Rect, holes: { Rect }): { Rect }
    local xs: { number } = { area.x0, area.x1 }
    for _, hole in holes do
        for _, x in { hole.x0, hole.x1 } do
            if x > area.x0 and x < area.x1 then
                table.insert(xs, x)
            end
        end
    end
    xs = sortedUnique(xs)

    local pieces: { Rect } = {}
    local columnStart = xs[1]
    local current = openRanges(area, holes, xs[1], xs[2])
    local function flush(x1: number)
        for _, range in current do
            table.insert(pieces, { x0 = columnStart, z0 = range[1], x1 = x1, z1 = range[2] })
        end
    end
    for i = 2, #xs - 1 do
        local nextRanges = openRanges(area, holes, xs[i], xs[i + 1])
        if not sameRanges(current, nextRanges) then
            flush(xs[i])
            columnStart = xs[i]
            current = nextRanges
        end
    end
    flush(xs[#xs])
    return pieces
end

-- Total area of some rectangles (for tests).
function SlabCut.area(rects: { Rect }): number
    local total = 0
    for _, rect in rects do
        total += (rect.x1 - rect.x0) * (rect.z1 - rect.z0)
    end
    return total
end

return SlabCut
