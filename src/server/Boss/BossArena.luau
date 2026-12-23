--!strict

--[[
    A boss arena's shape: the invisible box of the room (BossArena tag), the piers in
    it (BossObstacle), and the spot just inside the gate (BossEntry). The boss never
    collides with anything, so it keeps to the floor and round the piers by these
    sums instead.
]]

local BossArena = {}

export type Arena = {
    box: BasePart,
    obstacles: { BasePart },
    entry: BasePart?,
    -- How far the boss keeps from the walls.
    wallInset: number,
}

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

function BossArena.new(box: BasePart, obstacles: { BasePart }, entry: BasePart?, wallInset: number): Arena
    return { box = box, obstacles = obstacles, entry = entry, wallInset = wallInset }
end

-- Inside the room, or within `margin` studs of it.
function BossArena.inside(arena: Arena, position: Vector3, margin: number): boolean
    local box = arena.box
    local p = box.CFrame:PointToObjectSpace(position)
    local half = box.Size / 2 + Vector3.new(margin, margin, margin)
    return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- The point, kept on the floor (at height `y`) and away from the walls.
function BossArena.clamp(arena: Arena, point: Vector3, y: number): Vector3
    local box = arena.box
    local p = box.CFrame:PointToObjectSpace(point)
    local hx = box.Size.X / 2 - arena.wallInset
    local hz = box.Size.Z / 2 - arena.wallInset
    local clamped = box.CFrame:PointToWorldSpace(Vector3.new(math.clamp(p.X, -hx, hx), p.Y, math.clamp(p.Z, -hz, hz)))
    return Vector3.new(clamped.X, y, clamped.Z)
end

-- A push back towards the middle when `position` is within `range` studs of a wall
-- (0 far from the walls, up to 1 right at the edge of where it may go).
function BossArena.wallPush(arena: Arena, position: Vector3, range: number): Vector3
    local box = arena.box
    local p = box.CFrame:PointToObjectSpace(position)
    local hx = box.Size.X / 2 - arena.wallInset
    local hz = box.Size.Z / 2 - arena.wallInset
    local push = Vector3.zero
    local function along(value: number, half: number, axis: Vector3)
        local gap = half - math.abs(value)
        if gap < range then
            local strength = math.clamp(1 - gap / range, 0, 1)
            push -= axis * math.sign(value) * strength
        end
    end
    along(p.X, hx, Vector3.xAxis)
    along(p.Z, hz, Vector3.zAxis)
    return flat(box.CFrame:VectorToWorldSpace(push))
end

-- Where a straight walk from `from` to `goal` first runs into a pier (grown by the
-- margin), as a distance along the way, or nil if the way is clear.
function BossArena.obstacleAlong(arena: Arena, from: Vector3, goal: Vector3, margin: number): (number?, BasePart?)
    local way = flat(goal - from)
    local length = way.Magnitude
    if length < 0.1 then
        return nil, nil
    end
    local best: number? = nil
    local bestPart: BasePart? = nil
    for _, part in arena.obstacles do
        -- A slab test in the pier's own frame, on the floor plane.
        local a = part.CFrame:PointToObjectSpace(from)
        local b = part.CFrame:PointToObjectSpace(goal)
        local hx = part.Size.X / 2 + margin
        local hz = part.Size.Z / 2 + margin
        local t0, t1 = 0, 1
        local clear = false
        for _, axis in { { a.X, b.X, hx }, { a.Z, b.Z, hz } } do
            local p0, p1, h = axis[1], axis[2], axis[3]
            local d = p1 - p0
            if math.abs(d) < 1e-6 then
                if math.abs(p0) > h then
                    clear = true
                end
            else
                local ta = (-h - p0) / d
                local tb = (h - p0) / d
                if ta > tb then
                    ta, tb = tb, ta
                end
                t0 = math.max(t0, ta)
                t1 = math.min(t1, tb)
                if t0 > t1 then
                    clear = true
                end
            end
        end
        if not clear then
            local at = t0 * length
            if best == nil or at < best then
                best = at
                bestPart = part
            end
        end
    end
    return best, bestPart
end

-- The way to head from `from` towards `goal`: straight there, or round the side of a
-- pier in the way.
function BossArena.steer(arena: Arena, from: Vector3, goal: Vector3, margin: number): Vector3
    local at, part = BossArena.obstacleAlong(arena, from, goal, margin)
    if at == nil or part == nil then
        return goal
    end
    local centre = part.Position
    local way = flat(goal - from).Unit
    local side = Vector3.new(-way.Z, 0, way.X)
    -- Round whichever side of the pier is nearer the straight line.
    local sign = if side:Dot(flat(centre - from)) > 0 then -1 else 1
    local radius = math.max(part.Size.X, part.Size.Z) / 2 * 1.42 + margin + 2
    return Vector3.new(centre.X, from.Y, centre.Z) + side * sign * radius
end

-- A spot on the floor near `near` (within `spread` studs), inside the room and clear
-- of the piers, at height `y`.
function BossArena.spotNear(arena: Arena, near: Vector3, spread: number, y: number, random: Random): Vector3
    for _ = 1, 8 do
        local angle = random:NextNumber(0, math.pi * 2)
        local distance = math.sqrt(random:NextNumber()) * spread
        local point = BossArena.clamp(arena, near + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance, y)
        local blocked = BossArena.obstacleAlong(arena, point, point + Vector3.new(0.2, 0, 0.2), 1)
        if blocked == nil then
            return point
        end
    end
    return BossArena.clamp(arena, near, y)
end

return BossArena
