--!strict

--[[
    Turns a moment of one of the Warden's moves (a Key from Config/WardenMoves) into the
    place of every joint that moves in a fight: the scythe goes where the key says, his
    hands stay closed round it, and his elbows and knees follow from that. In phase 2 it's
    a sword in each hand (Config/WardenStormMoves), and his feet may be off the ground.

    Only the joints it moves are given; the rest (his folded arms, the fingers, the
    chains, most of the robe) keep the pose he stands in. Everything is in his own frame:
    he stands on 0, 0, 0 and faces -Z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local WardenMoves = require(Config:WaitForChild("WardenMoves"))
local WardenRig = require(Config:WaitForChild("WardenRig"))
local WardenStormMoves = require(Config:WaitForChild("WardenStormMoves"))

local WardenFightPose = {}

-- How he moves over the ground, in his own frame (studs a second), smoothed.
export type Drift = { velocity: Vector3, float: number }

local AT: { [string]: Vector3 } = {}
for _, joint in WardenRig.Joints do
    AT[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
end

local HIPS = AT.Hips
local UPPER_ARM = (AT.ArmR_Fore - AT.ArmR_Upper).Magnitude
local FOREARM = (AT.ArmR_Hand - AT.ArmR_Fore).Magnitude
local THIGH = (AT.LegR_Shin - AT.LegR_Thigh).Magnitude
local SHIN = (AT.LegR_Foot - AT.LegR_Shin).Magnitude

-- Where the middle of the haft goes through a closed fist (the haft runs along the
-- hand's own X, towards the blade).
local FIST = Vector3.new(0, -1.28, -0.46)

local FORWARD = Vector3.new(0, 0, -1)

local SETTLE = 4
local SIDES: { [string]: number } = { R = 1, L = -1 }

-- A turn whose own axes point these ways.
local function axes(x: Vector3, y: Vector3, z: Vector3): CFrame
    return CFrame.fromMatrix(Vector3.zero, x, y, z)
end

local function across(v: Vector3, along: Vector3): Vector3
    return v - along * v:Dot(along)
end

-- A limb of two bones from `root` to `goal`: how each bone is turned. `pole` is the way
-- its middle joint points; `forward` is +1 for an elbow (closing towards the front of
-- the bone, its own -Z) and -1 for a knee. `slack` is what a stretched limb is short of straight.
local function limb(
    root: Vector3,
    goal: Vector3,
    first: number,
    second: number,
    pole: Vector3,
    forward: number,
    slack: number?
): (CFrame, CFrame)
    local way = goal - root
    local distance = math.clamp(way.Magnitude, math.abs(first - second) + 1.2, first + second - (slack or 0.02))
    local u = if way.Magnitude > 0.01 then way.Unit else -Vector3.yAxis
    local out = across(pole, u)
    out = if out.Magnitude > 0.01 then out.Unit else across(Vector3.xAxis, u).Unit
    local cosine = (first * first + distance * distance - second * second) / (2 * first * distance)
    local middle = u * first * cosine + out * first * math.sqrt(math.max(0, 1 - cosine * cosine))
    local a = middle.Unit
    local b = (u * distance - middle).Unit
    local bend = math.acos(math.clamp(a:Dot(b), -1, 1))
    local towards = across(b, a)
    towards = if towards.Magnitude > 1e-4 then towards.Unit else -out
    local y = -a
    local z = -towards * forward
    local upper = axes(y:Cross(z), y, z)
    return upper, upper * CFrame.Angles(bend * forward, 0, 0)
end

WardenFightPose.limb = limb

-- The way something points (radians), and the way its edge is turned.
local function pointing(yaw: number, pitch: number, roll: number): (Vector3, Vector3)
    local along = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
    -- Up, for a level scythe, and his right, for one that points ahead.
    local over = Vector3.new(-math.sin(yaw) * math.sin(pitch), math.cos(pitch), math.cos(yaw) * math.sin(pitch))
    local side = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
    return along, -over * math.cos(roll) - side * math.sin(roll)
end

-- The scythe: where its foot is and how it is turned, its blade on its own +Y end.
function WardenFightPose.scythe(key: WardenMoves.Key): CFrame
    local along, blade = pointing(math.rad(key.yaw), math.rad(key.pitch), math.rad(key.roll))
    local gripYaw = math.rad(key.gripYaw)
    local grip = Vector3.new(
        math.sin(gripYaw) * key.gripOut,
        key.gripUp + key.lift,
        -math.cos(gripYaw) * key.gripOut - key.ahead
    )
    local foot = grip - along * (key.left + key.right) / 2
    -- The blade leans off the haft along the scythe's own -Z.
    return CFrame.fromMatrix(foot, blade:Cross(along), along, -blade)
end

-- A fist closed at `at` round something that runs along `along` (the hand's own X), its
-- wrist on the side of it that `from` (his elbow) is.
local function hand(from: Vector3, at: Vector3, along: Vector3): CFrame
    local back = across(from - at, along)
    local y = if back.Magnitude > 0.05 then back.Unit else across(Vector3.yAxis, along).Unit
    local turn = axes(along, y, along:Cross(y))
    return turn + (at - turn * FIST)
end

type Frames = { [string]: CFrame }

-- What both kinds of key say of his body.
type Trunk = { lift: number, ahead: number, lean: number, twist: number, sway: number, bow: number }

-- His hips, chest, neck and head. Returns his hips and his chest.
local function trunk(frames: Frames, key: Trunk, float: number): (CFrame, CFrame)
    local twist = math.rad(key.twist)
    -- His hips turn with his chest, but only part of the way.
    local hips = CFrame.new(HIPS + Vector3.new(0, key.lift + float, -key.ahead)) * CFrame.Angles(0, -twist * 0.3, 0)
    frames.Hips = hips
    local spine = CFrame.Angles(-math.rad(key.lean), 0, 0)
        * CFrame.Angles(0, -twist, 0)
        * CFrame.Angles(0, 0, -math.rad(key.sway))
    local torso = CFrame.new(hips * (AT.Torso - HIPS)) * spine
    frames.Torso = torso

    -- He never takes his eyes off you: his head turns back most of the way.
    local neckAt = torso * (AT.Neck - AT.Torso)
    local gaze = CFrame.Angles(-math.rad(key.bow), -twist * 0.18, 0)
    local neck = CFrame.new(neckAt) * spine:Lerp(gaze, 0.55)
    frames.Neck = neck
    frames.Cowl = CFrame.new(neck * (AT.Cowl - AT.Neck)) * gaze
    return hips, torso
end

-- One arm, its fist closed at `at` round something that runs along `along`.
local function arm(frames: Frames, side: string, torso: CFrame, at: Vector3, along: Vector3)
    local out = SIDES[side]
    local shoulder = torso * (AT[`Arm{side}_Upper`] - AT.Torso)
    -- Elbows out to the sides, down and a little back.
    local pole = torso:VectorToWorldSpace(Vector3.new(out, -0.75, 0.55))
    -- The hand follows the elbow and the elbow the hand: a few goes settle both.
    local elbow = shoulder
    local grip, upper, fore = CFrame.identity, CFrame.identity, CFrame.identity
    for _ = 1, SETTLE do
        grip = hand(elbow, at, along)
        upper, fore = limb(shoulder, grip.Position, UPPER_ARM, FOREARM, pole, 1)
        elbow = shoulder - upper.YVector * UPPER_ARM
    end
    frames[`Arm{side}_Upper`] = upper + shoulder
    frames[`Arm{side}_Fore`] = fore + elbow
    frames[`Arm{side}_Hand`] = grip.Rotation + (elbow - fore.YVector * FOREARM)
end

-- His feet: one behind the other the way his chest is turned, on the ground, or hanging
-- and trailing while he drifts over it. `fly` (0 to 1) is how far they have left it for
-- good.
local function legs(frames: Frames, hips: CFrame, key: Trunk, drift: Drift, fly: number)
    local twist = math.rad(key.twist)
    local trail = Vector3.new(drift.velocity.X, 0, drift.velocity.Z) * -0.05
    if trail.Magnitude > 2.4 then
        trail = trail.Unit * 2.4
    end
    local stride = math.sin(twist) * 1.5
    for side, out in SIDES do
        local socket = hips * (AT[`Leg{side}_Thigh`] - HIPS)
        local foot = Vector3.new(
            out * 1.15,
            AT.LegR_Foot.Y + math.min(drift.float, 0.9),
            out * stride - key.ahead * 0.4
        ) + trail * (if side == "R" then 1.15 else 0.85)
        if fly > 0 then
            -- One a little higher than the other, behind him.
            local length = THIGH + SHIN
            local hang = Vector3.new(out * 0.9, -length * (if side == "R" then 0.86 else 0.95), 1.6)
            foot = foot:Lerp(hips * (AT[`Leg{side}_Thigh`] - HIPS) + hang + trail, fly)
        end
        local thigh, shin = limb(socket, foot, THIGH, SHIN, FORWARD + Vector3.new(out * 0.12, 0, 0), -1)
        frames[`Leg{side}_Thigh`] = thigh + socket
        local knee = socket - thigh.YVector * THIGH
        frames[`Leg{side}_Shin`] = shin + knee
        -- Toes hang while he is off the ground.
        local toes = -math.max(math.min(drift.float, 1) * 0.5, fly * 0.9)
        frames[`Leg{side}_Foot`] = CFrame.Angles(toes, -out * 0.2, 0) + (knee - shin.YVector * SHIN)

        -- The front of his robe rides over his knee.
        local ahead = math.max(0, -knee.Z + hips.Position.Z - 1)
        local lift = math.atan2(ahead, 5.6)
        frames[`Lift_RobeF_{side}_1`] = CFrame.Angles(lift, 0, 0)
        frames[`Lift_RobeF_{side}_2`] = CFrame.Angles(-lift * 0.7, 0, 0)
    end
end

-- Where each moving joint is, by name. Under "Lift_" and a joint's name: how far that
-- piece of his robe is turned from where it hangs.
function WardenFightPose.solve(key: WardenMoves.Key, drift: Drift): { [string]: CFrame }
    local frames: Frames = {}
    local hips, torso = trunk(frames, key, drift.float)
    local scythe = WardenFightPose.scythe(key) + Vector3.new(0, drift.float, 0)
    frames.Scythe_Haft = scythe
    for side in SIDES do
        local up = if side == "R" then key.right else key.left
        arm(frames, side, torso, scythe.Position + scythe.YVector * up, scythe.YVector)
    end
    legs(frames, hips, key, drift, 0)
    return frames
end

-- One of his swords: its grip where the key has that fist, its blade on its own +Y.
local function sword(key: WardenStormMoves.Key, side: string, float: number): CFrame
    local right = side == "R"
    local yaw = math.rad(if right then key.rWay else key.lWay)
    local pitch = math.rad(if right then key.rPitch else key.lPitch)
    local roll = math.rad(if right then key.rRoll else key.lRoll)
    local gripYaw = math.rad(if right then key.rYaw else key.lYaw)
    local gripOut = if right then key.rOut else key.lOut
    local along, edge = pointing(yaw, pitch, roll)
    local grip = Vector3.new(
        math.sin(gripYaw) * gripOut,
        (if right then key.rUp else key.lUp) + key.lift + float,
        -math.cos(gripYaw) * gripOut - key.ahead
    )
    return CFrame.fromMatrix(grip, edge:Cross(along), along, -edge)
end

-- The same for phase 2: a sword in each hand.
function WardenFightPose.storm(key: WardenStormMoves.Key, drift: Drift): { [string]: CFrame }
    local frames: Frames = {}
    local hips, torso = trunk(frames, key, drift.float)
    for side, out in SIDES do
        local held = sword(key, side, drift.float)
        frames[`Sword{side}`] = held
        -- The blades come out of each fist on its thumb's side.
        arm(frames, side, torso, held.Position, held.YVector * out)
    end
    -- Without the art of his swords he swings the scythe with his right.
    frames.Scythe_Haft = frames.SwordR * CFrame.new(0, -8, 0)
    legs(frames, hips, key, drift, key.fly)
    return frames
end

return WardenFightPose
