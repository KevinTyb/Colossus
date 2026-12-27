--!strict

--[[
    What hangs loose on the swordswoman: her hair, the tails of her coat and its two skirts in
    front (the chains of Config/DuelRig). Each is a string of points that fall, trail behind her
    when she moves and swing on when she stops. They never go through her legs or the floor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local DuelRig = require(Config:WaitForChild("DuelRig"))

-- Studs a second, a second. Less than real: it's heavy cloth in thick air.
local GRAVITY = 40
-- What is left of a point's speed after a second in the air.
local DRAG = 0.03
-- How strongly a point is drawn back to where it hangs on her (a share a second): cloth is cut to
-- a shape, and hair is bound.
local SHAPE = 2.2
local STEP_SECONDS, STEPS_AT_MOST = 1 / 90, 6
-- She was put somewhere else, rather than went there.
local SNAP_DISTANCE = 12
-- In a blow it all flies: this much of its weight and its shape is left.
local FLYING_GRAVITY, FLYING_SHAPE = 0.42, 0.4
-- It never stands up higher than this share of its length, unless she falls this fast (studs a
-- second): then it streams up behind her.
local STANDS_UP, FALLS_FAST = 0.3, 30
-- How far behind her legs the coat stays (or in front of them), and how far over the floor.
local OFF_LEGS, OFF_FLOOR = 0.42, 0.15
-- Her hair stays behind her head (its own +Z).
local OFF_HEAD = 0.3
-- The breeze that keeps them moving when she stands.
local BREEZE = 3.4

local AT: { [string]: Vector3 } = {}
for _, joint in DuelRig.Joints do
    AT[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
end

type Strand = {
    on: string,
    joints: { string },
    -- Where each point hangs, from the joint the chain hangs on; and how far apart they are.
    rest: { Vector3 },
    long: { number },
    -- How each piece is turned while the chain hangs like that.
    straight: { CFrame },
    points: { Vector3 },
    before: { Vector3 },
    -- Which side of her legs it hangs on: 1 behind them, -1 in front, 0 for her hair.
    side: number,
}
export type Cloth = { strands: { Strand }, left: number, isPlaced: boolean, time: number, height: number }
export type Frames = { [string]: CFrame }

local DuelistCloth = {}

-- A piece that hangs from `at` to `below`, its back turned towards `back`.
local function hanging(at: Vector3, below: Vector3, back: Vector3): CFrame
    local y = at - below
    y = if y.Magnitude > 0.001 then y.Unit else Vector3.yAxis
    local z = back - y * back:Dot(y)
    z = if z.Magnitude > 0.05 then z.Unit else y:Cross(Vector3.xAxis).Unit
    return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

function DuelistCloth.new(): Cloth
    local strands: { Strand } = {}
    for _, chain in DuelRig.Chains do
        local rest: { Vector3 } = {}
        for i, name in chain.joints do
            rest[i] = AT[name] - AT[chain.on]
        end
        table.insert(rest, Vector3.new(chain.tip[1], chain.tip[2], chain.tip[3]) - AT[chain.on])
        local long: { number } = {}
        local straight: { CFrame } = {}
        for i = 2, #rest do
            long[i] = (rest[i] - rest[i - 1]).Magnitude
            straight[i - 1] = hanging(rest[i - 1], rest[i], Vector3.zAxis).Rotation:Inverse()
        end
        table.insert(strands, {
            on = chain.on,
            joints = chain.joints,
            rest = rest,
            long = long,
            straight = straight,
            points = table.clone(rest),
            before = table.clone(rest),
            side = if chain.on ~= "Hips" then 0 elseif rest[1].Z < 0 then -1 else 1,
        })
    end
    return { strands = strands, left = 0, isPlaced = false, time = 0, height = 0 }
end

-- How far back (her own +Z) a leg is at this height, between two of its joints.
local function legAt(frames: Frames, side: string, y: number): number
    local thigh, shin, foot =
        frames[`Leg{side}_Thigh`].Position, frames[`Leg{side}_Shin`].Position, frames[`Leg{side}_Foot`].Position
    local from, to = thigh, shin
    if y < shin.Y then
        from, to = shin, foot
    end
    local k = math.clamp((from.Y - y) / math.max(from.Y - to.Y, 0.05), 0, 1)
    return from.Z + (to.Z - from.Z) * k
end

-- A point of the coat, kept behind the leg it hangs over, or in front of it (all in her own frame).
local function offLegs(frames: Frames, point: Vector3, side: number): Vector3
    local right, left = legAt(frames, "R", point.Y) * side, legAt(frames, "L", point.Y) * side
    local least = if point.X > 0.3 then right elseif point.X < -0.3 then left else math.max(right, left)
    return Vector3.new(point.X, point.Y, math.max(point.Z * side, least + OFF_LEGS) * side)
end

local function stepStrand(
    strand: Strand,
    from: CFrame,
    ground: CFrame,
    frames: Frames,
    air: Vector3,
    dt: number,
    floor: number,
    flies: number,
    up: number
)
    local points, before = strand.points, strand.before
    points[1] = from * strand.rest[1]
    before[1] = points[1]
    local kept = DRAG ^ dt
    local gravity = GRAVITY * (1 + (FLYING_GRAVITY - 1) * flies)
    local shape = SHAPE * (1 + (FLYING_SHAPE - 1) * flies)
    for i = 2, #points do
        local at = points[i]
        local speed = (at - before[i]) * kept
        before[i] = at
        local hangs = from * strand.rest[i]
        local moved = at + speed + (air - Vector3.yAxis * gravity) * dt * dt
        points[i] = moved:Lerp(hangs, 1 - math.exp(-dt * shape))
    end
    for i = 2, #points do
        local way = points[i] - points[i - 1]
        if way.Magnitude > 0.001 then
            way = way.Unit
            if way.Y > up then
                way = Vector3.new(way.X, up, way.Z).Unit
            end
            points[i] = points[i - 1] + way * strand.long[i]
        end
        if strand.side ~= 0 then
            points[i] = ground * offLegs(frames, ground:PointToObjectSpace(points[i]), strand.side)
            -- (A knee drawn up in front of her lifts the skirt; it doesn't stretch it.)
            local pushed = points[i] - points[i - 1]
            if strand.side < 0 and pushed.Magnitude > strand.long[i] then
                points[i] = points[i - 1] + pushed.Unit * strand.long[i]
            end
        else
            local own = from:PointToObjectSpace(points[i])
            points[i] = from * Vector3.new(own.X, own.Y, math.max(own.Z, OFF_HEAD))
        end
        if points[i].Y < floor + OFF_FLOOR then
            points[i] = Vector3.new(points[i].X, floor + OFF_FLOOR, points[i].Z)
        end
    end
end

-- One frame. `ground` is where she stands and which way she is turned, `frames` her joints in her
-- own frame, `floor` how high the floor is, `flies` (0 to 1) how much of a blow it is caught up in.
-- Adds the joints of the chains to `frames`.
function DuelistCloth.update(cloth: Cloth, ground: CFrame, frames: Frames, floor: number, dt: number, flies: number)
    cloth.time += dt
    cloth.left = math.min(cloth.left + dt, STEP_SECONDS * STEPS_AT_MOST)
    local time = cloth.time
    for _, strand in cloth.strands do
        local from = ground * frames[strand.on]
        local anchor = from * strand.rest[1]
        if not cloth.isPlaced or (anchor - strand.points[1]).Magnitude > SNAP_DISTANCE then
            for i, rest in strand.rest do
                strand.points[i], strand.before[i] = from * rest, from * rest
            end
        end
    end
    local falls = if cloth.isPlaced and dt > 0 then (cloth.height - ground.Position.Y) / dt / FALLS_FAST else 0
    local up = STANDS_UP + (1 - STANDS_UP) * math.clamp(falls, 0, 1)
    cloth.height = ground.Position.Y
    cloth.isPlaced = true
    while cloth.left >= STEP_SECONDS do
        cloth.left -= STEP_SECONDS
        for i, strand in cloth.strands do
            local sway = math.sin(time * 1.3 + i * 1.7) + 0.5 * math.sin(time * 2.9 + i)
            local air = ground:VectorToWorldSpace(Vector3.new(sway * BREEZE * 0.6, 0, BREEZE * (1 + 0.6 * sway)))
            stepStrand(strand, ground * frames[strand.on], ground, frames, air, STEP_SECONDS, floor, flies, up)
        end
    end
    for _, strand in cloth.strands do
        -- (Between two steps the chain still hangs exactly on her.)
        local slip = ground * frames[strand.on] * strand.rest[1] - strand.points[1]
        local back = (ground * frames[strand.on]).ZVector
        for i, name in strand.joints do
            local hung = hanging(strand.points[i] + slip, strand.points[i + 1] + slip, back)
            frames[name] = ground:ToObjectSpace(hung * strand.straight[i])
        end
    end
end

return DuelistCloth
