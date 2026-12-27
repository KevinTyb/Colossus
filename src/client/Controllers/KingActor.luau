--!strict

--[[
    How the Scrap King is drawn (BruteActor): the shape of each moment of a move (KingShapes), his
    fists that stay on the floor while he pulls himself past them (Footing), the robe he drags
    (KingRobe), and the sleepers that climb out of it when he calls.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BruteFight = require(ReplicatedStorage.Shared:WaitForChild("Combat"):WaitForChild("BruteFight"))
local KingFight = require(Config:WaitForChild("KingFight"))
local KingRig = require(Config:WaitForChild("KingRig"))
local Sfx = require(Config:WaitForChild("Sfx"))

local BruteActor = require(script.Parent.BruteActor)
local EnemyFxController = require(script.Parent.EnemyFxController)
local Footing = require(script.Parent.Footing)
local JointBody = require(script.Parent.JointBody)
local KingBlocks = require(script.Parent.KingBlocks)
local KingPose = require(script.Parent.KingPose)
local KingRobe = require(script.Parent.KingRobe)
local KingShapes = require(script.Parent.KingShapes)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- He leans into the way he goes: degrees for each stud a second, and at most; and he turns to
-- the side of the fist that is in front (degrees for each stud).
local LEANS, LEANS_MOST, TURNS_WITH = 0.8, 13, 3.4
-- He rises as he pulls himself on (studs for each fist in the air).
local HEAVES = 0.35
-- His robe is heard every so many studs.
local DRAGS_EVERY = 9
-- So many of the sleepers climb out at each call.
local WAKE = 2

local GAIT: Footing.Gait = table.freeze({
    liftedAt = 2.3,
    bothAt = 4.6,
    airSlow = 0.4,
    airFast = 0.2,
    fast = 18,
    airHigh = 1.5,
})

local REST_RIGHT, REST_LEFT = KingPose.At.RightFist.Y, KingPose.At.LeftFist.Y

type Own = {
    robe: KingRobe.Robe,
    right: Footing.Limb,
    left: Footing.Limb,
    -- How often he has beaten on the floor in the call under way, and how many still sleep.
    beats: number,
    sleepers: number,
    dragged: number,
}

local function new(small: CFrame): Own
    local key = KingShapes.Asleep
    return {
        robe = KingRobe.new(),
        right = Footing.new(small * Vector3.new(key.rx, REST_RIGHT, -key.rz), small.Rotation),
        left = Footing.new(small * Vector3.new(key.lx, REST_LEFT, -key.lz), small.Rotation),
        beats = 0,
        sleepers = #KingRig.Sleepers,
        dragged = 0,
    }
end

-- The next one that sleeps in his robe is not there any more: it has climbed out.
local function wake(actor: BruteActor.Actor, own: Own, frames: BruteActor.Frames)
    local name: string? = KingRig.Sleepers[#KingRig.Sleepers - own.sleepers + 1]
    if name == nil then
        return
    end
    own.sleepers -= 1
    JointBody.show(actor.body, name, false)
    local at = JointBody.placeOf(actor.body, actor.ground, frames, name)
    SoundPlayer.play(Sfx.king.climbs, at)
    EnemyFxController.dust(at, 8, 9, 1)
end

local function during(actor: BruteActor.Actor, now: BruteActor.Doing, frames: BruteActor.Frames)
    local own: Own = actor.own
    local how = now.how
    if now.stage == "Strike" and how ~= nil and how.kind == "Call" then
        -- (KingShapes: a fist comes down four times.)
        local beats = math.floor(now.through * 4)
        if beats > own.beats then
            own.beats = beats
            local hand = if beats % 2 == 0 then own.right else own.left
            local at = hand.at * actor.size
            SoundPlayer.play(Sfx.king.lands, at, 0.7)
            EnemyFxController.dust(at, 10, 12, 1.4)
            EnemyFxController.shake(0.4, 0.25)
            if beats <= WAKE then
                wake(actor, own, frames)
            end
        end
    else
        own.beats = 0
    end
end

-- One fist on this frame.
local function moveHand(actor: BruteActor.Actor, own: Own, isRight: boolean, small: CFrame, dt: number, floor: number)
    local key = actor.key
    local hand, other = own.right, own.left
    local x, high, z, rest = key.rx, key.ry, key.rz, REST_RIGHT
    if not isRight then
        hand, other = own.left, own.right
        x, high, z, rest = key.lx, key.ly, key.lz, REST_LEFT
    end
    -- (In a leap the floor isn't under him.)
    local off = small.Position.Y - floor
    local goal = small * Vector3.new(x, high + rest, -z)
    local velocity = actor.velocity / actor.size
    local landed =
        Footing.update(hand, other, GAIT, os.clock(), dt, goal, math.max(high, off), velocity, small.Rotation)
    if landed > 0 then
        local at = Vector3.new(hand.at.X, floor, hand.at.Z) * actor.size
        SoundPlayer.play(Sfx.king.fist, at, landed + 0.4)
        EnemyFxController.dust(at, 3, 6, 0.9)
    end
end

local function fistOf(hand: Footing.Limb, small: CFrame): KingPose.Fist
    return { at = small:PointToObjectSpace(hand.at), turn = small.Rotation:Inverse() * hand.yaw, free = hand.free }
end

local function solve(actor: BruteActor.Actor, small: CFrame, floor: number, dt: number): BruteActor.Frames
    local own: Own = actor.own
    moveHand(actor, own, true, small, dt, floor)
    moveHand(actor, own, false, small, dt, floor)
    local right, left = fistOf(own.right, small), fistOf(own.left, small)

    local key = table.clone(actor.key)
    local goes = small:VectorToObjectSpace(actor.velocity) / actor.size
    local walks = 1 - math.max(own.right.free, own.left.free)
    key.lean += math.clamp(-goes.Z * LEANS, -LEANS_MOST, LEANS_MOST) * walks
    key.sway += math.clamp(goes.X * LEANS, -LEANS_MOST, LEANS_MOST) * walks
    key.twist += math.clamp((right.at.Z - left.at.Z) * TURNS_WITH, -20, 20) * walks
    local inAir = (if own.right.airAt ~= nil then 1 else 0) + (if own.left.airAt ~= nil then 1 else 0)
    key.lift += inAir * HEAVES * walks
    -- He breathes.
    local breath = math.sin(os.clock() * 1.5)
    key.lift += breath * 0.08
    key.lean += breath * 0.8

    local frames = KingPose.solve(key, right, left)
    KingRobe.update(own.robe, small, frames, floor, dt)
    KingPose.follow(frames)

    own.dragged += Vector3.new(goes.X, 0, goes.Z).Magnitude * dt
    if own.dragged > DRAGS_EVERY then
        own.dragged = 0
        SoundPlayer.play(Sfx.king.drags, actor.ground.Position)
    end
    return frames
end

local function lights(how: BruteFight.Step, index: number): boolean
    if how.kind == "Sweep" then
        return ((how.from or 0) > 0) == (index == 1)
    end
    return how.kind == "Slam" or how.kind == "Leap"
end

local FIST_TOP, FIST_UNDER = Vector3.new(0, 0.3, 0), Vector3.new(0, -1.5, -0.6)

local LOOK: BruteActor.Look = {
    fight = KingFight,
    rig = {
        art = "ScrapKing",
        prefix = "VV_SK_",
        joints = KingRig.Joints,
        right = "RightUpperArm",
        left = "LeftUpperArm",
        blocks = KingBlocks,
        -- (They are asleep.)
        faint = { Sleeper1 = 0.35, Sleeper2 = 0.35, Sleeper3 = 0.35 },
    },
    sounds = Sfx.king,
    fire = Color3.fromHex("#FF8A2C"),
    streaks = {
        { joint = "RightFist", from = FIST_TOP, to = FIST_UNDER, seconds = 0.22 },
        { joint = "LeftFist", from = FIST_TOP, to = FIST_UNDER, seconds = 0.22 },
    },
    stands = Vector3.new(4.6, 9, 4.6),
    inside = 4.2,
    asleepFor = 0.8,
    asleep = KingShapes.Asleep,
    wakes = KingShapes.Roar,
    ready = KingShapes.Ready,
    beaten = KingShapes.Beaten,
    new = new,
    at = KingShapes.at,
    keyRate = 34,
    restRate = 6,
    solve = solve,
    during = during,
    lights = lights,
}

local KingActor = {}

function KingActor.start()
    BruteActor.draws(LOOK)
end

return KingActor
