--!strict

--[[
    How a boss moves: smoothly. Instead of jumping between walk targets, it has a
    velocity that eases towards the one it wants (quickly for a sudden beast, slowly
    for a flowing one), and it turns with a physical constraint rather than being
    snapped round, so every screen sees it glide. Dashes (a lunge, a charge, a leap
    aside) are straight committed moves that stop at a pier or a wall.

    It still walks with its Humanoid (server-owned physics, which Roblox replicates
    smoothly); this only decides which way and how fast, every frame.
]]

local BossArena = require(script.Parent.BossArena)

local BossMotion = {}

type Dash = {
    direction: Vector3,
    speed: number,
    -- Studs left to go, and when it gives up regardless.
    left: number,
    untilAt: number,
    -- A leap sails over the piers (it still keeps inside the room).
    overObstacles: boolean,
}

export type Motion = {
    root: BasePart,
    humanoid: Humanoid,
    align: AlignOrientation,
    -- Its velocity on the floor right now, the one it wants, and how fast it gets there.
    velocity: Vector3,
    wanted: Vector3,
    accel: number,
    dash: Dash?,
    -- Which way it is turning to face (flat), and how fast it may turn (radians a second).
    facing: Vector3,
}

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

function BossMotion.new(root: BasePart, humanoid: Humanoid): Motion
    humanoid.AutoRotate = false
    local attachment = Instance.new("Attachment")
    attachment.Name = "MotionAlign"
    attachment.Parent = root
    local align = Instance.new("AlignOrientation")
    align.Name = "Facing"
    align.Mode = Enum.OrientationAlignmentMode.OneAttachment
    align.Attachment0 = attachment
    align.RigidityEnabled = false
    align.Responsiveness = 35
    align.MaxTorque = math.huge
    align.MaxAngularVelocity = 8
    align.CFrame = root.CFrame.Rotation
    align.Parent = root
    local look = flat(root.CFrame.LookVector)
    return {
        root = root,
        humanoid = humanoid,
        align = align,
        velocity = Vector3.zero,
        wanted = Vector3.zero,
        accel = 60,
        dash = nil,
        facing = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1),
    }
end

-- The velocity it should ease towards (flat), and how quickly.
function BossMotion.want(m: Motion, velocity: Vector3, accel: number)
    m.wanted = flat(velocity)
    m.accel = accel
end

-- Slow to a stop.
function BossMotion.stop(m: Motion, accel: number)
    m.wanted = Vector3.zero
    m.accel = accel
    m.dash = nil
end

-- A committed straight move: `distance` studs at `speed`, for at most `seconds`.
function BossMotion.dash(
    m: Motion,
    direction: Vector3,
    speed: number,
    distance: number,
    seconds: number,
    overObstacles: boolean?
)
    local way = flat(direction)
    if way.Magnitude < 0.01 or distance <= 0 then
        return
    end
    m.dash = {
        direction = way.Unit,
        speed = speed,
        left = distance,
        untilAt = os.clock() + seconds,
        overObstacles = overObstacles == true,
    }
end

function BossMotion.dashing(m: Motion): boolean
    return m.dash ~= nil
end

-- Turn to face `point` (or keep facing the way it is), at up to `turnRate` radians a second.
function BossMotion.face(m: Motion, point: Vector3?, turnRate: number)
    if point ~= nil then
        local look = flat(point - m.root.Position)
        if look.Magnitude > 0.1 then
            m.facing = look.Unit
        end
    end
    m.align.MaxAngularVelocity = math.max(turnRate, 0.01)
end

-- Face a direction rather than a point.
function BossMotion.faceAlong(m: Motion, direction: Vector3, turnRate: number)
    local look = flat(direction)
    if look.Magnitude > 0.01 then
        m.facing = look.Unit
    end
    m.align.MaxAngularVelocity = math.max(turnRate, 0.01)
end

-- Straight to a place and facing (kneeling at its spot, a fresh start): no gliding.
function BossMotion.snap(m: Motion, at: CFrame)
    m.dash = nil
    m.velocity = Vector3.zero
    m.wanted = Vector3.zero
    m.root.AssemblyLinearVelocity = Vector3.zero
    m.root.AssemblyAngularVelocity = Vector3.zero
    m.root.CFrame = at
    local look = flat(at.LookVector)
    m.facing = if look.Magnitude > 0.01 then look.Unit else m.facing
    m.align.CFrame = CFrame.lookAt(Vector3.zero, m.facing)
    m.humanoid:Move(Vector3.zero)
end

-- One frame: ease the velocity, run any dash, and tell the Humanoid where to walk.
function BossMotion.update(m: Motion, dt: number, arena: BossArena.Arena?)
    local position = m.root.Position
    local dash = m.dash
    if dash ~= nil then
        local stepLength = dash.speed * dt
        local blocked = false
        if arena ~= nil then
            local ahead = position + dash.direction * (stepLength + 2.5)
            local inside = BossArena.clamp(arena, ahead, position.Y)
            local outside = (Vector3.new(inside.X, 0, inside.Z) - Vector3.new(ahead.X, 0, ahead.Z)).Magnitude > 0.5
            local pier = not dash.overObstacles and BossArena.obstacleAlong(arena, position, ahead, 1.5) ~= nil
            blocked = outside or pier
        end
        dash.left -= stepLength
        if blocked or dash.left <= 0 or os.clock() >= dash.untilAt then
            m.dash = nil
            m.velocity = if blocked then Vector3.zero else dash.direction * math.min(dash.speed, 20)
        else
            m.velocity = dash.direction * dash.speed
        end
    else
        local wanted = m.wanted
        if arena ~= nil then
            -- Never walk into a pier or a wall: slide along instead.
            local push = BossArena.wallPush(arena, position, 6)
            if push.Magnitude > 0 then
                local into = -wanted:Dot(push.Unit)
                if into > 0 then
                    wanted += push.Unit * into * push.Magnitude
                end
            end
            if wanted.Magnitude > 0.5 then
                local look = position + wanted.Unit * 6
                local around = BossArena.steer(arena, position, look, 4)
                local way = flat(around - position)
                if way.Magnitude > 0.1 then
                    wanted = way.Unit * wanted.Magnitude
                end
            end
        end
        local delta = wanted - m.velocity
        local most = m.accel * dt
        if delta.Magnitude > most then
            delta = delta.Unit * most
        end
        m.velocity += delta
    end
    local speed = m.velocity.Magnitude
    if speed < 0.25 then
        m.humanoid:Move(Vector3.zero)
    else
        -- Small changes in speed aren't worth sending to every screen.
        if math.abs(m.humanoid.WalkSpeed - speed) > 0.4 then
            m.humanoid.WalkSpeed = speed
        end
        m.humanoid:Move(m.velocity / speed)
    end
    m.align.CFrame = CFrame.lookAt(Vector3.zero, m.facing)
end

return BossMotion
