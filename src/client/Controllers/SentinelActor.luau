--!strict

--[[
    How the Two Sentinels are drawn (BruteActor): the shape of each moment of a move (GlaiveShapes,
    ShieldShapes), their feet that stay where they are set down (Footing), and what a blow does to
    the shield it lands on.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BruteFight = require(ReplicatedStorage.Shared:WaitForChild("Combat"):WaitForChild("BruteFight"))
local PairFight = require(Config:WaitForChild("PairFight"))
local SentinelRig = require(Config:WaitForChild("SentinelRig"))
local Sfx = require(Config:WaitForChild("Sfx"))

local BruteActor = require(script.Parent.BruteActor)
local EnemyFxController = require(script.Parent.EnemyFxController)
local Footing = require(script.Parent.Footing)
local GlaiveShapes = require(script.Parent.GlaiveShapes)
local JointBody = require(script.Parent.JointBody)
local SentinelBlocks = require(script.Parent.SentinelBlocks)
local SentinelPose = require(script.Parent.SentinelPose)
local ShieldShapes = require(script.Parent.ShieldShapes)
local SoundPlayer = require(script.Parent.SoundPlayer)

local TEAL = Color3.fromHex("#3EF2D0")

-- They lean into the way they go: degrees for each stud a second, and at most.
local LEANS, LEANS_MOST = 0.9, 12
-- Their hips go down with every step (studs), and their plates trail (radians for each stud a
-- second, and at most).
local DIPS, TRAILS, TRAILS_MOST = 0.16, 0.022, 0.5
-- A blow on the shield throws it back so far, for so long (studs, seconds).
local JOLT, JOLT_FOR = 0.7, 0.28

local GAIT: Footing.Gait = table.freeze({
    liftedAt = 1.1,
    bothAt = 3.6,
    airSlow = 0.34,
    airFast = 0.17,
    fast = 18,
    airHigh = 0.75,
})

type Own = {
    bones: SentinelPose.Bones,
    right: Footing.Limb,
    left: Footing.Limb,
    -- How often its shield has been hit, and when last.
    guarded: number,
    joltAt: number,
    isOpen: boolean,
    drag: Vector3,
    dips: number,
}

local function newOf(bones: SentinelPose.Bones, asleep: BruteActor.Key): (small: CFrame) -> Own
    return function(small: CFrame): Own
        return {
            bones = bones,
            right = Footing.new(small * Vector3.new(asleep.rx, 0, -asleep.rz), small.Rotation),
            left = Footing.new(small * Vector3.new(asleep.lx, 0, -asleep.lz), small.Rotation),
            guarded = 0,
            joltAt = -1,
            isOpen = false,
            drag = Vector3.zero,
            dips = 0,
        }
    end
end

-- One foot on this frame.
local function moveFoot(actor: BruteActor.Actor, own: Own, isRight: boolean, small: CFrame, dt: number, floor: number)
    local key = actor.key
    local foot, other = own.right, own.left
    local x, high, z = key.rx, key.ry, key.rz
    if not isRight then
        foot, other = own.left, own.right
        x, high, z = key.lx, key.ly, key.lz
    end
    -- (In a leap the floor isn't under it.)
    local off = small.Position.Y - floor
    local turn = small.Rotation * CFrame.Angles(0, -math.rad(key.spin), 0)
    local goal = small.Position + turn * Vector3.new(x, high, -z)
    -- (Side on, the foot that is behind points outwards.)
    local out = math.clamp(key.twist, -50, 50) * (if z < 0 then 0.9 else 0.15)
    local yaw = turn * CFrame.Angles(0, -math.rad(out), 0)
    local velocity = actor.velocity / actor.size
    local landed = Footing.update(foot, other, GAIT, os.clock(), dt, goal, math.max(high, off), velocity, yaw)
    if landed > 0 then
        local at = Vector3.new(foot.at.X, floor, foot.at.Z) * actor.size
        SoundPlayer.play(Sfx.sentinels.step, at, landed + 0.3)
        EnemyFxController.dust(at, 2, 5, 0.7)
    end
end

local function footOf(foot: Footing.Limb, small: CFrame, floor: number): SentinelPose.Foot
    local at = small:PointToObjectSpace(foot.at)
    -- (Never under the floor.)
    return {
        at = Vector3.new(at.X, math.max(at.Y, floor - small.Position.Y), at.Z),
        turn = small.Rotation:Inverse() * foot.yaw,
    }
end

local function solve(actor: BruteActor.Actor, small: CFrame, floor: number, dt: number): BruteActor.Frames
    local own: Own = actor.own
    moveFoot(actor, own, true, small, dt, floor)
    moveFoot(actor, own, false, small, dt, floor)

    local key = table.clone(actor.key)
    local goes = small:VectorToObjectSpace(actor.velocity) / actor.size
    key.lean += math.clamp(-goes.Z * LEANS, -LEANS_MOST, LEANS_MOST) * 0.6
    key.sway += math.clamp(goes.X * LEANS, -LEANS_MOST, LEANS_MOST) * 0.6
    local isStepping = own.right.airAt ~= nil or own.left.airAt ~= nil
    own.dips += ((if isStepping then DIPS else 0) - own.dips) * (1 - math.exp(-dt * 14))
    key.lift -= own.dips
    local breath = math.sin(os.clock() * 1.7 + actor.size)
    key.lift += breath * 0.04
    key.hy += breath * 0.05
    key.lean += breath * 0.7
    local jolt = 1 - math.clamp((os.clock() - own.joltAt) / JOLT_FOR, 0, 1)
    if jolt > 0 then
        key.hz -= JOLT * jolt * jolt
        key.lean -= 9 * jolt * jolt
        key.pitch -= 12 * jolt * jolt
    end

    local drags = Vector3.new(-goes.X, 0, -goes.Z) * TRAILS
    if drags.Magnitude > TRAILS_MOST then
        drags = drags.Unit * TRAILS_MOST
    end
    -- (What it leaves behind it hangs back: going forward throws the back plate up.)
    own.drag = own.drag:Lerp(Vector3.new(drags.X, 0, -drags.Z), 1 - math.exp(-dt * 7))
    return SentinelPose.solve(own.bones, key, footOf(own.right, small, floor), footOf(own.left, small, floor), own.drag)
end

local function isOpen(actor: BruteActor.Actor): boolean
    return actor.model:GetAttribute("Open") == true
end

local function guards(actor: BruteActor.Actor, _now: BruteActor.Doing, frames: BruteActor.Frames)
    local own: Own = actor.own
    local guarded = BruteActor.numberOf(actor.model, "Guarded", 0)
    local open = isOpen(actor)
    if guarded == own.guarded and open == own.isOpen then
        return
    end
    local at = JointBody.placeOf(actor.body, actor.ground, frames, "Shield")
    if guarded ~= own.guarded then
        own.guarded = guarded
        own.joltAt = os.clock()
        SoundPlayer.play(Sfx.sentinels.guards, at)
        EnemyFxController.sparks(at, 9, TEAL)
    end
    if open and not own.isOpen then
        SoundPlayer.play(Sfx.sentinels.opens, at)
        EnemyFxController.sparks(at, 24, TEAL)
        EnemyFxController.shake(0.25, 0.2)
    end
    own.isOpen = open
end

local function rigOf(
    name: string,
    prefix: string,
    joints: { SentinelRig.Joint },
    blocks: { JointBody.Block }
): JointBody.Rig
    -- (Both come in one file: what their pieces' names begin with tells them apart.)
    return {
        art = "TwoSentinels",
        prefix = prefix,
        name = name,
        joints = joints,
        right = "ArmR_Upper",
        left = "ArmL_Upper",
        blocks = blocks,
    }
end

local GLAIVE_BONES = SentinelPose.bones(SentinelRig.Glaive, "R", "Glaive", SentinelPose.glaive)
local SHIELD_BONES = SentinelPose.bones(SentinelRig.Shield, "L", "Shield", SentinelPose.shield)
local WIDE, TALL = SentinelRig.Face[1] / 2, SentinelRig.Face[2] / 2

local GLAIVE: BruteActor.Look = {
    fight = PairFight.Glaive,
    rig = rigOf("SentinelGlaive", "VV_TG_", SentinelRig.Glaive, SentinelBlocks.Glaive),
    sounds = Sfx.sentinels,
    fire = TEAL,
    streaks = {
        {
            joint = "Glaive",
            from = Vector3.yAxis * SentinelRig.Blade[1],
            to = Vector3.yAxis * SentinelRig.Blade[2],
            seconds = 0.2,
        },
    },
    stands = Vector3.new(3.2, 9, 3.2),
    inside = 3,
    asleepFor = 0.6,
    asleep = GlaiveShapes.Asleep,
    wakes = GlaiveShapes.Wakes,
    ready = GlaiveShapes.Ready,
    beaten = GlaiveShapes.Beaten,
    new = newOf(GLAIVE_BONES, GlaiveShapes.Asleep),
    at = GlaiveShapes.at,
    keyRate = 38,
    restRate = 7,
    solve = solve,
    lights = function(_how: BruteFight.Step, _index: number): boolean
        return true
    end,
}

local SHIELD: BruteActor.Look = {
    fight = PairFight.Shield,
    rig = rigOf("SentinelShield", "VV_TS_", SentinelRig.Shield, SentinelBlocks.Shield),
    sounds = Sfx.sentinels,
    fire = TEAL,
    streaks = {
        { joint = "Shield", from = Vector3.new(-WIDE, TALL, 0), to = Vector3.new(-WIDE, -TALL, 0), seconds = 0.16 },
        { joint = "Shield", from = Vector3.new(WIDE, TALL, 0), to = Vector3.new(WIDE, -TALL, 0), seconds = 0.16 },
    },
    stands = Vector3.new(4, 8.4, 4),
    inside = 3.6,
    asleepFor = 0.9,
    asleep = ShieldShapes.Asleep,
    wakes = ShieldShapes.Wakes,
    ready = ShieldShapes.Ready,
    beaten = ShieldShapes.Beaten,
    stance = function(actor: BruteActor.Actor): BruteActor.Key
        return if isOpen(actor) then ShieldShapes.Open else ShieldShapes.Ready
    end,
    new = newOf(SHIELD_BONES, ShieldShapes.Asleep),
    at = ShieldShapes.at,
    keyRate = 34,
    restRate = 7,
    solve = solve,
    during = guards,
    lights = function(how: BruteFight.Step, index: number): boolean
        -- (Swung, one of its edges is in front.)
        return if how.kind == "Sweep" then index == 1 else how.kind == "Slam"
    end,
}

local SentinelActor = {}

function SentinelActor.start()
    BruteActor.draws(GLAIVE)
    BruteActor.draws(SHIELD)
end

return SentinelActor
