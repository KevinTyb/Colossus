--!strict

--[[
    A stand-in for the Warden (M4) while his art isn't in the place (WardenBody uses it
    then): a gaunt giant of dark blocks about 24 studs tall, with a magenta core and eyes.

    He is posed from a few joints, each turned from its parent. His front is -Z and his
    base is the ground under his hips.
]]

local WardenBlocks = {}

local STONE = Color3.fromHex("#1A151B")
local ROT = Color3.fromHex("#2A1F27")
local IRON = Color3.fromHex("#3B3437")
local MAGENTA = Color3.fromHex("#E8345F")
local EYE = Color3.fromHex("#FF6F92")

type JointName =
    "Hips"
    | "Torso"
    | "Head"
    | "ShoulderL"
    | "ElbowL"
    | "ShoulderR"
    | "ElbowR"
    | "HipL"
    | "KneeL"
    | "HipR"
    | "KneeR"

-- Turns in degrees about X (positive swings a limb forward, or tips the body back).
export type Pose = { height: number, turns: { [string]: number } }

type JointSpec = { name: JointName, parent: JointName?, at: Vector3 }

-- Parents first.
local JOINTS: { JointSpec } = {
    { name = "Hips", parent = nil, at = Vector3.zero },
    { name = "Torso", parent = "Hips", at = Vector3.new(0, 1, 0) },
    { name = "Head", parent = "Torso", at = Vector3.new(0, 8.2, -0.5) },
    { name = "ShoulderL", parent = "Torso", at = Vector3.new(-4.6, 7, 0) },
    { name = "ElbowL", parent = "ShoulderL", at = Vector3.new(0, -6, 0) },
    { name = "ShoulderR", parent = "Torso", at = Vector3.new(4.6, 7, 0) },
    { name = "ElbowR", parent = "ShoulderR", at = Vector3.new(0, -6, 0) },
    { name = "HipL", parent = "Hips", at = Vector3.new(-2, 0, 0) },
    { name = "KneeL", parent = "HipL", at = Vector3.new(0, -5.6, 0) },
    { name = "HipR", parent = "Hips", at = Vector3.new(2, 0, 0) },
    { name = "KneeR", parent = "HipR", at = Vector3.new(0, -5.6, 0) },
}

type PieceSpec = { joint: JointName, size: Vector3, at: CFrame, color: Color3, glow: boolean }

local function piece(joint: JointName, size: Vector3, at: CFrame, color: Color3, glow: boolean?): PieceSpec
    return { joint = joint, size = size, at = at, color = color, glow = glow == true }
end

local PIECES: { PieceSpec } = {
    piece("Hips", Vector3.new(5.2, 2.6, 3.2), CFrame.new(0, 0, 0), IRON),
    piece("Torso", Vector3.new(4.6, 4, 3), CFrame.new(0, 1.8, 0), ROT),
    piece("Torso", Vector3.new(8.4, 5.4, 4.4), CFrame.new(0, 5.4, 0), STONE),
    piece("Torso", Vector3.new(3.6, 2.4, 4.8), CFrame.new(-4.8, 7.6, 0) * CFrame.Angles(0, 0, 0.35), IRON),
    piece("Torso", Vector3.new(3.6, 2.4, 4.8), CFrame.new(4.8, 7.6, 0) * CFrame.Angles(0, 0, -0.35), IRON),
    -- His core, behind a split in the chest.
    piece("Torso", Vector3.new(0.7, 3.4, 0.4), CFrame.new(0, 5.4, -2.15) * CFrame.Angles(0, 0, 0.3), MAGENTA, true),
    -- What's left of a cloak.
    piece("Torso", Vector3.new(3, 9, 0.4), CFrame.new(-2.4, 3.4, 2.7) * CFrame.Angles(0.14, 0, 0.05), ROT),
    piece("Torso", Vector3.new(3.2, 7.4, 0.4), CFrame.new(1.8, 4.2, 2.8) * CFrame.Angles(0.18, 0, -0.06), ROT),
    piece("Head", Vector3.new(2.5, 3.2, 2.8), CFrame.new(0, 1.6, 0), STONE),
    -- A broken crown of horns.
    piece("Head", Vector3.new(0.7, 3, 0.8), CFrame.new(-1.2, 3.8, 0.3) * CFrame.Angles(0.2, 0, 0.35), IRON),
    piece("Head", Vector3.new(0.7, 1.7, 0.8), CFrame.new(1.2, 3.2, 0.3) * CFrame.Angles(0.2, 0, -0.35), IRON),
    piece("Head", Vector3.new(0.75, 0.16, 0.1), CFrame.new(-0.62, 1.7, -1.42) * CFrame.Angles(0, 0, -0.22), EYE, true),
    piece("Head", Vector3.new(0.75, 0.16, 0.1), CFrame.new(0.62, 1.7, -1.42) * CFrame.Angles(0, 0, 0.22), EYE, true),
    piece("ShoulderL", Vector3.new(2, 6, 2), CFrame.new(0, -3, 0), ROT),
    piece("ElbowL", Vector3.new(2.5, 5.4, 2.5), CFrame.new(0, -2.7, 0), STONE),
    piece("ElbowL", Vector3.new(2.2, 2, 2.4), CFrame.new(0, -6, 0), ROT),
    piece("ShoulderR", Vector3.new(2, 6, 2), CFrame.new(0, -3, 0), ROT),
    piece("ElbowR", Vector3.new(2.5, 5.4, 2.5), CFrame.new(0, -2.7, 0), STONE),
    piece("ElbowR", Vector3.new(2.2, 2, 2.4), CFrame.new(0, -6, 0), ROT),
    piece("HipL", Vector3.new(2.8, 6, 2.8), CFrame.new(0, -2.8, 0), STONE),
    piece("KneeL", Vector3.new(2.5, 5.4, 2.5), CFrame.new(0, -2.7, 0), IRON),
    piece("KneeL", Vector3.new(2.8, 1, 4.4), CFrame.new(0, -5.4, -0.7), STONE),
    piece("HipR", Vector3.new(2.8, 6, 2.8), CFrame.new(0, -2.8, 0), STONE),
    piece("KneeR", Vector3.new(2.5, 5.4, 2.5), CFrame.new(0, -2.7, 0), IRON),
    piece("KneeR", Vector3.new(2.8, 1, 4.4), CFrame.new(0, -5.4, -0.7), STONE),
}
local EYE_INDEXES = { 12, 13 }
local CORE_INDEX = 6

-- On his right knee, his right fist in the ground, his head bowed.
WardenBlocks.Kneel = {
    height = 6.85,
    turns = {
        Torso = -42,
        Head = -20,
        ShoulderR = 42,
        ElbowR = 0,
        ShoulderL = 70,
        ElbowL = 34,
        HipL = 80,
        KneeL = -80,
        HipR = 0,
        KneeR = -90,
    },
} :: Pose

-- The same, with his head lifted to look at you.
WardenBlocks.Look = {
    height = 6.85,
    turns = {
        Torso = -36,
        Head = 28,
        ShoulderR = 37,
        ElbowR = 0,
        ShoulderL = 64,
        ElbowL = 34,
        HipL = 80,
        KneeL = -80,
        HipR = 0,
        KneeR = -90,
    },
} :: Pose

WardenBlocks.Stand = {
    height = 11.4,
    turns = {
        Torso = -9,
        Head = 3,
        ShoulderR = 14,
        ElbowR = 16,
        ShoulderL = 10,
        ElbowL = 20,
        HipL = 8,
        KneeL = -8,
        HipR = -4,
        KneeR = 0,
    },
} :: Pose

export type Body = {
    model: Model,
    parts: { BasePart },
    core: BasePart,
    eyes: { BasePart },
    coreLight: PointLight,
    eyeLight: PointLight,
    -- Where the point between his eyes is now.
    face: Vector3,
}

function WardenBlocks.build(parent: Instance): Body
    local model = Instance.new("Model")
    model.Name = "WardenStandIn"
    local parts: { BasePart } = {}
    for _, spec in PIECES do
        local part = Instance.new("Part")
        part.Name = `Warden_{spec.joint}`
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Size = spec.size
        part.Color = spec.color
        part.Material = if spec.glow then Enum.Material.Neon else Enum.Material.Slate
        part.CastShadow = not spec.glow
        part.TopSurface = Enum.SurfaceType.Smooth
        part.BottomSurface = Enum.SurfaceType.Smooth
        part.Parent = model
        table.insert(parts, part)
    end
    local function light(on: BasePart, range: number): PointLight
        local made = Instance.new("PointLight")
        made.Color = MAGENTA
        made.Range = range
        made.Brightness = 0
        made.Shadows = false
        made.Parent = on
        return made
    end
    local core = parts[CORE_INDEX]
    local eyes: { BasePart } = {}
    for _, index in EYE_INDEXES do
        parts[index].Transparency = 1
        table.insert(eyes, parts[index])
    end
    model.Parent = parent
    return {
        model = model,
        parts = parts,
        core = core,
        eyes = eyes,
        coreLight = light(core, 30),
        eyeLight = light(eyes[1], 16),
        face = Vector3.zero,
    }
end

-- Puts him at `ground` (front -Z), between pose `a` and pose `b` by `k` (0 to 1).
function WardenBlocks.pose(body: Body, ground: CFrame, a: Pose, b: Pose, k: number)
    local frames: { [string]: CFrame } = {}
    local height = a.height + (b.height - a.height) * k
    for _, joint in JOINTS do
        local from: number? = (a.turns :: { [string]: number? })[joint.name]
        local to: number? = (b.turns :: { [string]: number? })[joint.name]
        local turn = (from or 0) + ((to or 0) - (from or 0)) * k
        local base = if joint.parent ~= nil
            then frames[joint.parent] * CFrame.new(joint.at)
            else ground * CFrame.new(0, height, 0)
        frames[joint.name] = base * CFrame.Angles(math.rad(turn), 0, 0)
    end
    for i, spec in PIECES do
        body.parts[i].CFrame = frames[spec.joint] * spec.at
    end
    body.face = (frames.Head * CFrame.new(0, 1.7, -1.4)).Position
end

-- How lit his core and his eyes are, 0 to 1.
function WardenBlocks.glow(body: Body, core: number, eyes: number)
    body.core.Color = STONE:Lerp(MAGENTA, core)
    body.core.Material = if core > 0.15 then Enum.Material.Neon else Enum.Material.Slate
    body.coreLight.Brightness = core * 2.2
    for _, eye in body.eyes do
        eye.Transparency = 1 - eyes
    end
    body.eyeLight.Brightness = eyes * 2.4
end

return WardenBlocks
