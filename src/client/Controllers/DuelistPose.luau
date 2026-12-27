--!strict

--[[
    Turns a moment of one of the swordswoman's moves (a Key from Config/DuelMoves) into the place
    of every joint that isn't loose (Config/DuelRig): the sword goes where the key says, her fist
    stays closed round it, her elbows and knees follow, and her feet step when she walks.

    Everything is in her own frame: she stands on 0, 0, 0 and faces -Z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local DuelMoves = require(Config:WaitForChild("DuelMoves"))
local DuelRig = require(Config:WaitForChild("DuelRig"))

local WardenFightPose = require(script.Parent.WardenFightPose)

local limb = WardenFightPose.limb

-- How she walks: which way and how fast (studs a second, in her own frame), where in her step
-- she is (whole steps of both feet), and how much of it shows (0 while she fights).
export type Walk = { velocity: Vector3, phase: number, much: number }
export type Frames = { [string]: CFrame }

local AT: { [string]: Vector3 } = {}
for _, joint in DuelRig.Joints do
    AT[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
end

local HIPS = AT.Hips
local UPPER_ARM = (AT.ArmR_Fore - AT.ArmR_Upper).Magnitude
local FOREARM = (AT.ArmR_Hand - AT.ArmR_Fore).Magnitude
local THIGH = (AT.LegR_Shin - AT.LegR_Thigh).Magnitude
local SHIN = (AT.LegR_Foot - AT.LegR_Shin).Magnitude
-- From her wrist to what her fist is closed round.
local FIST = AT.Sword - AT.ArmR_Hand

local FORWARD = Vector3.new(0, 0, -1)
local SETTLE = 4
local SIDES: { [string]: number } = { R = 1, L = -1 }
-- How much of the way her wrist gives, to keep her hand in line with her arm.
local WRIST_GIVES = 0.45
-- Her feet stand this far apart. One walks this far with both feet in `STEP` studs, each on the
-- ground for `STANDS` of it, and comes up so high.
local APART, STEP, STANDS, STEP_HIGH = 0.5, 5.4, 0.58, 0.75
-- Drawn up in the air.
local TUCK_HIGH, TUCK_BACK = 1.7, 0.9
-- How high a foot comes that passes the other in a blow.
local PASS_HIGH = 0.8
-- As good as straight: a joint that is all the way out snaps.
local ARM_SLACK = 0.004

local DuelistPose = {}

-- How far she goes in a whole step of both feet.
DuelistPose.Step = STEP

local function across(v: Vector3, along: Vector3): Vector3
    return v - along * v:Dot(along)
end

-- The way the sword points.
function DuelistPose.along(key: DuelMoves.Key): Vector3
    local yaw, pitch = math.rad(key.yaw), math.rad(key.pitch)
    return Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
end

-- The sword at `grip`, pointing along `along`, its edge turned as far towards `edge` as it goes.
-- (It lies in the art pointing ahead, its edge down.)
function DuelistPose.sword(grip: Vector3, along: Vector3, edge: Vector3): CFrame
    local down = across(edge, along)
    if down.Magnitude < 0.05 then
        down = across(Vector3.new(0.3, -1, 0.2), along)
    end
    local y = -down.Unit
    local z = -along
    return CFrame.fromMatrix(grip, y:Cross(z), y, z)
end

local function handAt(yaw: number, out: number, up: number, key: DuelMoves.Key): Vector3
    local turn = math.rad(yaw)
    return Vector3.new(math.sin(turn) * out, up + key.lift, -math.cos(turn) * out - key.ahead)
end

-- A fist closed at `at`, its wrist towards `from` (her elbow). What it holds goes along its -Z.
local function fist(from: Vector3, at: Vector3, along: Vector3): CFrame
    local back = if (from - at).Magnitude > 0.05 then (from - at).Unit else Vector3.yAxis
    local square = across(back, along)
    square = if square.Magnitude > 0.05 then square.Unit else across(Vector3.yAxis, along).Unit
    local y = square:Lerp(back, WRIST_GIVES).Unit
    local z = -across(along, y).Unit
    local turn = CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
    return turn + (at - turn * FIST)
end

-- One arm, its fist at `goal`, or stretched out straight in that direction the more `straight` (0
-- to 1) says so. Returns where the fist really got to.
local function arm(
    frames: Frames,
    side: string,
    chest: CFrame,
    goal: Vector3,
    along: Vector3,
    straight: number
): Vector3
    local out = SIDES[side]
    local shoulder = chest * (AT[`Arm{side}_Upper`] - AT.Chest)
    local way = goal - shoulder
    local at = if way.Magnitude > 0.05
        then goal:Lerp(shoulder + way.Unit * (UPPER_ARM + FOREARM + FIST.Magnitude), straight)
        else goal
    -- Elbows out to the sides, down and a little back.
    local pole = chest:VectorToWorldSpace(Vector3.new(out, -0.8, 0.5))
    local elbow = shoulder + pole
    local grip, upper, fore = CFrame.identity, CFrame.identity, CFrame.identity
    for _ = 1, SETTLE do
        grip = fist(elbow, at, along)
        upper, fore = limb(shoulder, grip.Position, UPPER_ARM, FOREARM, pole, 1, ARM_SLACK)
        elbow = shoulder - upper.YVector * UPPER_ARM
    end
    local wrist = elbow - fore.YVector * FOREARM
    frames[`Arm{side}_Upper`] = upper + shoulder
    frames[`Arm{side}_Fore`] = fore + elbow
    frames[`Arm{side}_Hand`] = grip.Rotation + wrist
    return wrist + grip.Rotation * FIST
end

-- Where a foot is that walks, from where it would stand: back along the way she goes while it's
-- on the ground, and forward again through the air.
local function stepped(walk: Walk, side: string): (Vector3, number)
    local speed = walk.velocity.Magnitude
    if speed < 0.1 then
        return Vector3.zero, 0
    end
    local way = walk.velocity / speed
    -- (Slower: shorter steps.)
    local reach = STEP * STANDS / 2 * math.clamp(speed / 9, 0.35, 1) * walk.much
    local at = (walk.phase + (if side == "R" then 0 else 0.5)) % 1
    if at < STANDS then
        return way * reach * (1 - 2 * at / STANDS), 0
    end
    local through = (at - STANDS) / (1 - STANDS)
    local eased = through * through * (3 - 2 * through)
    return way * reach * (2 * eased - 1), math.sin(through * math.pi) * STEP_HIGH * walk.much
end

local function legs(frames: Frames, hips: CFrame, key: DuelMoves.Key, walk: Walk)
    local twist = math.rad(key.twist)
    local ankle = AT.LegR_Foot.Y
    for side, out in SIDES do
        local socket = hips * (AT[`Leg{side}_Thigh`] - HIPS)
        local step, high = stepped(walk, side)
        local back = out * key.stride / 2 * (1 - 0.7 * walk.much)
        local foot = Vector3.new(out * APART, ankle + high, back - key.ahead * 0.4) + step
        -- In the air: one knee drawn up higher than the other, her feet behind her.
        local tuck = key.tuck * (if back <= 0 then 1 else 0.55)
        foot += Vector3.new(0, tuck * TUCK_HIGH + math.max(0, key.pass * out) * PASS_HIGH, tuck * TUCK_BACK)
        local pole = FORWARD + Vector3.new(out * 0.16 - math.sin(twist) * -0.15, 0, 0)
        local thigh, shin = limb(socket, foot, THIGH, SHIN, pole, -1)
        local knee = socket - thigh.YVector * THIGH
        local heel = knee - shin.YVector * SHIN
        frames[`Leg{side}_Thigh`] = thigh + socket
        frames[`Leg{side}_Shin`] = shin + knee
        -- Its heel comes up when the leg is stretched, and its toes hang in the air.
        local lifted = math.max(0, heel.Y - ankle)
        local toes = -math.min(lifted * 0.7, 0.9) - tuck * 0.5
        frames[`Leg{side}_Foot`] = CFrame.Angles(0, -math.sin(twist) * 0.35 - out * 0.16, 0) * CFrame.Angles(toes, 0, 0)
            + heel
    end
end

-- Where each joint is, by its name. `edge`: which way the sword cuts.
function DuelistPose.solve(key: DuelMoves.Key, walk: Walk, edge: Vector3): Frames
    local frames: Frames = {}
    local twist = math.rad(key.twist)
    -- She rises over each foot as she passes it.
    local bob = math.abs(math.sin(walk.phase * math.pi * 2))
        * 0.1
        * walk.much
        * math.min(walk.velocity.Magnitude / 9, 1)
    local hips = CFrame.new(HIPS + Vector3.new(0, key.lift + bob, -key.ahead)) * CFrame.Angles(0, -twist * 0.35, 0)
    frames.Hips = hips
    local spine = CFrame.Angles(-math.rad(key.lean), 0, 0)
        * CFrame.Angles(0, -twist, 0)
        * CFrame.Angles(0, 0, -math.rad(key.sway))
    local chest = CFrame.new(hips * (AT.Chest - HIPS)) * spine
    frames.Chest = chest

    -- She never takes her eyes off you.
    local gaze = CFrame.Angles(-math.rad(key.bow), -twist * 0.2, 0)
    local neck = CFrame.new(chest * (AT.Neck - AT.Chest)) * spine:Lerp(gaze, 0.55)
    frames.Neck = neck
    frames.Head = CFrame.new(neck * (AT.Head - AT.Neck)) * gaze

    local along = DuelistPose.along(key)
    local grip = arm(frames, "R", chest, handAt(key.gripYaw, key.gripOut, key.gripUp, key), along, key.straight)
    frames.Sword = DuelistPose.sword(grip, along, edge)
    -- Her other hand is open, and points the way it reaches.
    local left = handAt(key.leftYaw, key.leftOut, key.leftUp, key)
    local reach = left - chest * (AT.ArmL_Upper - AT.Chest)
    local thumb = across(Vector3.new(0, 0.7, -0.7), if reach.Magnitude > 0.05 then reach.Unit else FORWARD)
    arm(frames, "L", chest, left, if thumb.Magnitude > 0.05 then thumb.Unit else Vector3.yAxis, 0)
    legs(frames, hips, key, walk)
    return frames
end

return DuelistPose
