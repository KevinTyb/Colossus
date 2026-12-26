--!strict

--[[
    The Warden's body on this screen (M4, docs 15-Warden.md): ReplicatedStorage.Art.Warden
    moved by the joints and poses in Config/WardenRig, or blocks (WardenBlocks) while the
    art isn't in the place. Only looked at: nothing here collides.

    He is always between two poses, with the fingers over his face opened by their own
    amount, and never quite still: he breathes, his robe and chains move in the wind, and
    the fingers twitch. In a fight a moment of one of his moves (WardenFightPose) takes
    over his body, arms and weapons, and his robe trails behind the way he goes; a scene
    can send any limb somewhere of its own (Extra). His front is -Z and his base is the
    ground under his hips.

    His second form (ReplicatedStorage.Art.WardenPhase2, Config/WardenStormRig) is made of
    more pieces on the same skeleton: wings, a hood that tears open, the scythe in two and
    a pair of swords. They are there from the start, unseen, and WardenBody.wear says what
    he shows. Without that art he keeps his first form.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WardenRig = require(Shared:WaitForChild("Config"):WaitForChild("WardenRig"))
local WardenStormRig = require(Shared:WaitForChild("Config"):WaitForChild("WardenStormRig"))

local SkyParts = require(script.Parent.SkyParts)
local WardenBlocks = require(script.Parent.WardenBlocks)
local WardenFightPose = require(script.Parent.WardenFightPose)

local ART_NAME = "Warden"
local STORM_ART_NAME = "WardenPhase2"
local PREFIX = WardenRig.Prefix

local MAGENTA = Color3.fromHex("#E8345F")
local EYE = Color3.fromHex("#FF6F92")
-- What runs along his blade in phase 2.
local LIGHTNING = Color3.fromHex("#C9CEFF")

local WardenBody = {}

export type PoseName = WardenRig.PoseName | WardenStormRig.PoseName

-- From one pose to another, and how far (0 to 1).
export type Between = { from: PoseName, to: PoseName, k: number }

export type Shape = {
    from: PoseName,
    to: PoseName,
    k: number,
    -- How open the fingers over his face are: 0 closed, 1 spread wide.
    face: number,
    -- His second form. What his wings do, if it isn't what the rest of him does (from one
    -- pose to another, or some of each of several); and how far his hood is torn open, held
    -- by those same fingers (then `face` is left aside).
    wings: Between?,
    wingMix: { WingShare }?,
    -- How far each feather by name ("WingR1") has gone from the first of `wings` to the
    -- second, if they don't go as one.
    wingEach: { [string]: number }?,
    hood: number?,
}

export type WingShare = { pose: PoseName, much: number }

-- What he has on him.
export type Wear = {
    wings: boolean,
    -- How many of his feathers are out, in the order of WardenBody.Feathers (nil: all).
    feathers: number?,
    -- The torn hood in place of his cowl.
    hood: boolean,
    weapon: "Scythe" | "Halves" | "Swords" | "None",
    -- The hand that holds a blade between two fingers.
    pinch: boolean,
    -- How far his swords have grown out of their grips (nil: all the way).
    grown: number?,
}

export type Glow = {
    core: number,
    eyes: number,
    -- How much lightning there is in his blade.
    blade: number,
    -- How hot its veins burn, as he draws it back (nil: an ember; for his swords, all of
    -- it).
    heat: number?,
    -- His second form: the lightning in his wings and swords, and in the torn hood.
    storm: number?,
}

-- How he is moving in a fight: where that puts each joint that moves (WardenFightPose),
-- and the way he goes.
export type Fight = {
    frames: { [string]: CFrame },
    drift: WardenFightPose.Drift,
    -- How far his body has gone over to it from the pose he stands in, 0 to 1.
    much: number,
    -- How open each of the eight fingers over his face is, 0 to 1.
    fingers: { number },
}

-- What a scene does with him on top of the pose he is in. `reach`, by limb (see LIMBS):
-- where its hand or foot joint goes in the world, the way its elbow or knee points, and
-- how far it has gone over to that (0 to 1). `turn`, by joint: turned that much further.
export type Reach = { to: CFrame, pole: Vector3, much: number }
export type Extra = { reach: { [string]: Reach }, turn: { [string]: CFrame } }

-- One piece of the art: which joint (its place in WardenRig.Joints) carries it, and
-- where it sits from there.
export type Piece = { part: BasePart, name: string, joint: number, rest: CFrame, size: Vector3, grown: number }

type Rig = {
    parts: { BasePart },
    pieces: { Piece },
    core: BasePart?,
    eyes: BasePart?,
    veins: BasePart?,
    -- What the light in his chest and behind the fingers falls on.
    coreLight: PointLight,
    eyeLight: PointLight,
    -- What each blade leaves behind it in the air, by its piece's name.
    slashes: { [string]: Trail },
    -- By name, the first form's and the second's.
    made: { [string]: BasePart },
    storm: boolean,
    -- The lightning in the hood: which of its shapes shows, and until when.
    bolt: number,
    boltUntil: number,
}

export type Body = {
    model: Model,
    rig: Rig?,
    blocks: WardenBlocks.Body?,
    -- Where the point between his eyes is now.
    face: Vector3,
    -- How far he has faded from sight: 0 is there, 1 is gone.
    faded: number,
    -- Where he stands, and each joint (in the order of JOINTS), as last posed.
    ground: CFrame,
    joints: { CFrame },
    wearing: Wear?,
}

-- Both forms' joints, parents first.
local JOINTS: { WardenRig.Joint } = table.clone(WardenRig.Joints)
table.move(WardenStormRig.Joints, 1, #WardenStormRig.Joints, #JOINTS + 1, JOINTS)

local INDEX: { [string]: number } = {}
for i, joint in JOINTS do
    INDEX[joint.name] = i
end

local function vector(at: { number }): Vector3
    return Vector3.new(at[1], at[2], at[3])
end

-- The limbs a scene can move, each joint in turn, and the way it bends: 1 for an elbow,
-- -1 for a knee.
type Limb = { name: string, part: number, first: number, second: number, bends: number }
local LIMB_AT: { [number]: Limb } = {}

local function limb(name: string, parts: { string }, bends: number)
    local at: { Vector3 } = {}
    for part, joint in parts do
        at[part] = vector(JOINTS[INDEX[joint]].at)
    end
    for part, joint in parts do
        LIMB_AT[INDEX[joint]] = {
            name = name,
            part = part,
            first = (at[2] - at[1]).Magnitude,
            second = (at[3] - at[2]).Magnitude,
            bends = bends,
        }
    end
end

for _, arm in { "ArmR", "ArmL", "Arm2R", "Arm2L", "Arm3R", "Arm3L" } do
    limb(arm, { `{arm}_Upper`, `{arm}_Fore`, `{arm}_Hand` }, 1)
end
for _, leg in { "LegR", "LegL" } do
    limb(leg, { `{leg}_Thigh`, `{leg}_Shin`, `{leg}_Foot` }, -1)
end

-- A joint's place and turn in its parent: where the art has it, unless `place` says.
local function localOf(joint: WardenRig.Joint, turn: { number }?, place: Vector3?): CFrame
    local offset: Vector3 = place or vector(joint.at)
    local parent = joint.parent
    if place == nil and parent ~= nil then
        offset -= vector(JOINTS[INDEX[parent]].at)
    end
    if turn == nil then
        return CFrame.new(offset)
    end
    return CFrame.new(offset) * CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
end

-- Each pose worked out once: every joint's place and turn in its parent, in the order of
-- JOINTS. A pose of one form leaves out the other's joints: those are as in `rest`.
local LOCALS: { [PoseName]: { CFrame } } = {}

local function workOut(
    name: PoseName,
    hips: { number },
    scythe: { number }?,
    turns: { [string]: { number } },
    rest: { CFrame }?
)
    local locals: { CFrame } = {}
    for i, joint in JOINTS do
        local turn: { number }? = turns[joint.name]
        if joint.parent == nil then
            locals[i] = localOf(joint, turn, vector(hips))
        elseif joint.name == "Scythe_Haft" and scythe ~= nil then
            locals[i] = localOf(joint, turn, vector(scythe))
        elseif turn == nil and rest ~= nil then
            locals[i] = rest[i]
        else
            locals[i] = localOf(joint, turn)
        end
    end
    LOCALS[name] = locals
end

do
    local open = WardenRig.Poses["Open" :: WardenRig.PoseName]
    -- At rest his wings are folded, and he holds his scythe as when he first opens.
    workOut("Open", open.hips, open.scythe, open.turns)
    local folded = WardenStormRig.Poses["Folded" :: WardenStormRig.PoseName]
    workOut("Folded", folded.hips, nil, folded.turns, LOCALS["Open" :: PoseName])
    for name, pose in WardenRig.Poses do
        workOut(name :: PoseName, pose.hips, pose.scythe, pose.turns, LOCALS["Folded" :: PoseName])
    end
    for name, pose in WardenStormRig.Poses do
        workOut(name :: PoseName, pose.hips, nil, pose.turns, LOCALS["Open" :: PoseName])
        if pose.turns.ScytheHalf_L ~= nil then
            -- The whole scythe lies just where its halves are, so they can take its place.
            local locals = LOCALS[name :: PoseName]
            locals[INDEX.Scythe_Haft] = locals[INDEX.ScytheHalf_L]
            -- And each sword grows out of the end of its own half, away from the break.
            local right, left = locals[INDEX.ScytheHalf_R], locals[INDEX.ScytheHalf_L]
            locals[INDEX.SwordR] = CFrame.new(locals[INDEX.SwordR].Position) * right.Rotation
            locals[INDEX.SwordL] = CFrame.new(locals[INDEX.SwordL].Position)
                * left.Rotation
                * CFrame.Angles(0, 0, math.pi)
        end
    end
end

-- The hood and the fingers that hold it, from shut to torn open.
local HEADS: { { [number]: CFrame } } = {}
local HEAD_ORDER: { WardenStormRig.HeadName } = { "Closed", "Half", "Open" }
for step, name in HEAD_ORDER do
    local head = WardenStormRig.Heads[name :: WardenStormRig.HeadName]
    HEADS[step] = {}
    for joint, turn in head.turns do
        local place: { number }? = head.places[joint]
        HEADS[step][INDEX[joint]] = localOf(JOINTS[INDEX[joint]], turn, if place ~= nil then vector(place) else nil)
    end
end

-- What moves with his wings, and with the hood (1 its halves, 2 the fingers).
local WING: { [number]: boolean } = {}
local HOOD: { [number]: number? } = {}
for i, joint in JOINTS do
    local group = string.sub(joint.name, 1, 4)
    WING[i] = group == "Wing"
    HOOD[i] = if group == "Hood" then 1 elseif group == "Fold" then 2 else nil
end

-- How far onto his feet he is in a pose (nil: not at all): his robe hangs free only then.
local STANDING: { [PoseName]: number } = {
    Rise2 = 0.3,
    Rise3 = 0.7,
    Stand = 1,
    Open = 1,
    Hover = 1,
    Folded = 1,
    Half = 1,
    Gust = 1,
    Crossed = 1,
    Raise = 1,
    Behold = 1,
    SplitHold = 1,
    SplitApart = 1,
}

-- How a joint moves when he is only standing there. `axis` is the way it swings, by up to
-- `swing` (radians), at `rate` (radians a second).
type Life = { axis: Vector3, swing: number, rate: number, phase: number, hangs: boolean }

-- Which way each robe panel faces (degrees round from his back, +Z).
local PANELS: { [string]: number } =
    { RobeF_R = 152, RobeS_R = 92, RobeB_R = 31, RobeF_L = -152, RobeS_L = -92, RobeB_L = -31 }

-- How far each part of a panel swings, from the waist down (degrees).
local PANEL_SWING: { number } = { 1.6, 2.8, 3.6 }

local LIFE: { [number]: Life } = {}

-- For each part of a robe panel: which way it faces, and its share of being left behind.
type Hem = { out: Vector3, share: number }
local HEMS: { [number]: Hem } = {}
local HEM_SHARE: { number } = { 0.45, 0.4, 0.35 }
-- How far his robe is blown back for each stud a second he goes, at most, and how far it
-- may be pressed in towards his legs (radians).
local TRAIL_EACH, TRAIL_MOST, PRESS_MOST = 0.014, 0.7, 0.05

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
            HEMS[INDEX[`{name}_{part}`]] =
                { out = Vector3.new(math.sin(facing), 0, math.cos(facing)), share = HEM_SHARE[part] }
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

-- The art of that name, if it's in the place and has that piece.
local function art(name: string, piece: string): Instance?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local found = if folder ~= nil then folder:FindFirstChild(name) else nil
    if found == nil or found:FindFirstChild(PREFIX .. piece, true) == nil then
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

-- The air behind each blade's edge, from its root to its tip (where they are on the haft,
-- or from the grip of a sword).
local EDGES: { [string]: { Vector3 } } = {
    Scythe_Blade = { Vector3.new(0, 15.5, -0.8), Vector3.new(0, 25.3, -5.2) },
    SwordR = { Vector3.new(0, 8, -1.6), Vector3.new(0, 26, -1.2) },
    SwordL = { Vector3.new(0, 8, -1.6), Vector3.new(0, 24.8, -1.2) },
}

local function slashOn(blade: BasePart, rest: CFrame, edge: { Vector3 }): Trail
    local a, b = Instance.new("Attachment"), Instance.new("Attachment")
    a.Position, b.Position = rest:PointToObjectSpace(edge[1]), rest:PointToObjectSpace(edge[2])
    a.Parent, b.Parent = blade, blade
    local trail = Instance.new("Trail")
    trail.Attachment0, trail.Attachment1 = a, b
    trail.Texture = SkyParts.Smoke
    trail.TextureMode = Enum.TextureMode.Stretch
    trail.Color = ColorSequence.new(Color3.fromHex("#F6D5E0"), MAGENTA)
    trail.Transparency = NumberSequence.new(0.35, 1)
    trail.LightEmission = 0.6
    trail.LightInfluence = 0
    trail.Lifetime = 0.22
    trail.MinLength = 0.4
    trail.Enabled = false
    trail.Parent = blade
    return trail
end

-- The pieces of some art by their names, with how much bigger his own size is than the
-- one it was imported at and which way it faces: the places of a joint on his right and
-- its twin on his left give both.
type Source = { found: { [string]: BasePart? }, scale: number, facing: CFrame }

local function readArt(source: Instance, right: string, left: string): Source?
    local found: { [string]: BasePart? } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #PREFIX) == PREFIX then
            found[string.sub(descendant.Name, #PREFIX + 1)] = descendant
        end
    end
    local a, b = found[right], found[left]
    if a == nil or b == nil then
        return nil
    end
    local across = pivotOf(a) - pivotOf(b)
    local scale = (JOINTS[INDEX[right]].at[1] - JOINTS[INDEX[left]].at[1]) / math.max(across.Magnitude, 0.01)
    if math.abs(scale - 1) < 0.02 then
        scale = 1
    end
    return {
        found = found,
        scale = scale,
        facing = if across.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity,
    }
end

-- What glows in his second form, and its colour.
local STORM_GLOWS: { [string]: Color3 } = {}
for name in WardenStormRig.Pieces do
    if string.sub(name, -5) == "_Glow" then
        STORM_GLOWS[name] = if name == "StormEyes_Glow" then EYE else LIGHTNING
    end
end

local function buildRig(source: Instance, model: Model): Rig?
    -- His shoulders give the size and the way he faces.
    local first = readArt(source, "ArmR_Upper", "ArmL_Upper")
    if first == nil then
        return nil
    end
    local parts: { BasePart } = {}
    local pieces: { Piece } = {}
    local made: { [string]: BasePart } = {}
    local function add(from: Source, name: string, joint: number)
        local original: BasePart? = from.found[name]
        if original == nil then
            warn(`The Warden's art has no {PREFIX}{name}: import it again.`)
            return
        end
        local rest = (CFrame.new(pivotOf(original)) * from.facing):ToObjectSpace(original.CFrame)
        local part = original:Clone()
        part.Size *= from.scale
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Parent = model
        made[name] = part
        table.insert(parts, part)
        table.insert(pieces, {
            part = part,
            name = name,
            joint = joint,
            rest = CFrame.new(rest.Position * from.scale) * rest.Rotation,
            size = part.Size,
            grown = 1,
        })
    end
    for i, joint in WardenRig.Joints do
        add(first, joint.name, i)
    end
    local stormArt = art(STORM_ART_NAME, "WingRoots")
    local second = if stormArt ~= nil then readArt(stormArt, "SwordR", "SwordL") else nil
    if second ~= nil then
        for name, joint in WardenStormRig.Pieces do
            add(second, name, INDEX[joint])
        end
        for name, color in STORM_GLOWS do
            local part: BasePart? = made[name]
            if part ~= nil then
                glowing(part, color)
            end
        end
    end
    local slashes: { [string]: Trail } = {}
    for _, piece in pieces do
        local edge: { Vector3 }? = EDGES[piece.name]
        if edge ~= nil then
            slashes[piece.name] = slashOn(piece.part, piece.rest, edge)
        end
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
    local shoulder = made.ArmL_Upper
    return {
        parts = parts,
        pieces = pieces,
        core = core,
        eyes = eyes,
        veins = veins,
        coreLight = lightOn(core or shoulder, MAGENTA, 30),
        eyeLight = lightOn(eyes or shoulder, MAGENTA, 16),
        slashes = slashes,
        made = made,
        storm = second ~= nil,
        bolt = 1,
        boltUntil = 0,
    }
end

local FIRST_FORM: Wear = { wings = false, hood = false, weapon = "Scythe", pinch = false }
local EMPTY_HANDED: Wear = { wings = false, hood = false, weapon = "None", pinch = false }
WardenBody.FirstForm = FIRST_FORM

function WardenBody.build(parent: Instance): Body
    local source = art(ART_NAME, "Hips")
    if source ~= nil then
        local model = Instance.new("Model")
        model.Name = "Warden"
        local rig = buildRig(source, model)
        if rig ~= nil then
            model.Parent = parent
            local body: Body = {
                model = model,
                rig = rig,
                blocks = nil,
                face = Vector3.zero,
                faded = 0,
                ground = CFrame.identity,
                joints = {},
                wearing = nil,
            }
            WardenBody.wear(body, FIRST_FORM)
            return body
        end
    end
    local blocks = WardenBlocks.build(parent)
    return {
        model = blocks.model,
        rig = nil,
        blocks = blocks,
        face = Vector3.zero,
        faded = 0,
        ground = CFrame.identity,
        joints = {},
        wearing = nil,
    }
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

-- A joint of the hood, or of the fingers that tear it open.
local function hoodLocal(i: number, open: number): CFrame
    local step = if open < 0.5 then 1 else 2
    return HEADS[step][i]:Lerp(HEADS[step + 1][i], open * 2 - (step - 1))
end

-- Where a piece of his head sits from the joint that carries all of it (Cowl), with his hood
-- torn open.
function WardenBody.onHead(piece: Piece): CFrame
    local at = piece.rest
    local i: number? = piece.joint
    while i ~= nil and JOINTS[i].name ~= "Cowl" do
        at = (if HOOD[i] ~= nil then hoodLocal(i, 1) else localOf(JOINTS[i])) * at
        local parent = JOINTS[i].parent
        i = if parent ~= nil then INDEX[parent] else nil
    end
    return at
end

-- How far the hem of a robe panel is lifted by the way he goes.
local function trailing(hem: Hem, drift: WardenFightPose.Drift): number
    local push = Vector3.new(drift.velocity.X, 0, drift.velocity.Z) * -TRAIL_EACH
    return math.clamp(hem.out:Dot(push), -PRESS_MOST, TRAIL_MOST) * hem.share
end

-- A joint of his wings with some of each of several poses.
local function mixedWing(i: number, shares: { WingShare }): CFrame
    local here = CFrame.new()
    local total = 0
    for _, share in shares do
        if share.much > 0.001 then
            total += share.much
            local pose = LOCALS[share.pose][i]
            here = if total == share.much then pose else here:Lerp(pose, share.much / total)
        end
    end
    return if total > 0 then here else LOCALS["Folded" :: PoseName][i]
end

-- Each bone of a limb that a scene has sent somewhere, from where it starts.
local function reachFor(limbs: Limb, reach: Reach, root: Vector3): { CFrame }
    local upper, lower =
        WardenFightPose.limb(root, reach.to.Position, limbs.first, limbs.second, reach.pole, limbs.bends)
    local middle = root - upper.YVector * limbs.first
    return { upper + root, lower + middle, reach.to.Rotation + (middle - lower.YVector * limbs.second) }
end

local function poseRig(rig: Rig, ground: CFrame, shape: Shape, clock: number, fight: Fight?, extra: Extra?): { CFrame }
    local from, to = LOCALS[shape.from], LOCALS[shape.to]
    local up = STANDING :: { [PoseName]: number? }
    local standing = (up[shape.from] or 0) * (1 - shape.k) + (up[shape.to] or 0) * shape.k
    local frames: { CFrame } = table.create(#JOINTS)
    local wings: Between = shape.wings or shape
    local wingsFrom, wingsTo = LOCALS[wings.from], LOCALS[wings.to]
    local torn = shape.hood
    local solved: { [string]: CFrame? } = {}
    if fight ~= nil and fight.much > 0 then
        solved = fight.frames :: { [string]: CFrame? }
    end
    local reached: { [string]: { CFrame } } = {}
    for i, joint in JOINTS do
        local here: CFrame
        if HOOD[i] == 1 or (HOOD[i] == 2 and torn ~= nil) then
            here = hoodLocal(i, torn or 0)
        elseif WING[i] then
            local shares = shape.wingMix
            local own: number? = if shape.wingEach ~= nil then shape.wingEach[string.sub(joint.name, 1, 6)] else nil
            here = if shares ~= nil then mixedWing(i, shares) else wingsFrom[i]:Lerp(wingsTo[i], own or wings.k)
        elseif HOOD[i] == 2 then
            local finger = tonumber(string.sub(joint.name, 5, 5)) or 1
            here = faceLocal(i, if fight ~= nil then fight.fingers[finger] else shape.face)
        else
            here = from[i]:Lerp(to[i], shape.k)
        end
        if fight ~= nil then
            local goal = solved[joint.name]
            if goal ~= nil then
                local parent = joint.parent
                local above = if parent ~= nil then solved[parent] else nil
                here = here:Lerp(if above ~= nil then above:ToObjectSpace(goal) else goal, fight.much)
            end
            -- The front of his robe rides over his knees, and all of it trails.
            local lift = solved[`Lift_{joint.name}`]
            if lift ~= nil then
                here = CFrame.new(here.Position) * CFrame.new():Lerp(lift, fight.much) * here.Rotation
            end
            local hem: Hem? = HEMS[i]
            local life: Life? = LIFE[i]
            if hem ~= nil and life ~= nil then
                here *= CFrame.fromAxisAngle(life.axis, trailing(hem, fight.drift) * fight.much)
            end
        end
        local life: Life? = LIFE[i]
        if life ~= nil then
            local much = if life.hangs then standing else 1
            here *= CFrame.fromAxisAngle(life.axis, life.swing * much * math.sin(clock * life.rate + life.phase))
        end
        local above = if joint.parent == nil then ground else frames[INDEX[joint.parent]]
        if extra ~= nil then
            local limbs: Limb? = LIMB_AT[i]
            local reach: Reach? = if limbs ~= nil then extra.reach[limbs.name] else nil
            if limbs ~= nil and reach ~= nil and reach.much > 0 then
                if limbs.part == 1 then
                    reached[limbs.name] = reachFor(limbs, reach, (above * here).Position)
                end
                here = here:Lerp(above:ToObjectSpace(reached[limbs.name][limbs.part]), reach.much)
            end
            local turn: CFrame? = extra.turn[joint.name]
            if turn ~= nil then
                here *= turn
            end
        end
        frames[i] = above * here
    end
    local places: { CFrame } = table.create(#rig.pieces)
    for i, piece in rig.pieces do
        local rest = if piece.grown == 1 then piece.rest else piece.rest.Rotation + piece.rest.Position * piece.grown
        places[i] = frames[piece.joint] * rest
    end
    workspace:BulkMoveTo(rig.parts, places, Enum.BulkMoveMode.FireCFrameChanged)
    return frames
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
    Hover = WardenBlocks.Stand,
    Folded = WardenBlocks.Stand,
    Half = WardenBlocks.Stand,
    Gust = WardenBlocks.Stand,
    Dive = WardenBlocks.Stand,
    Crossed = WardenBlocks.Stand,
    Drag = WardenBlocks.Stand,
    Raise = WardenBlocks.Stand,
    Land = WardenBlocks.Stand,
    Behold = WardenBlocks.Stand,
    SplitHold = WardenBlocks.Stand,
    SplitApart = WardenBlocks.Stand,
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
-- With a `fight`, his body goes over to that by as much as it says; `extra` is what a
-- scene adds.
function WardenBody.pose(body: Body, ground: CFrame, shape: Shape, clock: number, fight: Fight?, extra: Extra?)
    local rig, blocks = body.rig, body.blocks
    body.ground = ground
    if rig ~= nil then
        body.joints = poseRig(rig, ground, shape, clock, fight, extra)
        local cowl = body.joints[INDEX.Cowl]
        body.face = if rig.eyes ~= nil then rig.eyes.Position else (cowl * CFrame.new(0, 1.5, -0.8)).Position
    elseif blocks ~= nil then
        WardenBlocks.pose(blocks, ground, BLOCK_POSES[shape.from], BLOCK_POSES[shape.to], shape.k)
        body.face = blocks.face
    end
end

-- Where one of his joints is, as last posed (close to it, for the stand-in blocks).
function WardenBody.joint(body: Body, name: string): CFrame
    local at: CFrame? = body.joints[INDEX[name]]
    return at or body.ground * CFrame.new(vector(JOINTS[INDEX[name]].at))
end

-- Whether the art of his second form is in the place.
function WardenBody.hasStorm(body: Body): boolean
    return body.rig ~= nil and body.rig.storm
end

-- The order his feathers tear out in: from one side of him to the other, the highest first.
local FEATHERS = table.freeze({ "WingR1", "WingL2", "WingR3", "WingL1", "WingR2", "WingL3" })
WardenBody.Feathers = FEATHERS

-- Which pieces show for what he wears; the rest always do.
local function shows(name: string, wear: Wear): boolean?
    local group = string.sub(name, 1, 4)
    if group == "Wing" then
        local rank = table.find(FEATHERS, string.sub(name, 1, 6))
        return wear.wings and (rank == nil or rank <= (wear.feathers or #FEATHERS))
    elseif name == "Cowl" or name == "Face" or name == "Eyes_Glow" then
        return not wear.hood
    elseif name == "CowlBase" or name == "Hollow" or group == "Hood" or group == "Stor" then
        return wear.hood
    elseif group == "Swor" then
        return wear.weapon == "Swords"
    elseif name == "Scythe_Haft" then
        return wear.weapon == "Scythe"
    elseif name == "Scythe_Blade" or name == "Scythe_Veins_Glow" then
        return wear.weapon == "Scythe" or wear.weapon == "Halves"
    elseif group == "Scyt" then
        return wear.weapon == "Halves"
    elseif name == "Arm3R_Hand" then
        return not wear.pinch
    elseif name == "Arm3R_HandPinch" then
        return wear.pinch
    end
    return nil
end

-- Puts on (or takes off) what belongs to his second form. Without its art he keeps his
-- first, and his scythe for as long as he has anything in his hands.
function WardenBody.wear(body: Body, wanted: Wear)
    local rig, before = body.rig, body.wearing
    local wear = wanted
    if rig ~= nil and not rig.storm then
        wear = if wanted.weapon == "None" then EMPTY_HANDED else FIRST_FORM
    end
    if
        rig == nil
        or (
            before ~= nil
            and before.wings == wear.wings
            and before.feathers == wear.feathers
            and before.hood == wear.hood
            and before.weapon == wear.weapon
            and before.pinch == wear.pinch
            and before.grown == wear.grown
        )
    then
        return
    end
    body.wearing = wear
    local half = wear.weapon == "Halves"
    local grown = math.clamp(wear.grown or 1, 0.05, 1)
    for _, piece in rig.pieces do
        local shown = shows(piece.name, wear)
        if shown ~= nil then
            piece.part.Transparency = if shown then 0 else 1
        end
        -- The blade goes with its own half of the haft.
        if piece.name == "Scythe_Blade" or piece.name == "Scythe_Veins_Glow" then
            piece.joint = INDEX[if half then "ScytheHalf_R" else piece.name]
        elseif string.sub(piece.name, 1, 5) == "Sword" then
            piece.part.Size = piece.size * grown
            piece.grown = grown
        end
    end
end

-- Takes every piece of him whose name begins with `prefix` off him, for good: returns
-- copies of them, just where they were, for whoever lets them fall. None without the art.
function WardenBody.shed(body: Body, prefix: string, parent: Instance): { BasePart }
    local fallen: { BasePart } = {}
    local rig = body.rig
    if rig == nil then
        return fallen
    end
    for _, piece in rig.pieces do
        if string.sub(piece.name, 1, #prefix) ~= prefix or piece.part.Transparency >= 1 then
            continue
        end
        local copy = piece.part:Clone()
        for _, child in copy:GetChildren() do
            if not child:IsA("SurfaceAppearance") then
                child:Destroy()
            end
        end
        copy.Anchored = true
        copy.LocalTransparencyModifier = 0
        copy.Parent = parent
        piece.part.Transparency = 1
        table.insert(fallen, copy)
    end
    return fallen
end

-- Fades him from sight (1 is gone altogether).
function WardenBody.fade(body: Body, k: number)
    if math.abs(body.faded - k) < 0.004 then
        return
    end
    body.faded = k
    for _, part in body.model:GetDescendants() do
        if part:IsA("BasePart") then
            part.LocalTransparencyModifier = k
        end
    end
end

-- The streak of a blade through the air, on while it cuts: his scythe's, or one or both
-- of his swords' ("R", "L" or "Both").
function WardenBody.slash(body: Body, on: boolean, sword: string?)
    local rig = body.rig
    if rig == nil then
        return
    end
    for name, trail in rig.slashes do
        local cuts = if sword == nil
            then name == "Scythe_Blade"
            else name == `Sword{sword}` or (sword == "Both" and name ~= "Scythe_Blade")
        trail.Enabled = on and cuts
    end
end

-- How long one shape of the lightning in his hood lasts before it moves (seconds).
local BOLT_LEAST, BOLT_MOST = 0.3, 0.8

-- The glow of his second form: whatever of it he wears.
local function stormGlow(rig: Rig, wear: Wear, glow: Glow)
    local storm = glow.storm or 0
    local clock = os.clock()
    if clock > rig.boltUntil then
        -- Another shape, never the same one twice.
        rig.bolt = (rig.bolt + math.random(1, 2) - 1) % 3 + 1
        rig.boltUntil = clock + BOLT_LEAST + math.random() * (BOLT_MOST - BOLT_LEAST)
    end
    for name in STORM_GLOWS do
        local part: BasePart? = rig.made[name]
        if part ~= nil and shows(name, wear) then
            local much = storm
            if name == "StormEyes_Glow" then
                much = glow.eyes
            elseif string.sub(name, 1, 5) == "Storm" then
                much = if name == `Storm{rig.bolt}_Glow` then storm else 0
            elseif string.sub(name, 1, 5) == "Sword" and glow.heat ~= nil then
                -- They burn up as he draws them back.
                much = storm * (0.3 + 0.7 * glow.heat)
            end
            part.Transparency = 1 - much
        end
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
    local wear = body.wearing or FIRST_FORM
    if rig.storm then
        stormGlow(rig, wear, glow)
    end
    if rig.core ~= nil then
        rig.core.Transparency = 1 - glow.core
    end
    if rig.eyes ~= nil and not wear.hood then
        rig.eyes.Transparency = 1 - glow.eyes
    end
    if rig.veins ~= nil and (wear.weapon == "Scythe" or wear.weapon == "Halves") then
        -- A dull ember until the lightning is in it.
        rig.veins.Color = MAGENTA:Lerp(LIGHTNING, glow.blade)
        rig.veins.Transparency = 1 - math.max(glow.blade, glow.heat or 0, glow.core * 0.4)
    end
    rig.coreLight.Brightness = glow.core * 2.2
    rig.eyeLight.Brightness = glow.eyes * 2.4
end

return WardenBody
