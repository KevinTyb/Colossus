--!strict

--[[
    The Restorer's Blade moves, as poses keyed in time. Played in code on the R15 joints
    (client SwordAnimation), so no animation uploads are needed. Pure data and maths,
    so it is tested in Lune.

    A pose is a set of channels in degrees (studs for rootDrop). A missing channel is 0,
    which is the character's own walk or idle animation untouched.

      armPitch   right arm raised forward (90 = level, 180 = straight up, < 0 = back)
      armYaw     right arm swung across the body (+ = to the left, - = out to the right)
      armOut     right arm lifted out to the side
      armRoll    right arm twisted along itself
      elbow      right forearm bent up
      wrist      right hand bent (- = blade tips down toward the arm's line)
      waistYaw   upper body turned (+ = to the left)
      waistBend  upper body bent forward
      rootLean   whole body leaned forward from the hips
      rootDrop   whole body lowered, on top of what the bent legs need
      neckBow    head bowed
      lHip/rHip  leg swung forward (- = back)
      lKnee/rKnee  knee bent
      lArmPitch  left arm raised forward
      lArmOut    left arm lifted out to the side

    The blade points straight out of the fist, so with the arm hanging and the wrist
    bent down a little it is carried forward and low.
]]

export type Pose = { [string]: number }
export type Ease = "Smooth" | "Snap"
export type Key = { t: number, pose: Pose, ease: Ease }
export type Track = {
    name: string,
    keys: { Key },
    duration: number,
    -- When the blade passes through the target: the sound, the burst and the hit.
    hitAt: number,
    -- When the blade's trail shows.
    trailFrom: number,
    trailTo: number,
}

local SwordPoses = {}

-- Holding the sword at rest: forearm up a little, the tip forward and low.
SwordPoses.Carry = table.freeze({ elbow = 35, wrist = -50, armOut = 6 }) :: Pose

-- The charging stance: head bowed, right foot back, low, blade trailing behind.
SwordPoses.ChargeStance = table.freeze({
    armPitch = -18,
    armOut = 22,
    armYaw = -15,
    armRoll = -90,
    elbow = 5,
    wrist = -60,
    waistYaw = -25,
    waistBend = 18,
    rootLean = 8,
    neckBow = 32,
    lHip = 40,
    lKnee = 60,
    rHip = -30,
    rKnee = 12,
    lArmPitch = 35,
    lArmOut = 12,
}) :: Pose

local function key(t: number, ease: Ease, pose: Pose): Key
    return table.freeze({ t = t, pose = if table.isfrozen(pose) then pose else table.freeze(pose), ease = ease })
end

local function track(name: string, hitAt: number, trailFrom: number, trailTo: number, keys: { Key }): Track
    return table.freeze({
        name = name,
        keys = table.freeze(keys),
        duration = keys[#keys].t,
        hitAt = hitAt,
        trailFrom = trailFrom,
        trailTo = trailTo,
    })
end

-- 1: swipe to the left (forehand, right to left across the front).
local swipeLeftHit = {
    armPitch = 80,
    armYaw = 40,
    elbow = 5,
    wrist = -85,
    waistYaw = 28,
    waistBend = 10,
    lArmPitch = 10,
    lArmOut = 30,
    lHip = 14,
    rHip = -10,
}
local swipeLeft = track("SwipeLeft", 0.15, 0.08, 0.3, {
    key(0.09, "Smooth", {
        armPitch = 85,
        armYaw = -45,
        elbow = 25,
        wrist = -75,
        waistYaw = -25,
        waistBend = 6,
        lArmPitch = 25,
        lArmOut = 15,
        lHip = 10,
        rHip = -8,
    }),
    key(0.21, "Snap", swipeLeftHit),
    key(0.28, "Smooth", swipeLeftHit),
    key(0.5, "Smooth", SwordPoses.Carry),
})

-- 2: swipe back to the right (backhand, rising a little).
local swipeRightHit = {
    armPitch = 100,
    armYaw = -40,
    elbow = 5,
    wrist = -80,
    waistYaw = -28,
    waistBend = 4,
    lArmPitch = 20,
    lArmOut = 10,
    lHip = 10,
    rHip = -12,
}
local swipeRight = track("SwipeRight", 0.14, 0.07, 0.29, {
    key(0.08, "Smooth", {
        armPitch = 80,
        armYaw = 45,
        elbow = 55,
        wrist = -60,
        waistYaw = 25,
        waistBend = 8,
        lArmOut = 25,
        lHip = 12,
        rHip = -10,
    }),
    key(0.2, "Snap", swipeRightHit),
    key(0.27, "Smooth", swipeRightHit),
    key(0.5, "Smooth", SwordPoses.Carry),
})

-- 3: up over the head and down in one heavy slash.
local overheadHit = {
    armPitch = 45,
    elbow = 0,
    wrist = -60,
    waistBend = 26,
    rootLean = 6,
    neckBow = 12,
    lHip = 35,
    lKnee = 45,
    rHip = -25,
    rKnee = 12,
    lArmPitch = -10,
    lArmOut = 25,
}
local overhead = track("Overhead", 0.25, 0.16, 0.38, {
    key(0.15, "Smooth", {
        armPitch = 170,
        armYaw = 12,
        elbow = 35,
        wrist = -25,
        waistBend = -10,
        neckBow = -12,
        lArmPitch = 60,
        lArmOut = 20,
        lHip = 8,
    }),
    key(0.29, "Snap", overheadHit),
    key(0.4, "Smooth", overheadHit),
    key(0.66, "Smooth", SwordPoses.Carry),
})

-- The charged release: a wide sweep from far right to far left, lunging forward.
local releaseHit = {
    armPitch = 85,
    armYaw = 55,
    elbow = 0,
    wrist = -85,
    waistYaw = 40,
    waistBend = 14,
    rootLean = 12,
    neckBow = 5,
    lHip = 50,
    lKnee = 45,
    rHip = -40,
    rKnee = 5,
    lArmOut = 45,
}
SwordPoses.ChargedRelease = track("ChargedRelease", 0.16, 0.06, 0.34, {
    key(0.08, "Smooth", {
        armPitch = 88,
        armYaw = -70,
        elbow = 15,
        wrist = -80,
        waistYaw = -40,
        waistBend = 12,
        neckBow = 10,
        lHip = 40,
        lKnee = 60,
        rHip = -30,
        rKnee = 12,
        lArmPitch = 20,
        lArmOut = 30,
    }),
    key(0.22, "Snap", releaseHit),
    key(0.4, "Smooth", releaseHit),
    key(0.75, "Smooth", SwordPoses.Carry),
})

-- The blade awakening (level-10 cutscene): the sword raised upright before the face,
-- held while the dark aura fuses in, then lowered. Never trails or "hits".
local behold = {
    armYaw = 30,
    armPitch = 70,
    elbow = 50,
    wrist = -30,
    waistBend = -4,
    neckBow = -6,
    lArmOut = 12,
}
SwordPoses.Behold = track("Behold", math.huge, -1, -1, {
    key(0.8, "Smooth", behold),
    key(15, "Smooth", behold),
    key(15.8, "Smooth", SwordPoses.Carry),
})

-- The Gate Lion's end, if the player chooses to execute him: the blade raised high in
-- both hands, held a long moment over his bowed neck, then brought down in one stroke.
local executionRaised = {
    armPitch = 175,
    armYaw = 10,
    elbow = 30,
    wrist = -20,
    waistBend = -12,
    neckBow = -14,
    lArmPitch = 165,
    lArmOut = 8,
    lHip = 10,
    rHip = -8,
}
local executionHit = {
    armPitch = 55,
    armYaw = 8,
    elbow = 0,
    wrist = -70,
    waistBend = 30,
    rootLean = 10,
    neckBow = 18,
    lArmPitch = 60,
    lArmOut = 6,
    lHip = 40,
    lKnee = 50,
    rHip = -25,
    rKnee = 10,
}
SwordPoses.Execution = track("Execution", 1.45, 1.2, 1.6, {
    key(0.7, "Smooth", executionRaised),
    key(1.2, "Smooth", executionRaised),
    key(1.45, "Snap", executionHit),
    key(2.6, "Smooth", executionHit),
    key(3.4, "Smooth", SwordPoses.Carry),
})

-- The awakened blade's dive: spring up with the blade swung back over the head, knees
-- tucked; at the top, plunge at an angle with the blade thrust ahead like a spear and
-- the body stretched behind it; land crouched with the blade driven into the ground.
-- LeapSeconds and DiveSeconds are also how long the character flies up and down.
SwordPoses.LeapSeconds = 0.38
SwordPoses.DiveSeconds = 0.24
local LEAP, DIVE = SwordPoses.LeapSeconds, SwordPoses.LeapSeconds + SwordPoses.DiveSeconds
local tuck = {
    armPitch = 170,
    elbow = 40,
    wrist = -20,
    waistBend = 8,
    rootLean = 15,
    neckBow = -8,
    lHip = 65,
    lKnee = 95,
    rHip = 45,
    rKnee = 95,
    lArmPitch = 40,
    lArmOut = 30,
}
local spear = {
    armPitch = 70,
    elbow = 0,
    wrist = -70,
    waistBend = 12,
    rootLean = 30,
    neckBow = 12,
    lHip = -20,
    lKnee = 30,
    rHip = -40,
    rKnee = 25,
    lArmPitch = -30,
    lArmOut = 35,
}
local landed = {
    armPitch = 40,
    elbow = 0,
    wrist = -70,
    waistBend = 30,
    rootLean = 10,
    neckBow = 15,
    lHip = 50,
    lKnee = 80,
    rHip = -35,
    rKnee = 40,
    lArmPitch = 10,
    lArmOut = 40,
}
SwordPoses.Dive = track("Dive", DIVE, LEAP * 0.7, DIVE + 0.05, {
    key(0.12, "Smooth", tuck),
    key(LEAP, "Smooth", tuck),
    key(LEAP + 0.08, "Snap", spear),
    key(DIVE, "Smooth", spear),
    key(DIVE + 0.1, "Snap", landed),
    key(DIVE + 0.55, "Smooth", landed),
    key(DIVE + 1, "Smooth", SwordPoses.Carry),
})

--[[
    The Warden's phase change (Config/WardenScenes.change). Your blow is stopped dead over
    your head, and you push against it; you are thrown back; then a weight you can't see
    puts you on one knee, and holds you there when you try to get up.
]]
local caught = {
    armPitch = 142,
    armYaw = 4,
    elbow = 4,
    wrist = -84,
    waistBend = 4,
    neckBow = -22,
    rootLean = 4,
    lArmPitch = 118,
    lArmOut = 6,
    lHip = 32,
    lKnee = 38,
    rHip = -24,
    rKnee = 10,
}
-- Leaning into it with everything: it doesn't move.
local pushing = {
    armPitch = 156,
    armYaw = 4,
    elbow = 8,
    wrist = -84,
    waistBend = 12,
    neckBow = -14,
    rootLean = 10,
    lArmPitch = 134,
    lArmOut = 3,
    lHip = 40,
    lKnee = 48,
    rHip = -30,
    rKnee = 8,
}
SwordPoses.Caught = track("Caught", math.huge, -1, -1, {
    key(0.02, "Snap", caught),
    key(1.1, "Smooth", pushing),
    key(1.9, "Smooth", caught),
    key(3.1, "Smooth", pushing),
    key(4.6, "Smooth", pushing),
    key(5.6, "Smooth", caught),
    key(8, "Smooth", caught),
})

SwordPoses.Flung = track("Flung", math.huge, -1, -1, {
    key(0.1, "Snap", {
        armPitch = 70,
        armOut = 55,
        elbow = 20,
        wrist = -40,
        waistBend = -26,
        neckBow = 22,
        rootLean = -16,
        lArmPitch = 60,
        lArmOut = 50,
        lHip = 45,
        lKnee = 35,
        rHip = 28,
        rKnee = 50,
    }),
    -- Down on both feet, sliding, bent double.
    key(0.6, "Smooth", {
        armPitch = -20,
        armOut = 40,
        elbow = 15,
        wrist = -50,
        waistBend = 34,
        neckBow = -12,
        rootLean = 14,
        lArmPitch = 20,
        lArmOut = 38,
        lHip = 62,
        lKnee = 78,
        rHip = -18,
        rKnee = 42,
    }),
    key(1.4, "Smooth", {
        armOut = 24,
        elbow = 25,
        wrist = -50,
        waistBend = 20,
        neckBow = -8,
        rootLean = 6,
        lArmOut = 20,
        lHip = 40,
        lKnee = 50,
        rHip = -14,
        rKnee = 24,
    }),
})

-- On the right knee, the sword's tip on the stone, the head pushed down.
local forced = {
    armPitch = 14,
    armOut = 14,
    elbow = 12,
    wrist = -42,
    waistBend = 30,
    neckBow = 38,
    rootDrop = -0.15,
    lArmPitch = 42,
    lArmOut = 8,
    lHip = 86,
    lKnee = 92,
    rHip = -4,
    rKnee = 96,
}
local rising = {
    armPitch = 18,
    armOut = 18,
    elbow = 8,
    wrist = -40,
    waistBend = 20,
    neckBow = 6,
    rootDrop = -0.1,
    lArmPitch = 40,
    lArmOut = 12,
    lHip = 74,
    lKnee = 84,
    rHip = -10,
    rKnee = 66,
}
-- Still on the knee, but looking up at him.
local watching = {
    armPitch = 12,
    armOut = 14,
    elbow = 12,
    wrist = -40,
    waistBend = 6,
    neckBow = -26,
    rootDrop = -0.15,
    lArmPitch = 36,
    lArmOut = 8,
    lHip = 86,
    lKnee = 92,
    rHip = -4,
    rKnee = 96,
}
SwordPoses.Forced = track("Forced", math.huge, -1, -1, {
    key(0.24, "Snap", forced),
    key(1.5, "Smooth", forced),
    key(2.5, "Smooth", rising),
    key(2.9, "Smooth", rising),
    key(3.15, "Snap", forced),
    key(5, "Smooth", forced),
    key(6.4, "Smooth", watching),
    key(24.4, "Smooth", watching),
    key(25.9, "Smooth", SwordPoses.Carry),
})

SwordPoses.Combo = table.freeze({ swipeLeft, swipeRight, overhead }) :: { Track }

local function ease(alpha: number, kind: Ease): number
    if kind == "Snap" then
        return 1 - (1 - alpha) * (1 - alpha)
    end
    return 0.5 - math.cos(alpha * math.pi) * 0.5
end

-- `a` blended toward `b`: 0 gives `a`, 1 gives `b`. Channels missing on one side are 0.
function SwordPoses.blend(a: Pose, b: Pose, alpha: number): Pose
    local out: Pose = {}
    for name, value in a do
        out[name] = value + ((b[name] or 0) - value) * alpha
    end
    for name, value in b do
        if a[name] == nil then
            out[name] = value * alpha
        end
    end
    return out
end

-- The pose `t` seconds into `move`, starting from the pose the character was in.
function SwordPoses.sample(move: Track, t: number, from: Pose): Pose
    local previousT = 0
    local previous = from
    for _, k in move.keys do
        if t <= k.t then
            local span = k.t - previousT
            local alpha = if span > 0 then math.clamp((t - previousT) / span, 0, 1) else 1
            return SwordPoses.blend(previous, k.pose, ease(alpha, k.ease))
        end
        previousT = k.t
        previous = k.pose
    end
    return SwordPoses.blend(previous, previous, 1)
end

--[[
    How far the hips must drop so both feet stay near the ground with the legs bent as
    the pose says, plus the pose's own rootDrop. `upper` and `lower` are the leg's two
    lengths in studs (thigh, and shin with foot).
]]
function SwordPoses.legDrop(pose: Pose, upper: number, lower: number): number
    local function height(hip: number, knee: number): number
        local thigh = math.rad(hip)
        local shin = math.rad(hip - knee)
        return upper * math.cos(thigh) + lower * math.cos(shin)
    end
    local left = height(pose.lHip or 0, pose.lKnee or 0)
    local right = height(pose.rHip or 0, pose.rKnee or 0)
    local drop = upper + lower - (left + right) / 2
    return math.max(drop, 0) + (pose.rootDrop or 0)
end

return table.freeze(SwordPoses)
