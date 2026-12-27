--!strict

--[[
    The robe of scrap the Scrap King drags behind him (the chain of Config/KingRig): stiff, heavy
    pieces that follow one another over the floor, swing out when he turns and lift off it when he
    throws himself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local KingRig = require(Config:WaitForChild("KingRig"))

local KingPose = require(script.Parent.KingPose)

local GRAVITY = 75
-- How far a piece can be turned from the one before it (degrees), and the first one from him.
local BENDS, FIRST_BENDS = 34, 30
local SNAP = 20

local AT = KingPose.At
local NAMES = KingRig.Robe

-- Each point in the rig, the last one its end; how long each piece is, and how it lies there.
local RESTS: { Vector3 } = {}
for i, name in NAMES do
    RESTS[i] = AT[name]
end
table.insert(RESTS, Vector3.new(KingRig.RobeEnd[1], KingRig.RobeEnd[2], KingRig.RobeEnd[3]))
local LONG: { number } = {}
local LIES: { CFrame } = {}

-- A piece from `at` to `to`: its +Z goes along it.
local function lying(at: Vector3, to: Vector3): CFrame
    return CFrame.lookAt(at, at - (to - at))
end
for i = 1, #NAMES do
    LONG[i] = (RESTS[i + 1] - RESTS[i]).Magnitude
    LIES[i] = lying(RESTS[i], RESTS[i + 1]).Rotation:Inverse()
end

export type Robe = { points: { Vector3 }, falls: { number }, isPlaced: boolean }

local KingRobe = {}

function KingRobe.new(): Robe
    return { points = table.clone(RESTS), falls = table.create(#RESTS, 0), isPlaced = false }
end

local function flatAngle(v: Vector3): number
    return math.atan2(v.X, v.Z)
end

-- `way` turned no further than `most` from `from`, both seen from above.
local function within(way: Vector3, from: Vector3, most: number): Vector3
    local a, b = flatAngle(way), flatAngle(from)
    local off = (a - b + math.pi) % (math.pi * 2) - math.pi
    if math.abs(off) <= most then
        return way
    end
    local turned = b + math.clamp(off, -most, most)
    local out = math.sqrt(way.X * way.X + way.Z * way.Z)
    return Vector3.new(math.sin(turned) * out, way.Y, math.cos(turned) * out)
end

-- One frame. `ground` is where he is, `frames` his joints in his own frame, `floor` how high the
-- floor is. Adds the robe to `frames`.
function KingRobe.update(robe: Robe, ground: CFrame, frames: KingPose.Frames, floor: number, dt: number)
    local base = ground * frames.Base
    local first = base * (RESTS[1] - AT.Base)
    local points = robe.points
    if not robe.isPlaced or (first - points[1]).Magnitude > SNAP then
        for i, rest in RESTS do
            points[i] = ground * rest
            robe.falls[i] = 0
        end
        robe.isPlaced = true
    end
    points[1] = first
    local before = base.ZVector
    for i = 2, #points do
        local old = points[i]
        robe.falls[i] = math.min(robe.falls[i] + GRAVITY * dt, 90)
        local way = old - Vector3.yAxis * robe.falls[i] * dt - points[i - 1]
        way = if way.Magnitude > 0.01 then way else before
        way = within(way, before, math.rad(if i == 2 then FIRST_BENDS else BENDS))
        local at = points[i - 1] + way.Unit * LONG[i - 1]
        local lowest = floor + RESTS[i].Y
        if at.Y < lowest then
            -- (Along the floor instead, just as long.)
            local down = lowest - points[i - 1].Y
            local out = math.sqrt(math.max(LONG[i - 1] ^ 2 - down * down, 0.01))
            local flat = Vector3.new(way.X, 0, way.Z)
            at = points[i - 1] + flat.Unit * out + Vector3.yAxis * down
        end
        if dt > 0 then
            robe.falls[i] = math.clamp((old.Y - at.Y) / dt, 0, 90)
        end
        points[i] = at
        before = at - points[i - 1]
    end
    for i, name in NAMES do
        frames[name] = ground:ToObjectSpace(lying(points[i], points[i + 1]) * LIES[i])
    end
end

return KingRobe
