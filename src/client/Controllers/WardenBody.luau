--!strict

--[[
    The Warden's body on this screen (M4, docs 15-Warden.md): ReplicatedStorage.Art.Warden
    moved by the joints and poses in Config/WardenRig, or blocks (WardenBlocks) while the
    art isn't in the place. Only looked at: nothing here collides.

    He is always between two poses, with the fingers over his face opened by their own
    amount, and never quite still: he breathes, his robe and chains move in the wind, and
    the fingers twitch. His front is -Z and his base is the ground under his hips.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WardenRig = require(Shared:WaitForChild("Config"):WaitForChild("WardenRig"))

local WardenBlocks = require(script.Parent.WardenBlocks)

local ART_NAME = "Warden"
local PREFIX = WardenRig.Prefix

local MAGENTA = Color3.fromHex("#E8345F")
local EYE = Color3.fromHex("#FF6F92")
-- What runs along his blade in phase 2.
local LIGHTNING = Color3.fromHex("#C9CEFF")

local WardenBody = {}

export type PoseName = WardenRig.PoseName

export type Shape = {
    from: PoseName,
    to: PoseName,
    -- How far from one to the other, 0 to 1.
    k: number,
    -- How open the fingers over his face are: 0 closed, 1 spread wide.
    face: number,
}

export type Glow = {
    core: number,
    eyes: number,
    -- How much lightning there is in his blade.
    blade: number,
}

-- One piece of the art: which joint (its place in WardenRig.Joints) carries it, and
-- where it sits from there.
type Piece = { part: BasePart, joint: number, rest: CFrame }

type Rig = {
    parts: { BasePart },
    pieces: { Piece },
    core: BasePart?,
    eyes: BasePart?,
    veins: BasePart?,
    -- What the light in his chest and behind the fingers falls on.
    coreLight: PointLight,
    eyeLight: PointLight,
}

export type Body = {
    model: Model,
    rig: Rig?,
    blocks: WardenBlocks.Body?,
    -- Where the point between his eyes is now.
    face: Vector3,
}

local INDEX: { [string]: number } = {}
for i, joint in WardenRig.Joints do
    INDEX[joint.name] = i
end

local function vector(at: { number }): Vector3
    return Vector3.new(at[1], at[2], at[3])
end

-- Each pose worked out once: every joint's place and turn in its parent, in the order
-- of WardenRig.Joints.
local LOCALS: { [PoseName]: { CFrame } } = {}
for name, pose in WardenRig.Poses do
    local locals: { CFrame } = {}
    for i, joint in WardenRig.Joints do
        local offset = vector(joint.at)
        if joint.parent == nil then
            offset = vector(pose.hips)
        elseif joint.name == "Scythe_Haft" then
            offset = vector(pose.scythe)
        else
            offset -= vector(WardenRig.Joints[INDEX[joint.parent]].at)
        end
        local turn: { number }? = pose.turns[joint.name]
        local x, y, z = 0, 0, 0
        if turn ~= nil then
            x, y, z = math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3])
        end
        locals[i] = CFrame.new(offset) * CFrame.Angles(x, y, z)
    end
    LOCALS[name :: PoseName] = locals
end

-- How far onto his feet he is in a pose (nil: not at all): his robe hangs free only then.
local STANDING: { [PoseName]: number } = { Rise2 = 0.3, Rise3 = 0.7, Stand = 1, Open = 1 }

-- How a joint moves when he is only standing there. `axis` is the way it swings, by up to
-- `swing` (radians), at `rate` (radians a second).
type Life = { axis: Vector3, swing: number, rate: number, phase: number, hangs: boolean }

-- Which way each robe panel faces (degrees round from his back, +Z).
local PANELS: { [string]: number } =
    { RobeF_R = 152, RobeS_R = 92, RobeB_R = 31, RobeF_L = -152, RobeS_L = -92, RobeB_L = -31 }

-- How far each part of a panel swings, from the waist down (degrees).
local PANEL_SWING: { number } = { 1.6, 2.8, 3.6 }

local LIFE: { [number]: Life } = {}

local function lives(name: string, axis: Vector3, degrees: number, rate: number, phase: number, hangs: boolean)
    LIFE[INDEX[name]] = { axis = axis, swing = math.rad(degrees), rate = rate, phase = phase, hangs = hangs }
end

lives("Torso", Vector3.xAxis, 0.6, 1.3, 0, false)
lives("Cowl", Vector3.xAxis, 0.9, 1.3, 0.9, false)
for name, yaw in PANELS do
    local facing = math.rad(yaw)
    -- Swinging about this lifts the panel's hem the way it faces.
    local axis = Vector3.new(-math.cos(facing), 0, math.sin(facing))
    for part, degrees in PANEL_SWING do
        if INDEX[`{name}_{part}`] ~= nil then
            -- Each part follows the one above it a little late.
            lives(`{name}_{part}`, axis, degrees, 1.7, facing * 1.5 - part * 0.8, true)
        end
    end
end
for i, name in { "Chain_WaistL", "Chain_WaistR", "Chain_WristL", "Chain_WristR" } do
    lives(name, Vector3.new(1, 0, 0.6).Unit, 3.5, 1.9 + i * 0.13, i * 1.7, false)
end
for finger = 1, 8 do
    for part = 2, 3 do
        lives(`Fold{finger}_{part}`, Vector3.xAxis, 1.4, 0.7 + finger * 0.11, finger * 2.3 + part, false)
    end
end

local function art(): Instance?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local found = if folder ~= nil then folder:FindFirstChild(ART_NAME) else nil
    if found == nil or found:FindFirstChild(PREFIX .. "Hips", true) == nil then
        return nil
    end
    return found
end

local function lightOn(part: Instance, color: Color3, range: number): PointLight
    local made = Instance.new("PointLight")
    made.Color = color
    made.Range = range
    made.Brightness = 0
    made.Shadows = false
    made.Parent = part
    return made
end

local function glowing(part: BasePart, color: Color3)
    part.Material = Enum.Material.Neon
    part.Color = color
    part.CastShadow = false
    for _, child in part:GetChildren() do
        if child:IsA("SurfaceAppearance") then
            child:Destroy()
        end
    end
end

local function pivotOf(part: BasePart): Vector3
    -- The importer can bake a tilt into pivots: only where they are matters.
    return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
end

local function buildRig(source: Instance, model: Model): Rig?
    local found: { [string]: BasePart? } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #PREFIX) == PREFIX then
            found[string.sub(descendant.Name, #PREFIX + 1)] = descendant
        end
    end
    -- His shoulders give the size he was imported at and the way he faces.
    local right, left = found.ArmR_Upper, found.ArmL_Upper
    if right == nil or left == nil then
        return nil
    end
    local across = pivotOf(right) - pivotOf(left)
    local joints = WardenRig.Joints
    local scale = (joints[INDEX.ArmR_Upper].at[1] - joints[INDEX.ArmL_Upper].at[1]) / math.max(across.Magnitude, 0.01)
    if math.abs(scale - 1) < 0.02 then
        scale = 1
    end
    local facing = if across.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity

    local parts: { BasePart } = {}
    local pieces: { Piece } = {}
    local made: { [string]: BasePart } = {}
    for i, joint in joints do
        local original: BasePart? = found[joint.name]
        if original == nil then
            warn(`The {ART_NAME} art has no {PREFIX}{joint.name}: import it again.`)
            continue
        end
        local rest = (CFrame.new(pivotOf(original)) * facing):ToObjectSpace(original.CFrame)
        local part = original:Clone()
        part.Size *= scale
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Parent = model
        made[joint.name] = part
        table.insert(parts, part)
        table.insert(pieces, { part = part, joint = i, rest = CFrame.new(rest.Position * scale) * rest.Rotation })
    end
    local core: BasePart?, eyes: BasePart?, veins: BasePart? = made.Core_Glow, made.Eyes_Glow, made.Scythe_Veins_Glow
    if core ~= nil then
        glowing(core, MAGENTA)
    end
    if eyes ~= nil then
        glowing(eyes, EYE)
    end
    if veins ~= nil then
        glowing(veins, MAGENTA)
    end
    return {
        parts = parts,
        pieces = pieces,
        core = core,
        eyes = eyes,
        veins = veins,
        coreLight = lightOn(core or left, MAGENTA, 30),
        eyeLight = lightOn(eyes or left, MAGENTA, 16),
    }
end

function WardenBody.build(parent: Instance): Body
    local source = art()
    if source ~= nil then
        local model = Instance.new("Model")
        model.Name = "Warden"
        local rig = buildRig(source, model)
        if rig ~= nil then
            model.Parent = parent
            return { model = model, rig = rig, blocks = nil, face = Vector3.zero }
        end
    end
    local blocks = WardenBlocks.build(parent)
    return { model = blocks.model, rig = nil, blocks = blocks, face = Vector3.zero }
end

local CLOSED = LOCALS["Look" :: PoseName]
local HALF_OPEN = LOCALS["LookHalf" :: PoseName]
local SPREAD = LOCALS["LookOpen" :: PoseName]

-- The fingers go from closed to spread by way of a pose in which no two are alike.
local function faceLocal(i: number, open: number): CFrame
    if open < 0.5 then
        return CLOSED[i]:Lerp(HALF_OPEN[i], open * 2)
    end
    return HALF_OPEN[i]:Lerp(SPREAD[i], open * 2 - 1)
end

local function poseRig(rig: Rig, ground: CFrame, shape: Shape, clock: number)
    local from, to = LOCALS[shape.from], LOCALS[shape.to]
    local up = STANDING :: { [PoseName]: number? }
    local standing = (up[shape.from] or 0) * (1 - shape.k) + (up[shape.to] or 0) * shape.k
    local frames: { CFrame } = table.create(#WardenRig.Joints)
    for i, joint in WardenRig.Joints do
        local here = if string.sub(joint.name, 1, 4) == "Fold"
            then faceLocal(i, shape.face)
            else from[i]:Lerp(to[i], shape.k)
        local life = LIFE[i]
        if life ~= nil then
            local much = if life.hangs then standing else 1
            here *= CFrame.fromAxisAngle(life.axis, life.swing * much * math.sin(clock * life.rate + life.phase))
        end
        frames[i] = (if joint.parent == nil then ground else frames[INDEX[joint.parent]]) * here
    end
    local places: { CFrame } = table.create(#rig.pieces)
    for i, piece in rig.pieces do
        places[i] = frames[piece.joint] * piece.rest
    end
    workspace:BulkMoveTo(rig.parts, places, Enum.BulkMoveMode.FireCFrameChanged)
    return frames[INDEX.Cowl]
end

local BLOCK_POSES: { [PoseName]: WardenBlocks.Pose } = {
    Stand = WardenBlocks.Stand,
    Kneel = WardenBlocks.Kneel,
    Look = WardenBlocks.Look,
    LookHalf = WardenBlocks.Look,
    LookOpen = WardenBlocks.Look,
    Rise1 = WardenBlocks.Look,
    Rise2 = WardenBlocks.Look,
    Rise3 = WardenBlocks.Stand,
    Open = WardenBlocks.Stand,
}

-- Getting up off his knee: each pose on the way.
local RISING: { PoseName } = { "Look", "Rise1", "Rise2", "Rise3", "Stand" }

-- His shape `k` (0 to 1) of the way from kneeling, his head up, to standing.
function WardenBody.rising(k: number, face: number): Shape
    local at = math.clamp(k, 0, 1) * (#RISING - 1)
    local i = math.min(math.floor(at), #RISING - 2)
    return { from = RISING[i + 1], to = RISING[i + 2], k = at - i, face = face }
end

-- Puts him at `ground` in `shape`. `clock` (seconds, any start) is what he breathes by.
function WardenBody.pose(body: Body, ground: CFrame, shape: Shape, clock: number)
    local rig, blocks = body.rig, body.blocks
    if rig ~= nil then
        local cowl = poseRig(rig, ground, shape, clock)
        body.face = if rig.eyes ~= nil then rig.eyes.Position else (cowl * CFrame.new(0, 1.5, -0.8)).Position
    elseif blocks ~= nil then
        WardenBlocks.pose(blocks, ground, BLOCK_POSES[shape.from], BLOCK_POSES[shape.to], shape.k)
        body.face = blocks.face
    end
end

-- How lit he is, each 0 to 1.
function WardenBody.glow(body: Body, glow: Glow)
    local rig, blocks = body.rig, body.blocks
    if blocks ~= nil then
        WardenBlocks.glow(blocks, glow.core, glow.eyes)
        return
    elseif rig == nil then
        return
    end
    if rig.core ~= nil then
        rig.core.Transparency = 1 - glow.core
    end
    if rig.eyes ~= nil then
        rig.eyes.Transparency = 1 - glow.eyes
    end
    if rig.veins ~= nil then
        -- A dull ember until the lightning is in it.
        rig.veins.Color = MAGENTA:Lerp(LIGHTNING, glow.blade)
        rig.veins.Transparency = 1 - math.max(glow.blade, glow.core * 0.4)
    end
    rig.coreLight.Brightness = glow.core * 2.2
    rig.eyeLight.Brightness = glow.eyes * 2.4
end

return WardenBody
