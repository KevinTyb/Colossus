--!strict

--[[
    Turns a moment of one of the Scrap King's moves (a Key of KingShapes) into the place of every
    joint but his robe (Config/KingRig), given where his fists are (Footing). Every frame here is
    how a joint is moved from where it is in the rig, so an art piece only has to follow it.

    Everything is in his own frame: he sits on 0, 0, 0 and faces -Z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local KingRig = require(Config:WaitForChild("KingRig"))

local KingShapes = require(script.Parent.KingShapes)
local WardenFightPose = require(script.Parent.WardenFightPose)

local limb = WardenFightPose.limb

export type Frames = { [string]: CFrame }
-- Where a fist is, and how it is turned: as it lies on the floor (0), or in line with its arm (1).
export type Fist = { at: Vector3, turn: CFrame, free: number }

local KingPose = {}

local AT: { [string]: Vector3 } = {}
for _, joint in KingRig.Joints do
    AT[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
end
KingPose.At = AT

local SIDES: { [string]: number } = { Right = 1, Left = -1 }
local UPPER: { [string]: number }, LOWER: { [string]: number } = {}, {}
for side in SIDES do
    UPPER[side] = (AT[`{side}LowerArm`] - AT[`{side}UpperArm`]).Magnitude
    LOWER[side] = (AT[`{side}Fist`] - AT[`{side}LowerArm`]).Magnitude
end
-- His base goes with the rest of him only so far.
local BASE_LIFTS, BASE_GOES, BASE_LEANS = 0.35, 0.7, 0.12
-- How far the plate under his eyes opens (degrees).
local JAW_OPENS = 25
-- As good as straight.
local SLACK = 0.03

-- His elbows stand out to the sides and a little back.
local function poleOf(out: number): Vector3
    return Vector3.new(out, 0.15, 0.55)
end

-- How the two bones of an arm are turned in the rig itself.
local RESTS: { [string]: { CFrame } } = {}
for side, out in SIDES do
    local shoulder, elbow, wrist = AT[`{side}UpperArm`], AT[`{side}LowerArm`], AT[`{side}Fist`]
    -- (Towards the elbow that is in the rig.)
    local way = (wrist - shoulder).Unit
    local pole = (elbow - shoulder) - way * (elbow - shoulder):Dot(way)
    local upper, lower =
        limb(shoulder, wrist, UPPER[side], LOWER[side], if pole.Magnitude > 0.05 then pole else poleOf(out), 1, 0.001)
    RESTS[side] = { upper:Inverse(), lower:Inverse() }
end

local function arm(frames: Frames, side: string, chest: CFrame, fist: Fist)
    local shoulder = chest * (AT[`{side}UpperArm`] - AT.Waist)
    local pole = chest:VectorToWorldSpace(poleOf(SIDES[side]))
    local upper, lower = limb(shoulder, fist.at, UPPER[side], LOWER[side], pole, 1, SLACK)
    local elbow = shoulder - upper.YVector * UPPER[side]
    local wrist = elbow - lower.YVector * LOWER[side]
    local rests = RESTS[side]
    frames[`{side}UpperArm`] = upper * rests[1] + shoulder
    local fore = lower * rests[2]
    frames[`{side}LowerArm`] = fore + elbow
    frames[`{side}Fist`] = fist.turn:Lerp(fore, fist.free) + wrist
end

-- What hangs on a joint and isn't moved by itself goes with it.
function KingPose.follow(frames: Frames)
    for _, joint in KingRig.Joints do
        local parent = joint.parent
        local known: CFrame? = frames[joint.name]
        if known == nil and parent ~= nil then
            frames[joint.name] = frames[parent] * CFrame.new(AT[joint.name] - AT[parent])
        end
    end
end

-- Where each joint is, by its name (all but the robe and what lies on it).
function KingPose.solve(key: KingShapes.Key, right: Fist, left: Fist): Frames
    local frames: Frames = {}
    frames.Base = CFrame.new(AT.Base + Vector3.new(0, key.lift * BASE_LIFTS, -key.ahead * BASE_GOES))
        * CFrame.Angles(-math.rad(key.lean - KingRig.Leans) * BASE_LEANS, -math.rad(key.twist) * 0.2, 0)
    local bent = -math.rad(key.lean - KingRig.Leans)
    local spine = CFrame.Angles(0, -math.rad(key.twist), 0)
        * CFrame.Angles(bent, 0, 0)
        * CFrame.Angles(0, 0, -math.rad(key.sway))
    local chest = CFrame.new(AT.Waist + Vector3.new(0, key.lift, -key.ahead)) * spine
    frames.Waist = chest
    -- His head stays up when he bends, and he looks at you.
    local gaze = CFrame.Angles(0, -math.rad(key.twist) * 0.25, 0) * CFrame.Angles(bent * 0.35 - math.rad(key.bow), 0, 0)
    frames.Neck = CFrame.new(chest * (AT.Neck - AT.Waist)) * gaze
    frames.Jaw = frames.Neck * CFrame.new(AT.Jaw - AT.Neck) * CFrame.Angles(math.rad(key.jaw * JAW_OPENS), 0, 0)
    arm(frames, "Right", chest, right)
    arm(frames, "Left", chest, left)
    return frames
end

return KingPose
