--!strict

--[[
    Turns a moment of one of the Two Sentinels' moves (a Key of GlaiveShapes or ShieldShapes) into
    the place of every joint (Config/SentinelRig), given where its feet are (Footing). What it holds
    goes where the key says, the hands go with it, and elbows and knees follow from that. Every
    frame here is how a joint is moved from where it is in the rig, so an art piece only has to
    follow it.

    Everything is in its own frame: it stands on 0, 0, 0 and faces -Z.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SentinelRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SentinelRig"))

local WardenFightPose = require(script.Parent.WardenFightPose)

local limb = WardenFightPose.limb

--[[
    A shape:
      lift, ahead      its hips, up or down from where they are when it stands, and forward
      lean, twist, sway, bow   its back bent forward, turned to its right, leaning to its right,
                       and its head bowed
      spin             all of it turned to its right, feet and all
      hx, hy, hz       the hand that holds the weapon: to the right, over the floor, and forward
      yaw, pitch, roll how that points: round to the right, up, and round itself
      slide            how far along the glaive the hand is from where it holds it when it stands
      two, hold        1 with the other hand on it as well, so far from the first one
      ox, oy, oz       where the other hand is without that
      rx, ry, rz       its right foot: to the right, how high over the floor, and forward; lx, ly,
                       lz its left
]]
export type Key = { [string]: number }
export type Frames = { [string]: CFrame }
-- Where a foot is on the floor (or over it), and how it is turned.
export type Foot = { at: Vector3, turn: CFrame }

type Side = "R" | "L"

export type Bones = {
    at: { [string]: Vector3 },
    joints: { SentinelRig.Joint },
    -- The hand with the weapon, the other one, and the weapon.
    main: Side,
    other: Side,
    weapon: string,
    -- How the weapon is turned from the way it is in the rig.
    turned: (yaw: number, pitch: number, roll: number) -> CFrame,
    -- How long the bones of each limb are, and how they are turned in the rig itself.
    long: { [string]: { number } },
    rests: { [string]: { CFrame } },
}

local SentinelPose = {}

local OUT: { [string]: number } = { R = 1, L = -1 }
-- As good as straight.
local SLACK = 0.03
-- The back takes part of a turn, the hips the rest.
local HIPS_TURN, HIPS_LEAN = 0.4, 0.15
-- Its head keeps so much of what its back does.
local HEAD_TURNS, HEAD_LEANS = 0.12, 0.2
-- Its plates stand off its legs: they go so much of the way with them (a share).
local PLATE_GOES = 0.85
-- A foot in the air points down: degrees for each stud over the floor, and at most.
local TOES, TOES_MOST = 26, 40

local function elbowPole(out: number): Vector3
    return Vector3.new(out, -0.7, 0.6)
end

local function kneePole(out: number): Vector3
    return Vector3.new(out * 0.22, 0, -1)
end

local function axes(x: Vector3, y: Vector3, z: Vector3): CFrame
    return CFrame.fromMatrix(Vector3.zero, x, y, z)
end

local function across(v: Vector3, along: Vector3): Vector3
    return v - along * v:Dot(along)
end

-- A turn that takes `up` and `way` (across it) of the rig to `newUp` and as near as it can to `newWay`.
local function turnTo(up: Vector3, way: Vector3, newUp: Vector3, newWay: Vector3): CFrame
    local a = across(way, up).Unit
    local b = across(newWay, newUp)
    b = if b.Magnitude > 0.05 then b.Unit else across(Vector3.new(0.3, -1, 0.2), newUp).Unit
    return axes(b:Cross(newUp), newUp, -b) * axes(a:Cross(up), up, -a):Inverse()
end

-- The glaive: upright in the rig with its edge to the front.
function SentinelPose.glaive(yaw: number, pitch: number, roll: number): CFrame
    local y, p, r = math.rad(yaw), math.rad(pitch), math.rad(roll)
    local along = Vector3.new(math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p))
    local over = Vector3.new(-math.sin(y) * math.sin(p), math.cos(p), math.cos(y) * math.sin(p))
    local edge = -over * math.cos(r) - Vector3.new(math.cos(y), 0, math.sin(y)) * math.sin(r)
    return axes(edge:Cross(along), along, -edge)
end

-- The shield: upright in the rig, its face to the front.
function SentinelPose.shield(yaw: number, pitch: number, roll: number): CFrame
    return CFrame.Angles(0, -math.rad(yaw), 0)
        * CFrame.Angles(-math.rad(pitch), 0, 0)
        * CFrame.Angles(0, 0, -math.rad(roll))
end

function SentinelPose.bones(
    joints: { SentinelRig.Joint },
    main: Side,
    weapon: string,
    turned: (yaw: number, pitch: number, roll: number) -> CFrame
): Bones
    local at: { [string]: Vector3 } = {}
    for _, joint in joints do
        at[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
    end
    local long: { [string]: { number } }, rests: { [string]: { CFrame } } = {}, {}
    local function measure(name: string, a: string, b: string, c: string, pole: Vector3, forward: number)
        local first, second = (at[b] - at[a]).Magnitude, (at[c] - at[b]).Magnitude
        -- (Towards the elbow or the knee that is in the rig.)
        local way = (at[c] - at[a]).Unit
        local bent = across(at[b] - at[a], way)
        local upper, lower =
            limb(at[a], at[c], first, second, if bent.Magnitude > 0.05 then bent else pole, forward, 0.001)
        long[name] = { first, second }
        rests[name] = { upper:Inverse(), lower:Inverse() }
    end
    for _, side in { "R", "L" } do
        local out = OUT[side]
        measure(`Arm{side}`, `Arm{side}_Upper`, `Arm{side}_Fore`, `Arm{side}_Hand`, elbowPole(out), 1)
        measure(`Leg{side}`, `Leg{side}_Thigh`, `Leg{side}_Shin`, `Leg{side}_Foot`, kneePole(out), -1)
    end
    return {
        at = at,
        joints = joints,
        main = main,
        other = if main == "R" then "L" else "R",
        weapon = weapon,
        turned = turned,
        long = long,
        rests = rests,
    }
end

-- One limb from where it hangs to `goal`. Returns where it really ends, and how its lower bone is
-- turned.
local function reach(
    bones: Bones,
    frames: Frames,
    name: string,
    parts: { string },
    from: Vector3,
    goal: Vector3,
    pole: Vector3,
    forward: number
): (Vector3, CFrame)
    local long, rests = bones.long[name], bones.rests[name]
    local upper, lower = limb(from, goal, long[1], long[2], pole, forward, SLACK)
    local middle = from - upper.YVector * long[1]
    frames[`{name}_{parts[1]}`] = upper * rests[1] + from
    local turn = lower * rests[2]
    frames[`{name}_{parts[2]}`] = turn + middle
    return middle - lower.YVector * long[2], turn
end

local ARM, LEG = { "Upper", "Fore" }, { "Thigh", "Shin" }

local function leg(bones: Bones, frames: Frames, side: string, hips: CFrame, facing: CFrame, foot: Foot)
    local at = bones.at
    local name = `Leg{side}`
    local ankle = at[`{name}_Foot`]
    local from = hips * (at[`{name}_Thigh`] - at.Hips)
    local toes = math.min(foot.at.Y * TOES, TOES_MOST)
    local pole = facing:Lerp(foot.turn, 0.5):VectorToWorldSpace(kneePole(OUT[side]))
    local ends = reach(bones, frames, name, LEG, from, foot.at + Vector3.new(0, ankle.Y, 0), pole, -1)
    frames[`{name}_Foot`] = foot.turn * CFrame.Angles(-math.rad(toes), 0, 0) + ends
end

-- How far a leg goes to the front (more than 0) and out, as its hips see it (radians).
local function swingOf(frames: Frames, side: string, hips: CFrame): (number, number)
    local thigh, shin = frames[`Leg{side}_Thigh`].Position, frames[`Leg{side}_Shin`].Position
    local way = hips:VectorToObjectSpace(shin - thigh)
    return math.atan2(-way.Z, math.max(-way.Y, 0.2)), math.atan2(way.X * OUT[side], math.max(-way.Y, 0.2))
end

-- The plates round its hips go with its legs, and with the wind of the way (`drag`, radians).
local function skirts(bones: Bones, frames: Frames, hips: CFrame, drag: Vector3)
    local right, rightOut = swingOf(frames, "R", hips)
    local left, leftOut = swingOf(frames, "L", hips)
    local front = math.max(right, left, 0) * PLATE_GOES + math.max(drag.Z, -0.1)
    local back = math.min(right, left, 0) * PLATE_GOES + math.min(drag.Z, 0.1)
    local function plate(name: string, turn: CFrame)
        frames[name] = hips * CFrame.new(bones.at[name] - bones.at.Hips) * turn
    end
    plate("SkirtF", CFrame.Angles(front, 0, 0))
    plate("SkirtB", CFrame.Angles(back, 0, 0))
    plate("SkirtR", CFrame.Angles((right * 0.4), 0, math.max(rightOut, 0) * PLATE_GOES + math.max(drag.X, 0)))
    plate("SkirtL", CFrame.Angles((left * 0.4), 0, -math.max(leftOut, 0) * PLATE_GOES + math.min(drag.X, 0)))
end

-- The hand that holds the weapon goes with it, and the weapon goes as far as the arm does.
-- Returns where the hand has hold of it.
local function hold(bones: Bones, frames: Frames, chest: CFrame, weapon: CFrame, goal: Vector3, slide: number): Vector3
    local at, side = bones.at, bones.main
    local name = `Arm{side}`
    local from = chest * (at[`{name}_Upper`] - at.Chest)
    local pole = chest:VectorToWorldSpace(elbowPole(OUT[side]))
    -- From the wrist to what is in the fist, and the way the arm comes to it, in the rig.
    local fist = at[bones.weapon] - at[`{name}_Hand`]
    local fore = at[`{name}_Hand`] - at[`{name}_Fore`]
    local turn = weapon
    if bones.weapon == "Glaive" then
        turn = turnTo(Vector3.yAxis, fore, weapon.YVector, goal - from)
        -- (Once more, now that it is known where the elbow is.)
        local _, lower = reach(bones, frames, name, ARM, from, goal - turn * fist, pole, 1)
        turn = turnTo(Vector3.yAxis, fore, weapon.YVector, lower * fore)
    end
    local wrist = reach(bones, frames, name, ARM, from, goal - turn * fist, pole, 1)
    frames[`{name}_Hand`] = turn + wrist
    local held = wrist + turn * fist
    frames[bones.weapon] = weapon + (held - weapon.YVector * slide)
    return held
end

-- The other hand: on the glaive as well, or where the key has it.
local function free(bones: Bones, frames: Frames, chest: CFrame, key: Key, weapon: CFrame, held: Vector3, own: Vector3)
    local at, side = bones.at, bones.other
    local name = `Arm{side}`
    local from = chest * (at[`{name}_Upper`] - at.Chest)
    local pole = chest:VectorToWorldSpace(elbowPole(OUT[side]))
    local long = bones.long[name]
    -- From its wrist to the middle of its fist, and which way the arm comes to it, in the rig.
    local fore = (at[`{name}_Hand`] - at[`{name}_Fore`]).Unit
    local fist = fore * 0.5
    local on = held + weapon.YVector * key.hold
    -- (No further along it than the arm reaches.)
    local most = long[1] + long[2] + 0.4
    local nearest = held + weapon.YVector * (from - held):Dot(weapon.YVector)
    local short = math.sqrt(math.max(0, most * most - (nearest - from).Magnitude ^ 2))
    local off = (on - nearest):Dot(weapon.YVector)
    if key.two > 0 and math.abs(off) > short then
        on = nearest + weapon.YVector * math.sign(off) * short
    end
    -- Closed round it: a hanging fist closes round what runs from back to front.
    local round = turnTo(-Vector3.zAxis, fore, weapon.YVector, on - from)
    local goal = own:Lerp(on - round * fist, key.two)
    local wrist, turn = reach(bones, frames, name, ARM, from, goal, pole, 1)
    frames[`{name}_Hand`] = turn:Lerp(round, key.two) + wrist
end

-- Where each joint is, by its name. `drag`: how the way it goes pulls at its plates (radians).
function SentinelPose.solve(bones: Bones, key: Key, right: Foot, left: Foot, drag: Vector3): Frames
    local at = bones.at
    local frames: Frames = {}
    local facing = CFrame.Angles(0, -math.rad(key.spin), 0)
    local twist, bent, sway = math.rad(key.twist), -math.rad(key.lean), -math.rad(key.sway)

    -- Its hips are never higher than both legs reach.
    local hipsAt = facing * Vector3.new(0, 0, -key.ahead)
    local high = at.Hips.Y + key.lift
    local hipsTurn = facing * CFrame.Angles(0, -twist * HIPS_TURN, 0) * CFrame.Angles(bent * HIPS_LEAN, 0, 0)
    for side, foot in { R = right, L = left } :: { [string]: Foot } do
        local name = `Leg{side}`
        local long = bones.long[name]
        local hangs = hipsTurn * (at[`{name}_Thigh`] - at.Hips)
        local off = hipsAt + hangs - foot.at
        local wide = Vector3.new(off.X, 0, off.Z).Magnitude
        local most = long[1] + long[2] - SLACK
        local up = math.sqrt(math.max(1, most * most - wide * wide))
        high = math.min(high, foot.at.Y + at[`{name}_Foot`].Y + up - hangs.Y)
    end
    local hips = hipsTurn + hipsAt + Vector3.new(0, high, 0)
    frames.Hips = hips
    local spine = facing * CFrame.Angles(0, -twist, 0) * CFrame.Angles(bent, 0, 0) * CFrame.Angles(0, 0, sway)
    local chest = spine + hips * (at.Chest - at.Hips)
    frames.Chest = chest
    -- It never takes its eyes off you.
    local gaze = facing
        * CFrame.Angles(0, -twist * HEAD_TURNS, 0)
        * CFrame.Angles(bent * HEAD_LEANS - math.rad(key.bow), 0, 0)
    frames.Neck = spine:Lerp(gaze, 0.5) + chest * (at.Neck - at.Chest)
    frames.Head = gaze + frames.Neck * (at.Head - at.Neck)

    leg(bones, frames, "R", hips, facing, right)
    leg(bones, frames, "L", hips, facing, left)
    skirts(bones, frames, hips, drag)

    -- (Its hands go up and down with its hips a little.)
    local settled = Vector3.new(0, (high - at.Hips.Y) * 0.5, 0)
    local weapon = facing * bones.turned(key.yaw, key.pitch, key.roll)
    local goal = facing * Vector3.new(key.hx, key.hy, -key.hz) + settled
    local held = hold(bones, frames, chest, weapon, goal, key.slide)
    free(bones, frames, chest, key, weapon, held, facing * Vector3.new(key.ox, key.oy, -key.oz) + settled)
    return frames
end

return SentinelPose
