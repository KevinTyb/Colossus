--!strict

--[[
    How a boss that never touches the ground moves (the Warden). It isn't a walking
    Humanoid: its root is anchored, and this carries it over the floor every frame, with
    a velocity that eases towards the one it wants, smooth rushes, and a turning speed. It
    can also fly along a path, up off the ground and down again.
    Every screen smooths what it is sent (client WardenActor).
]]

local BossArena = require(script.Parent.BossArena)

local BossGlide = {}

type Rush = { from: Vector3, way: Vector3, distance: number, seconds: number, at: number }

-- From one place to another (each the ground under it, or the air it stands on), `along`
-- saying how far it is at each moment, 0 to 1.
export type Path = { from: Vector3, to: Vector3, seconds: number, at: number, along: (k: number) -> number }

export type Glide = {
    root: BasePart,
    -- How high over the ground the root's middle is, and the ground's height.
    height: number,
    ground: number,
    -- How far it is off the ground.
    lift: number,
    velocity: Vector3,
    wanted: Vector3,
    accel: number,
    rush: Rush?,
    path: Path?,
    -- Which way it faces and wants to face (flat), and how fast it turns (radians a
    -- second).
    look: Vector3,
    facing: Vector3,
    turnRate: number,
}

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

function BossGlide.new(root: BasePart, height: number, ground: number): Glide
    return {
        root = root,
        height = height,
        ground = ground,
        lift = 0,
        velocity = Vector3.zero,
        wanted = Vector3.zero,
        accel = 20,
        rush = nil,
        path = nil,
        look = flat(root.CFrame.LookVector).Unit,
        facing = flat(root.CFrame.LookVector).Unit,
        turnRate = 3,
    }
end

-- The velocity it should ease towards (flat), and how quickly.
function BossGlide.want(g: Glide, velocity: Vector3, accel: number)
    g.wanted = flat(velocity)
    g.accel = accel
end

function BossGlide.stop(g: Glide, accel: number)
    g.wanted = Vector3.zero
    g.accel = accel
end

-- A smooth rush: `distance` studs along `way` in `seconds`, gathering speed and slowing.
function BossGlide.rush(g: Glide, way: Vector3, distance: number, seconds: number)
    local along = flat(way)
    if along.Magnitude < 0.01 or distance <= 0.1 then
        return
    end
    g.rush = { from = g.root.Position, way = along.Unit, distance = distance, seconds = seconds, at = 0 }
end

-- Where it is: the ground under it, or the air it stands on.
function BossGlide.place(g: Glide): Vector3
    local at = g.root.Position
    return Vector3.new(at.X, g.ground + g.lift, at.Z)
end

-- Off to `to` through the air, in `seconds`.
function BossGlide.fly(g: Glide, to: Vector3, seconds: number, along: (k: number) -> number): Path
    local path = { from = BossGlide.place(g), to = to, seconds = math.max(seconds, 0.01), at = 0, along = along }
    g.rush = nil
    g.path = path
    return path
end

-- Turn to face `point`, at up to `turnRate` radians a second.
function BossGlide.face(g: Glide, point: Vector3, turnRate: number)
    local look = flat(point - g.root.Position)
    if look.Magnitude > 0.1 then
        g.facing = look.Unit
    end
    g.turnRate = turnRate
end

-- Keep facing the way it is.
function BossGlide.hold(g: Glide)
    g.facing = g.look
end

-- Straight to a place on the ground (or `lift` over it), facing `look`.
function BossGlide.snap(g: Glide, at: Vector3, look: Vector3, lift: number?)
    g.rush, g.path = nil, nil
    g.lift = lift or 0
    g.velocity, g.wanted = Vector3.zero, Vector3.zero
    local way = flat(look)
    if way.Magnitude > 0.01 then
        g.look = way.Unit
    end
    g.facing = g.look
    local position = Vector3.new(at.X, g.ground + g.height + g.lift, at.Z)
    g.root.CFrame = CFrame.lookAt(position, position + g.look)
end

-- One frame further. `inside` keeps a point where it may be; how high it is follows from its
-- ground and how far it is off that.
function BossGlide.move(g: Glide, dt: number, inside: (point: Vector3) -> Vector3)
    local position = g.root.Position
    local rush, path = g.rush, g.path
    if path ~= nil then
        path.at += dt
        local k = math.clamp(path.at / path.seconds, 0, 1)
        position = path.from:Lerp(path.to, path.along(k))
        g.lift = position.Y - g.ground
        g.velocity, g.wanted = Vector3.zero, Vector3.zero
        if k >= 1 then
            g.path = nil
        end
    elseif rush ~= nil then
        rush.at += dt
        local k = math.clamp(rush.at / rush.seconds, 0, 1)
        local goal = rush.from + rush.way * rush.distance * (k * k * (3 - 2 * k))
        g.velocity = flat(goal - position) / math.max(dt, 1 / 240)
        position = goal
        if k >= 1 then
            g.rush = nil
            g.velocity = Vector3.zero
        end
    else
        local delta = g.wanted - g.velocity
        local most = g.accel * dt
        if delta.Magnitude > most then
            delta = delta.Unit * most
        end
        g.velocity += delta
        position += g.velocity * dt
    end
    local kept = inside(position)
    position = Vector3.new(kept.X, g.ground + g.height + g.lift, kept.Z)

    local cross = g.look.X * g.facing.Z - g.look.Z * g.facing.X
    local angle = math.atan2(cross, math.clamp(g.look:Dot(g.facing), -1, 1))
    local turn = math.clamp(angle, -g.turnRate * dt, g.turnRate * dt)
    g.look = Vector3.new(
        g.look.X * math.cos(turn) - g.look.Z * math.sin(turn),
        0,
        g.look.X * math.sin(turn) + g.look.Z * math.cos(turn)
    ).Unit
    g.root.CFrame = CFrame.lookAt(position, position + g.look)
end

function BossGlide.update(g: Glide, dt: number, arena: BossArena.Arena)
    BossGlide.move(g, dt, function(point: Vector3): Vector3
        return BossArena.clamp(arena, point, point.Y)
    end)
end

return BossGlide
