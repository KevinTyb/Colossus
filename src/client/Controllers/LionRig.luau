--!strict

--[[
    The Gate Lion's body in numbers: its poses, its gaits and the maths that turns a
    pose into joint rotations (BossAnimator applies them to the model every frame).

    A pose says where the hips are, how the spine, chest, head and tail bend, and where
    each paw or foot should be; arms and legs then reach for those spots (two-bone IK),
    with elbows bending back and knees forward. Spots are in "ground space": studs
    from the floor under the Lion, x to his right, z behind him (his front is -Z).

    Phase 1 he is a beast on all fours, the spear dragged in his right paw. Phase 2 he
    stands, hunched and hurting, almost a man again. Nothing here touches the game, so
    it can be checked with plain maths.
]]

local LionRig = {}

export type Pose = {
    -- The pelvis joint moved this far from where it stands in the rest pose.
    hips: Vector3,
    -- Rotations (pitch, yaw, roll in radians; pitch below 0 leans forward).
    spine: Vector3,
    chest: Vector3,
    head: Vector3,
    tail: Vector3,
    -- 0 shut, 1 wide open.
    jaw: number,
    -- Where each paw or foot touches (ground space).
    handL: Vector3,
    handR: Vector3,
    footL: Vector3,
    footR: Vector3,
    -- Each hand's turn (pitch, yaw, roll) relative to the body's facing. The spear lies
    -- along the right hand: (0, 0, 0) points it straight ahead, level.
    gripL: Vector3,
    gripR: Vector3,
    -- Which way the elbows and knees point (body space).
    elbowL: Vector3,
    elbowR: Vector3,
    kneeL: Vector3,
    kneeR: Vector3,
    -- Which way the shield on the left forearm should face, or zero for the arm's own.
    shield: Vector3,
}

export type PoseChanges = {
    hips: Vector3?,
    spine: Vector3?,
    chest: Vector3?,
    head: Vector3?,
    tail: Vector3?,
    jaw: number?,
    handL: Vector3?,
    handR: Vector3?,
    footL: Vector3?,
    footR: Vector3?,
    gripL: Vector3?,
    gripR: Vector3?,
    elbowL: Vector3?,
    elbowR: Vector3?,
    kneeL: Vector3?,
    kneeR: Vector3?,
    shield: Vector3?,
}

-- The rig as measured from the model at rest: each joint's position from the root's
-- centre, which joint it hangs from, and how far paws and feet reach below the wrist
-- and ankle joints.
export type Skeleton = {
    rest: { [string]: Vector3? },
    parentOf: { [string]: string },
    floor: number,
    pawDrop: number,
    footDrop: number,
}

local rad = math.rad

local function v(x: number, y: number, z: number): Vector3
    return Vector3.new(x, y, z)
end

local function deg(pitch: number, yaw: number, roll: number): Vector3
    return Vector3.new(rad(pitch), rad(yaw), rad(roll))
end

local function rotation(angles: Vector3): CFrame
    return CFrame.fromEulerAnglesYXZ(angles.X, angles.Y, angles.Z)
end

function LionRig.with(base: Pose, c: PoseChanges): Pose
    return {
        hips = c.hips or base.hips,
        spine = c.spine or base.spine,
        chest = c.chest or base.chest,
        head = c.head or base.head,
        tail = c.tail or base.tail,
        jaw = c.jaw or base.jaw,
        handL = c.handL or base.handL,
        handR = c.handR or base.handR,
        footL = c.footL or base.footL,
        footR = c.footR or base.footR,
        gripL = c.gripL or base.gripL,
        gripR = c.gripR or base.gripR,
        elbowL = c.elbowL or base.elbowL,
        elbowR = c.elbowR or base.elbowR,
        kneeL = c.kneeL or base.kneeL,
        kneeR = c.kneeR or base.kneeR,
        shield = c.shield or base.shield,
    }
end

-- `a` moved `t` of the way to `b`.
function LionRig.blend(a: Pose, b: Pose, t: number): Pose
    local function l(x: Vector3, y: Vector3): Vector3
        return x:Lerp(y, t)
    end
    return {
        hips = l(a.hips, b.hips),
        spine = l(a.spine, b.spine),
        chest = l(a.chest, b.chest),
        head = l(a.head, b.head),
        tail = l(a.tail, b.tail),
        jaw = a.jaw + (b.jaw - a.jaw) * t,
        handL = l(a.handL, b.handL),
        handR = l(a.handR, b.handR),
        footL = l(a.footL, b.footL),
        footR = l(a.footR, b.footR),
        gripL = l(a.gripL, b.gripL),
        gripR = l(a.gripR, b.gripR),
        elbowL = l(a.elbowL, b.elbowL),
        elbowR = l(a.elbowR, b.elbowR),
        kneeL = l(a.kneeL, b.kneeL),
        kneeR = l(a.kneeR, b.kneeR),
        shield = l(a.shield, b.shield),
    }
end

local BACK = v(0, 0, 1)
local FRONT = v(0, 0, -1)
local NONE = Vector3.zero

-- Phase 1: the beast. Low on all fours, back bent, head thrust forward and down,
-- the spear dragged along the floor in the right paw.
LionRig.prowl = table.freeze({
    hips = v(0, -1.5, 1.6),
    spine = deg(-68, 0, 0),
    chest = deg(-6, 0, 0),
    head = deg(58, 0, 0),
    tail = deg(80, 0, 0),
    jaw = 0.1,
    handL = v(-3, 0, -3.6),
    handR = v(3, 0, -3.6),
    footL = v(-1.6, 0, 2.6),
    footR = v(1.6, 0, 2.6),
    gripL = deg(0, 10, 0),
    gripR = deg(5, -4, 0),
    elbowL = v(-0.3, 0.2, 1),
    elbowR = v(0.3, 0.2, 1),
    kneeL = FRONT,
    kneeR = FRONT,
    shield = NONE,
} :: Pose)

-- Before the fight: kneeling like the knight he was, head bowed, the spear planted.
LionRig.kneel = table.freeze({
    hips = v(0, -3.2, 0.6),
    spine = deg(-8, 0, 0),
    chest = deg(-6, 0, 0),
    head = deg(-30, 0, 0),
    tail = deg(60, 0, 0),
    jaw = 0,
    handL = v(-2.3, 5, -1.9),
    handR = v(3.4, 4.6, -1.6),
    footL = v(-1.5, 0, -2.4),
    footR = v(1.5, 0, 3.4),
    gripL = deg(0, 0, 0),
    gripR = deg(90, 0, 0),
    elbowL = v(-0.6, 0, 1),
    elbowR = v(0.6, 0, 1),
    kneeL = v(0, 0.4, -1),
    kneeR = v(0, -1, -0.4),
    shield = NONE,
} :: Pose)

-- Felled: slumped on his knees, head hung, one paw on the floor, the spear's point down.
LionRig.slumped = table.freeze(LionRig.with(LionRig.kneel, {
    hips = v(0, -3.6, 0.8),
    spine = deg(-20, 0, 0),
    chest = deg(-16, 0, 4),
    head = deg(-50, 8, 10),
    jaw = 0.15,
    handL = v(-2.6, 0, -2.6),
    handR = v(3.5, 1.6, -2.4),
    gripR = deg(-60, 0, 0),
}))

-- Phase 2: on two legs, hunched and leaning, the spear low and the shield up.
LionRig.upright = table.freeze({
    hips = v(0, -0.9, 0.2),
    spine = deg(-6, 0, 0),
    chest = deg(-14, 0, 4),
    head = deg(8, -6, -8),
    tail = deg(25, 0, 0),
    jaw = 0.12,
    handL = v(-3, 4.8, -2.4),
    handR = v(3.4, 3.2, -2.6),
    footL = v(-1.7, 0, -0.9),
    footR = v(1.7, 0, 1),
    gripL = deg(0, 0, 0),
    gripR = deg(-12, 0, 0),
    elbowL = v(-0.5, -0.2, 1),
    elbowR = v(0.5, -0.2, 1),
    kneeL = FRONT,
    kneeR = FRONT,
    shield = NONE,
} :: Pose)

-- Waking: the head comes up and he roars before he drops to all fours.
LionRig.roarKneeling = table.freeze(LionRig.with(LionRig.kneel, {
    spine = deg(10, 0, 0),
    chest = deg(8, 0, 0),
    head = deg(28, 0, 0),
    jaw = 1,
    handL = v(-3.6, 3.4, -0.8),
    elbowL = v(-1, 0, 0.6),
}))

-- The phase change: upright, arms flung wide, head thrown back.
LionRig.rage = table.freeze(LionRig.with(LionRig.upright, {
    hips = v(0, -0.4, 0.4),
    spine = deg(6, 0, 0),
    chest = deg(12, 0, 0),
    head = deg(38, 0, 0),
    jaw = 1,
    handL = v(-6, 7, 0.4),
    handR = v(6, 7, 0.4),
    elbowL = v(-0.4, -1, 0.4),
    elbowR = v(0.4, -1, 0.4),
    gripR = deg(40, -30, 0),
}))

-- The plea: he goes still, head bowed and turned away, arms hanging, the spear drooping.
LionRig.plea = table.freeze(LionRig.with(LionRig.upright, {
    hips = v(0, -1.6, 0.4),
    spine = deg(-10, 0, 0),
    chest = deg(-18, 8, 10),
    head = deg(-28, 22, 16),
    jaw = 0.25,
    handL = v(-3.4, 2.2, -0.6),
    handR = v(3.5, 2.2, -1.2),
    gripR = deg(-55, 0, 0),
}))

-- How far along the mace's shaft the left hand holds it, from the right hand's grip
-- (the leather wrap runs from 1.9 to 3.5 studs in front of it).
LionRig.MaceLeftHand = 2.2

-- Both hands on the mace: the left hand on the shaft, in front of the right.
function LionRig.twoHanded(pose: Pose): Pose
    local along = rotation(pose.gripR):VectorToWorldSpace(v(0, 0, -1))
    return LionRig.with(pose, { handL = pose.handR + along * LionRig.MaceLeftHand, gripL = pose.gripR })
end

-- The intro --------------------------------------------------------------------------

-- Kneeling with his back to you, he turns his head to look over his right shoulder.
LionRig.kneelLook = table.freeze(LionRig.with(LionRig.kneel, {
    chest = deg(-4, -14, 0),
    head = deg(-6, -52, -6),
}))

-- Standing to face you, tall and still, the spear upright at his side.
LionRig.standing = table.freeze(LionRig.with(LionRig.upright, {
    hips = v(0, -0.5, 0.1),
    spine = deg(-3, 0, 0),
    chest = deg(-6, 0, 0),
    head = deg(-4, 0, 0),
    jaw = 0,
    handL = v(-3.3, 4.6, -1.2),
    handR = v(3.6, 4.4, -1.4),
    gripR = deg(86, 0, 0),
    footL = v(-1.7, 0, -0.5),
    footR = v(1.7, 0, 0.6),
}))

-- The phase change --------------------------------------------------------------------

-- Beaten down to one knee, a fist on the floor, head hanging, heaving for breath.
LionRig.exhausted = table.freeze(LionRig.with(LionRig.kneel, {
    hips = v(0, -3.5, 0.9),
    spine = deg(-26, 0, 0),
    chest = deg(-14, 0, 6),
    head = deg(-38, 6, 8),
    jaw = 0.3,
    handL = v(-2.8, 0, -2.8),
    handR = v(3.4, 2.4, -2.6),
    gripR = deg(80, 0, 0),
}))

-- How fast he gasps for breath on his knee (radians a second of the heave: each gasp
-- peaks a quarter of the way into it).
LionRig.GaspRate = 3.4

-- Still on one knee, he throws his head back and bellows, chest heaving up.
LionRig.bellow = table.freeze(LionRig.with(LionRig.exhausted, {
    hips = v(0, -3.1, 0.9),
    spine = deg(-10, 0, 0),
    chest = deg(10, 0, 0),
    head = deg(24, 0, 0),
    jaw = 1,
}))

-- Rising slowly, arms hanging, head still down, as the flames take him.
LionRig.rising = table.freeze(LionRig.with(LionRig.upright, {
    hips = v(0, -1.4, 0.3),
    spine = deg(-12, 0, 0),
    chest = deg(-10, 0, 0),
    head = deg(-24, 0, 0),
    jaw = 0.1,
    handL = v(-3.5, 3.4, -1),
    handR = v(3.6, 3.4, -1.6),
    gripR = deg(80, 0, 0),
}))

-- Upright, head level, glaring: the eyes narrow (the brows come down on their own).
LionRig.glare = table.freeze(LionRig.twoHanded(LionRig.with(LionRig.upright, {
    hips = v(0, -0.7, 0.2),
    spine = deg(-8, 0, 0),
    chest = deg(-12, -16, 0),
    head = deg(8, 16, 0),
    jaw = 0.08,
    handR = v(1.6, 4.8, -2.4),
    gripR = deg(-30, 16, 0),
})))

-- The scream: head thrown back, arms flung wide, the mace in his right hand.
LionRig.scream = table.freeze(LionRig.with(LionRig.rage, {
    gripR = deg(30, -60, 0),
}))

-- The end ---------------------------------------------------------------------------

-- Yielded: kneeling, head bowed low for the blow, the mace's head resting on the floor.
LionRig.yielded = table.freeze(LionRig.with(LionRig.kneel, {
    hips = v(0, -3.4, 0.8),
    spine = deg(-14, 0, 0),
    chest = deg(-12, 0, 0),
    head = deg(-52, 0, 0),
    jaw = 0.05,
    handR = v(3.4, 1.8, -2.2),
    gripR = deg(-70, 0, 0),
}))

-- After the blow: the body sags forward.
LionRig.beheaded = table.freeze(LionRig.with(LionRig.yielded, {
    hips = v(0, -3.8, 0.9),
    spine = deg(-30, 0, 0),
    chest = deg(-18, 0, 6),
    handL = v(-2.6, 1.6, -2.4),
}))

-- The Warden's chains drag him down: arms straining up, head thrown back.
LionRig.dragged = table.freeze(LionRig.with(LionRig.kneel, {
    hips = v(0, -3.4, 0.6),
    spine = deg(4, 0, 0),
    chest = deg(10, 0, 0),
    head = deg(30, 0, 0),
    jaw = 0.8,
    handL = v(-3.8, 11, -1.4),
    handR = v(3.8, 11, -1.4),
    gripR = deg(0, 0, 0),
    elbowL = v(-1, 0, 0.4),
    elbowR = v(1, 0, 0.4),
}))

-- Phase 2 with the mace ----------------------------------------------------------------

-- Prowling on two feet, the mace held low across him in both hands.
LionRig.maceStance = table.freeze(LionRig.twoHanded(LionRig.with(LionRig.upright, {
    hips = v(0, -1.2, 0.3),
    spine = deg(-8, 0, 0),
    chest = deg(-14, -12, 0),
    head = deg(10, 12, -4),
    handR = v(1.6, 4.8, -2.6),
    gripR = deg(-30, 16, 0),
})))

-- One move's poses: the tell (wind-up) and the hit, by phase.
export type MovePoses = { tell: Pose, strike: Pose, recover: Pose? }

local function quadMoves(): { [string]: MovePoses }
    local p = LionRig.prowl
    return {
        Jab = {
            tell = LionRig.with(p, {
                hips = v(0, -0.6, 2.2),
                spine = deg(-46, 0, 0),
                chest = deg(0, 0, 0),
                head = deg(42, 0, 0),
                jaw = 0.35,
                handL = v(-3.2, 2.2, -3.6),
                handR = v(3.2, 5.6, 0.6),
                gripR = deg(-4, -6, 0),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1, 0.4),
                spine = deg(-50, 0, 0),
                chest = deg(-4, 0, 0),
                head = deg(44, 0, 0),
                jaw = 0.5,
                handL = v(-3, 0.8, -3.8),
                handR = v(2.6, 5.2, -8),
                gripR = deg(-3, 0, 0),
            }),
        },
        ChargedJab = {
            tell = LionRig.with(p, {
                hips = v(0, -0.4, 2.4),
                spine = deg(-40, 0, 0),
                chest = deg(-4, 18, 0),
                head = deg(34, -10, 0),
                jaw = 0.6,
                handL = v(-4.2, 3.6, -3.4),
                elbowL = v(-1, 0, 0.6),
                handR = v(3.6, 6.4, 2.4),
                gripR = deg(8, -10, 0),
            }),
            strike = LionRig.with(p, {
                hips = v(0, 0, -1),
                spine = deg(-30, 0, 0),
                chest = deg(-8, -14, 0),
                head = deg(26, 0, 0),
                jaw = 0.8,
                handL = v(-3.6, 2.6, -4.8),
                elbowL = v(-1, 0, 0.6),
                handR = v(2.2, 6.6, -9.5),
                gripR = deg(-2, 0, 0),
            }),
        },
        Charge = {
            -- Pawing the floor (the right paw scrapes; see LionRig.paw) with the head down.
            tell = LionRig.with(p, {
                hips = v(0, -1.8, 2.2),
                spine = deg(-72, 0, 0),
                head = deg(40, 0, 0),
                jaw = 0.4,
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1.7, 1.6),
                chest = deg(-10, 0, 0),
                head = deg(36, 0, 0),
                jaw = 0.7,
            }),
            recover = LionRig.with(p, {
                hips = v(0, -1, 2.6),
                spine = deg(-55, 0, 0),
                head = deg(46, 0, 0),
                jaw = 0.3,
                handL = v(-3, 0, -5),
                handR = v(3, 0, -5),
            }),
        },
        Throw = {
            tell = LionRig.with(p, {
                hips = v(0, 0.4, 1.2),
                spine = deg(-18, 0, 0),
                chest = deg(-4, 20, 0),
                head = deg(10, -12, 0),
                jaw = 0.5,
                handL = v(-2.8, 7.8, -5.5),
                handR = v(3.6, 9.4, 2.6),
                gripR = deg(18, -8, 0),
                footL = v(-2, 0, 1.4),
                footR = v(2, 0, 3),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -0.6, -0.4),
                spine = deg(-45, 0, 0),
                chest = deg(-6, -16, 0),
                head = deg(40, 0, 0),
                jaw = 0.7,
                handL = v(-3, 0.8, -3.8),
                handR = v(2.6, 5.5, -7.5),
                gripR = deg(-10, 0, 0),
            }),
        },
        Bash = {
            tell = LionRig.with(p, {
                hips = v(0, -1.2, 1.9),
                spine = deg(-60, 0, 0),
                chest = deg(-4, 26, 0),
                jaw = 0.4,
                handL = v(-3.6, 2.5, -1),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1.2, 1),
                spine = deg(-58, 0, 0),
                chest = deg(-6, -28, 0),
                jaw = 0.6,
                handL = v(-1.2, 4.2, -6.5),
                handR = v(3, 1.2, -4.2),
                elbowL = v(-1, 0, 0.3),
                shield = FRONT,
            }),
        },
    }
end

local function uprightMoves(): { [string]: MovePoses }
    local p = LionRig.upright
    return {
        Jab = {
            tell = LionRig.with(p, {
                hips = v(0, -1.6, 0.8),
                spine = deg(-10, 0, 0),
                chest = deg(-6, 20, 0),
                handL = v(-2.6, 5.4, -2.6),
                handR = v(3.4, 6, 1.6),
                gripR = deg(0, -6, 0),
                footL = v(-1.7, 0, -1.8),
                footR = v(1.7, 0, 1.8),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1.8, -0.6),
                spine = deg(-16, 0, 0),
                chest = deg(-8, -18, 0),
                handR = v(2.4, 6.2, -8.4),
                gripR = deg(0, 0, 0),
                footL = v(-1.7, 0, -1.8),
                footR = v(1.7, 0, 1.8),
            }),
        },
        ChargedJab = {
            tell = LionRig.with(p, {
                hips = v(0, -2.6, 1.4),
                spine = deg(-12, 0, 0),
                chest = deg(-4, 34, 0),
                jaw = 0.5,
                handL = v(-2.6, 5.6, -2.8),
                handR = v(3.8, 7, 3),
                gripR = deg(6, -10, 0),
                footL = v(-1.8, 0, -2.2),
                footR = v(1.8, 0, 2.4),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -2.2, -1.6),
                spine = deg(-24, 0, 0),
                chest = deg(-8, -26, 0),
                jaw = 0.8,
                handR = v(1.8, 6.4, -10),
                gripR = deg(0, 0, 0),
                footL = v(-1.8, 0, -2.4),
                footR = v(1.8, 0, 2.2),
            }),
        },
        Charge = {
            tell = LionRig.with(p, {
                hips = v(0, -1.8, 0.4),
                spine = deg(-20, 0, 0),
                head = deg(-4, 0, 0),
                jaw = 0.4,
                handL = v(-1.4, 6, -3.6),
                elbowL = v(-1, 0, 0.2),
                shield = FRONT,
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1.6, -0.4),
                spine = deg(-26, 0, 0),
                head = deg(-2, 0, 0),
                jaw = 0.7,
                handL = v(-1.2, 6.2, -4.2),
                elbowL = v(-1, 0, 0.2),
                shield = FRONT,
            }),
        },
        Throw = {
            tell = LionRig.with(p, {
                hips = v(0, -1.2, 0.6),
                spine = deg(-2, 0, 0),
                chest = deg(4, 30, 0),
                handL = v(-2.2, 8.4, -5.2),
                handR = v(3.8, 10, 3),
                gripR = deg(16, -8, 0),
                footL = v(-1.8, 0, -1.6),
                footR = v(1.8, 0, 2),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1.6, -0.8),
                spine = deg(-20, 0, 0),
                chest = deg(-6, -24, 0),
                handL = v(-3, 4, -1.4),
                handR = v(2.4, 7, -6.5),
                gripR = deg(-8, 0, 0),
                footL = v(-1.8, 0, -1.8),
                footR = v(1.8, 0, 2),
            }),
        },
        Bash = {
            tell = LionRig.with(p, {
                chest = deg(-10, 30, 0),
                handL = v(-3.6, 5, 0.5),
            }),
            strike = LionRig.with(p, {
                hips = v(0, -1.2, -0.6),
                chest = deg(-12, -30, 0),
                handL = v(-0.6, 6.4, -6),
                elbowL = v(-1, 0, 0.3),
                shield = FRONT,
            }),
        },
    }
end

-- The mace's moves (phase 2), every pose with both hands on it.
local function maceMoves(): { [string]: MovePoses }
    local p = LionRig.maceStance
    local function m(c: PoseChanges): Pose
        return LionRig.twoHanded(LionRig.with(p, c))
    end
    -- Swung out to his right, the left hand lets go and flies out for balance.
    local function one(c: PoseChanges): Pose
        return LionRig.with(p, c)
    end
    local smashed = m({
        hips = v(0, -2.6, -0.8),
        spine = deg(-30, 0, 0),
        chest = deg(-18, 0, 0),
        head = deg(22, 0, 0),
        jaw = 0.8,
        handR = v(0.8, 4, -5),
        gripR = deg(-48, 0, 0),
        footL = v(-1.8, 0, -2.2),
        footR = v(1.8, 0, 2),
    })
    return {
        -- The sweep: wound back to his right, then a wide swing right to left.
        Sweep = {
            tell = one({
                hips = v(0, -1.8, 0.6),
                chest = deg(-8, -36, 0),
                handR = v(3.4, 6.6, 0.4),
                gripR = deg(18, -110, 0),
                handL = v(-3.2, 6, -2.8),
                footL = v(-1.8, 0, -1.6),
                footR = v(1.8, 0, 1.8),
            }),
            strike = m({
                hips = v(0, -2, -0.6),
                chest = deg(-12, 38, 0),
                handR = v(-0.6, 5.8, -4),
                gripR = deg(-6, 80, 0),
                footL = v(-1.8, 0, -2),
                footR = v(1.8, 0, 1.8),
            }),
        },
        -- The backhand: straight back the other way, left to right.
        Backhand = {
            tell = m({
                hips = v(0, -1.8, 0.4),
                chest = deg(-8, 34, 0),
                handR = v(0, 6.4, -2.4),
                gripR = deg(16, 110, 0),
            }),
            strike = one({
                hips = v(0, -2, -0.6),
                chest = deg(-12, -36, 0),
                handR = v(3.6, 5.8, -3.4),
                gripR = deg(-6, -80, 0),
                handL = v(-3.4, 6.2, -2.6),
                footL = v(-1.8, 0, -2),
                footR = v(1.8, 0, 1.8),
            }),
        },
        -- The smash: raised high over his head, then brought down in front.
        Smash = {
            tell = m({
                hips = v(0, -0.6, 0.6),
                spine = deg(6, 0, 0),
                chest = deg(10, 0, 0),
                head = deg(16, 0, 0),
                jaw = 0.5,
                handR = v(0.8, 11, 0),
                gripR = deg(125, 0, 0),
            }),
            strike = smashed,
        },
        -- The whirlwind: wound to his right, then spinning with the mace held out
        -- (BossAnimator turns him round and round).
        Whirlwind = {
            tell = one({
                hips = v(0, -1.8, 0.6),
                chest = deg(-6, -40, 0),
                handR = v(3.8, 6.2, 0.6),
                gripR = deg(0, -105, 0),
                handL = v(-4.4, 7.2, -1),
            }),
            strike = one({
                hips = v(0, -1.6, 0),
                chest = deg(-8, 0, 0),
                head = deg(4, 0, 0),
                jaw = 0.6,
                handR = v(4.2, 6.6, -1.6),
                gripR = deg(4, -88, 0),
                handL = v(-5.2, 7.8, 0),
                footL = v(-2, 0, -0.6),
                footR = v(2, 0, 0.6),
            }),
        },
        -- The leap: a deep crouch with the mace up, a flight with it overhead (the
        -- animator lifts him), and the slam where he lands.
        LeapSlam = {
            tell = m({
                hips = v(0, -3, 0.8),
                spine = deg(-22, 0, 0),
                head = deg(24, 0, 0),
                jaw = 0.4,
                handR = v(1.4, 8.6, 0.2),
                gripR = deg(100, 0, 0),
                footL = v(-1.9, 0, -1.4),
                footR = v(1.9, 0, 1.6),
            }),
            strike = m({
                hips = v(0, -0.4, 0.4),
                spine = deg(8, 0, 0),
                chest = deg(10, 0, 0),
                head = deg(10, 0, 0),
                jaw = 0.7,
                handR = v(0.8, 11.4, 0.4),
                gripR = deg(130, 0, 0),
                footL = v(-1.6, 2.6, -0.6),
                footR = v(1.6, 2.2, 1.4),
                kneeL = v(0, 0.3, -1),
                kneeR = v(0, 0.3, -1),
            }),
            recover = smashed,
        },
        -- The ember rain: the mace held high as he roars, then driven into the floor.
        EmberRain = {
            tell = m({
                hips = v(0, -0.6, 0.4),
                spine = deg(6, 0, 0),
                chest = deg(12, 0, 0),
                head = deg(34, 0, 0),
                jaw = 1,
                handR = v(1.2, 11.2, -1.2),
                gripR = deg(88, 0, 0),
            }),
            strike = smashed,
        },
    }
end

LionRig.moves = table.freeze({
    [1] = table.freeze(quadMoves()),
    [2] = table.freeze(uprightMoves()),
    -- Phase 2 once the spear has become the mace.
    [3] = table.freeze(maceMoves()),
})

-- Gaits ------------------------------------------------------------------------------

export type Gait = {
    -- Studs covered in one full cycle of the legs, at walking and at full speed.
    strideSlow: number,
    strideFast: number,
    -- Share of the cycle each limb spends on the ground.
    duty: number,
    -- When in the cycle each limb starts its step (0 to 1).
    offsets: { handL: number, handR: number, footL: number, footR: number },
    -- How high a paw or foot lifts mid-step.
    lift: number,
    -- Which limbs walk (the arms only on all fours).
    arms: boolean,
}

-- On all fours: the hind paws push together, then the front paws land, a lion's run.
LionRig.quadGait = table.freeze({
    strideSlow = 7,
    strideFast = 12,
    duty = 0.45,
    offsets = { footL = 0, footR = 0.1, handL = 0.6, handR = 0.5 },
    lift = 1.4,
    arms = true,
} :: Gait)

-- Upright: two heavy feet.
LionRig.bipedGait = table.freeze({
    strideSlow = 6,
    strideFast = 10,
    duty = 0.6,
    offsets = { footL = 0, footR = 0.5, handL = 0.5, handR = 0 },
    lift = 1,
    arms = false,
} :: Gait)

-- Studs a cycle at this speed (studs a second).
function LionRig.stride(gait: Gait, speed: number): number
    local t = math.clamp((speed - 12) / 24, 0, 1)
    return gait.strideSlow + (gait.strideFast - gait.strideSlow) * t
end

-- Where one paw is in its step, `t` (0 to 1) through the cycle: an offset from its
-- resting spot (body space), with `travel` the distance the body moves in one cycle.
function LionRig.step(gait: Gait, t: number, travel: Vector3): Vector3
    local duty = gait.duty
    local reach = travel * duty
    if t < duty then
        -- On the ground: it stays put while the body passes over it.
        local s = t / duty
        return reach * (0.5 - s)
    end
    local s = (t - duty) / (1 - duty)
    local length = math.min(travel.Magnitude / math.max(gait.strideSlow, 1), 1)
    return reach * (s - 0.5) + Vector3.new(0, gait.lift * length * math.sin(math.pi * s), 0)
end

-- The right paw pawing the floor before a charge: dragged back hard, lifted forward.
function LionRig.paw(t: number): Vector3
    local s = (t * 2.5) % 1
    if s < 0.55 then
        local k = s / 0.55
        return Vector3.new(0, 0, -1 + 2.4 * k)
    end
    local k = (s - 0.55) / 0.45
    return Vector3.new(0, 1.3 * math.sin(math.pi * k), 1.4 - 2.4 * k)
end

-- Solving ----------------------------------------------------------------------------

-- The smallest turn that points `from` along `to`.
local function between(from: Vector3, to: Vector3): CFrame
    local a = from.Unit
    local b = to.Unit
    local axis = a:Cross(b)
    local s = axis.Magnitude
    local c = a:Dot(b)
    if s < 1e-6 then
        if c > 0 then
            return CFrame.identity
        end
        local other = if math.abs(a.X) < 0.9 then Vector3.xAxis else Vector3.yAxis
        return CFrame.fromAxisAngle(a:Cross(other).Unit, math.pi)
    end
    return CFrame.fromAxisAngle(axis / s, math.atan2(s, c))
end

-- A frame with Y along `along` and the bend (`toward`) in its YZ plane.
local function frame(along: Vector3, toward: Vector3): CFrame
    local a = along.Unit
    local n = a:Cross(toward)
    if n.Magnitude < 1e-4 then
        n = a:Cross(if math.abs(a.X) < 0.9 then Vector3.xAxis else Vector3.zAxis)
    end
    n = n.Unit
    return CFrame.fromMatrix(Vector3.zero, n, a, n:Cross(a))
end

export type Solved = {
    -- Each joint's Transform, by joint name.
    transforms: { [string]: CFrame },
    -- Where each joint ended up (body space), for checks.
    positions: { [string]: Vector3 },
}

local LIMBS = {
    { upper = "UpperArmL", lower = "ForearmL", tip = "HandL", target = "handL", grip = "gripL", pole = "elbowL" },
    { upper = "UpperArmR", lower = "ForearmR", tip = "HandR", target = "handR", grip = "gripR", pole = "elbowR" },
    { upper = "ThighL", lower = "ShinL", tip = "FootL", target = "footL", grip = "", pole = "kneeL" },
    { upper = "ThighR", lower = "ShinR", tip = "FootR", target = "footR", grip = "", pole = "kneeR" },
}
-- The bend each limb has in the rest pose (arms hang with elbows back, legs with knees forward).
local REST_POLE: { [string]: Vector3 } = {
    UpperArmL = BACK,
    UpperArmR = BACK,
    ThighL = FRONT,
    ThighR = FRONT,
}

-- Turns `pose` into joint Transforms for this skeleton. `extra` adds turns on top
-- (twitches, trembling), by joint name.
function LionRig.solve(skeleton: Skeleton, pose: Pose, extra: { [string]: CFrame }?): Solved
    local rest = skeleton.rest
    local placed: { [string]: CFrame? } = {}
    local transforms: { [string]: CFrame } = {}
    local positions: { [string]: Vector3 } = {}

    local function parentFrame(name: string): CFrame
        local parent = skeleton.parentOf[name]
        return if parent ~= nil then placed[parent] or CFrame.identity else CFrame.identity
    end
    local function place(name: string, transform: CFrame)
        local p = rest[name]
        if p == nil then
            return
        end
        local more = if extra ~= nil then extra[name] else nil
        local t = if more ~= nil then transform * more else transform
        local g = parentFrame(name)
        positions[name] = g * p
        placed[name] = g * CFrame.new(p) * t * CFrame.new(-p)
        transforms[name] = t
    end

    place("Pelvis", CFrame.new(pose.hips) * rotation(pose.spine))
    place("Torso", rotation(pose.chest))
    place("Head", rotation(pose.head))
    place("Jaw", CFrame.Angles(-pose.jaw * rad(40), 0, 0))
    place("Tail", rotation(pose.tail))

    local up = Vector3.new(0, skeleton.floor, 0)
    for _, limb in LIMBS do
        local pu, pl, pt = rest[limb.upper], rest[limb.lower], rest[limb.tip]
        if pu == nil or pl == nil or pt == nil then
            continue
        end
        local isArm = limb.grip ~= ""
        local targetGround: Vector3 = (pose :: any)[limb.target]
        local drop = if isArm then skeleton.pawDrop else skeleton.footDrop
        local target = targetGround + up + Vector3.new(0, drop, 0)
        local g = parentFrame(limb.upper)
        local shoulder = g * pu
        local turn = g.Rotation
        local e0 = pl - pu
        local f0 = pt - pl
        local l1, l2 = e0.Magnitude, f0.Magnitude
        local h = turn:VectorToObjectSpace(target - shoulder)
        local hu = if h.Magnitude > 1e-4 then h.Unit else Vector3.new(0, -1, 0)
        local d = math.clamp(h.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.02)
        local pole = turn:VectorToObjectSpace((pose :: any)[limb.pole])
        local side = pole - hu * pole:Dot(hu)
        if side.Magnitude < 1e-4 then
            side = REST_POLE[limb.upper]
        end
        side = side.Unit
        local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
        local height = math.sqrt(math.max(l1 * l1 - a * a, 0))
        local elbow = hu * a + side * height
        local wrist = hu * d
        local upper = frame(elbow, side) * frame(e0, REST_POLE[limb.upper]):Inverse()
        place(limb.upper, upper)
        local lower = between(f0, upper:VectorToObjectSpace(wrist - elbow))
        -- Turn the forearm about its own length so the shield faces where asked.
        if isArm and limb.upper == "UpperArmL" and pose.shield.Magnitude > 0.1 then
            local whole = turn * upper * lower
            local axis = whole:VectorToWorldSpace(f0.Unit)
            local out = whole:VectorToWorldSpace(Vector3.new(-1, 0, 0))
            local want = pose.shield.Unit
            local o = out - axis * out:Dot(axis)
            local w = want - axis * want:Dot(axis)
            if o.Magnitude > 1e-3 and w.Magnitude > 1e-3 then
                local angle = math.atan2(o:Cross(w):Dot(axis), o:Dot(w))
                lower = lower * CFrame.fromAxisAngle(f0.Unit, angle)
            end
        end
        place(limb.lower, lower)
        -- The paw or foot keeps the turn asked for, whatever the arm or leg did.
        local held = placed[limb.lower]
        if held ~= nil then
            local facing = if isArm then rotation((pose :: any)[limb.grip]) else CFrame.identity
            place(limb.tip, held.Rotation:Inverse() * facing)
        end
    end
    return { transforms = transforms, positions = positions }
end

return LionRig
