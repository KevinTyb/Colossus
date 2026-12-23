--!strict

--[[
    The Warden, come for the spared Gate Lion (the Spare ending), on this screen. Every
    frame it is placed from the time since the choice (the Lion's EndingAt), so every
    screen shows the same thing, even one that joins late:

    - A rift opens in the floor behind his right shoulder, with dark smoke pouring out
      of it, and the room dims.
    - High in the smoke the Warden's narrow eyes open, with the slow glow of his core
      below them.
    - His hand rises out of the rift, open. His chains lash out of the fist and the
      rift into the Lion. Then the fist closes and pulls him down, sinks back, and the
      rift seals.

    The rift, the hand (fingers jointed at every knuckle) and the chain links come from
    ReplicatedStorage.Art.WardenReach when it is there; without it the rift is slivers
    of light and the chains are beams of light. BossAnimator calls `update` while he
    animates; BossScenes points the camera with `layout`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bosses = require(Shared:WaitForChild("Config"):WaitForChild("Bosses"))

local lion = Bosses.get("GateLion")
local MAGENTA = Color3.fromHex("#E8345F")
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local ART_NAME = "WardenReach"
local HAND = "VV_GL_WardenHand"
-- Where the hand comes up, from the Lion's centre on the floor (his own space: +X his
-- right, +Z behind him), and how far it may come up before the fist closes.
local HAND_SPOT = Vector3.new(4.6, 0, 6)
local HAND_DEPTH = 14
-- How far down the closed fist pulls (while he sinks), and how long it takes to rise,
-- close and sink back.
local HAND_PULL = 7
local HAND_RISE = 1.4
local FIST_CLOSE = 0.7
-- The Warden's eyes: at most this high over the floor, this far behind the hand.
local EYES_HEIGHT = 17
local EYES_BEHIND = 4
-- One chain piece's length as made, how far a piece may be stretched, and the
-- shortest chain (anything shorter starts further under the floor).
local CHAIN_PIECE = 8
local CHAIN_STRETCH = 1.05
local CHAIN_SHORTEST = 6
local LASH_SECONDS = 0.35
-- In the fist (hand space): where the chains leave it, open and closed.
local GRIP_OPEN = Vector3.new(0.1, 8.6, -2.6)
local GRIP_CLOSED = Vector3.new(0.1, 8, -2)
-- Which side the thumb is on in the art (hand space X), to spot a model the importer
-- turned round.
local THUMB_SIDE = -1

-- How each finger joint closes into the fist: its hinge (hand space, at rest) and how
-- far it turns, in degrees (measured on the model in Blender). Joints not listed stay
-- as made.
local CURL: { [string]: { axis: Vector3, angle: number } } = {
    Index_1 = { axis = Vector3.new(0.9397, 0.342, 0), angle = -55 },
    Index_2 = { axis = Vector3.new(0.9397, 0.342, 0), angle = -72 },
    Middle_1 = { axis = Vector3.new(0.9945, 0.1045, 0), angle = -60 },
    Middle_2 = { axis = Vector3.new(0.9945, 0.1045, 0), angle = -74 },
    Ring_1 = { axis = Vector3.new(0.9903, -0.1392, 0), angle = -57 },
    Ring_2 = { axis = Vector3.new(0.9903, -0.1392, 0), angle = -72 },
    Little_1 = { axis = Vector3.new(0.9135, -0.4067, 0), angle = -46 },
    Little_2 = { axis = Vector3.new(0.9135, -0.4067, 0), angle = -66 },
    Thumb_1 = { axis = Vector3.new(-0.4334, -0.8782, -0.2022), angle = 77.4 },
    Thumb_2 = { axis = Vector3.new(0.1911, -0.7469, -0.6369), angle = 24.2 },
}
-- The fingers close one after another, little finger first, the thumb last (seconds).
local CLOSE_DELAY: { [string]: number } = { Little = 0, Ring = 0.1, Middle = 0.2, Index = 0.3, Thumb = 0.45 }

export type Layout = {
    endingAt: number,
    -- The Lion's facing on the floor (front -Z), and the floor's height.
    frame: CFrame,
    floorY: number,
    -- Where the hand comes up out of the floor (the middle of the rift), palm toward him.
    hand: CFrame,
    eyes: Vector3,
}

type Joint = { name: string, finger: string, parent: string?, pivot: Vector3, axis: Vector3, angle: number }
type Piece = { part: BasePart, rel: CFrame, joint: string? }
type Chain = {
    target: string,
    fromFist: boolean,
    floor: Vector3,
    delay: number,
    links: { BasePart },
    beam: Beam?,
    ends: { BasePart },
}
type Built = {
    layout: Layout,
    folder: Folder,
    dim: ColorCorrectionEffect,
    rift: { BasePart },
    riftShown: { [BasePart]: number },
    slivers: { [BasePart]: Vector3 },
    light: PointLight,
    smoke: ParticleEmitter,
    eyes: { BasePart },
    eyeLights: { PointLight },
    core: BasePart,
    coreLight: PointLight,
    pieces: { Piece },
    joints: { [string]: Joint },
    chainTemplate: BasePart?,
    chainAxis: Vector3,
    chainLength: number,
    chains: { Chain },
}

local WardenReach = {}

local layouts: { [Model]: Layout? } = {}
local built: { [Model]: Built? } = {}

local function smooth(t: number): number
    local x = math.clamp(t, 0, 1)
    return x * x * (3 - 2 * x)
end

local function numberAttribute(model: Model, key: string, default: number): number
    local value = model:GetAttribute(key)
    return if type(value) == "number" then value else default
end

local function partOf(model: Model, name: string): BasePart?
    local part = model:FindFirstChild(name, true)
    return if part ~= nil and part:IsA("BasePart") then part else nil
end

local function ignoring(model: Model, extra: Instance?): RaycastParams
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore: { Instance } = { model }
    if extra ~= nil then
        table.insert(ignore, extra)
    end
    for _, player in Players:GetPlayers() do
        if player.Character ~= nil then
            table.insert(ignore, player.Character)
        end
    end
    params.FilterDescendantsInstances = ignore
    return params
end

-- How far (up to `want`) the way from `from` along `direction` is clear.
local function clearance(from: Vector3, direction: Vector3, want: number, params: RaycastParams): number
    local hit = workspace:Raycast(from, direction.Unit * want, params)
    return if hit ~= nil then hit.Distance else want
end

-- Where everything goes, worked out once per ending: behind his right shoulder, kept
-- clear of the walls and the ceiling.
function WardenReach.layout(model: Model): Layout?
    local root = model.PrimaryPart
    if root == nil then
        return nil
    end
    local endingAt = numberAttribute(model, "EndingAt", 0)
    local known = layouts[model]
    if known ~= nil and known.endingAt == endingAt then
        return known
    end
    local params = ignoring(model)
    local down = workspace:Raycast(root.Position, Vector3.new(0, -40, 0), params)
    local floorY = if down ~= nil then down.Position.Y else root.Position.Y - root.Size.Y / 2 - 7
    local look = root.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 0.01 then
        flat = Vector3.new(0, 0, -1)
    end
    local centre = Vector3.new(root.Position.X, floorY, root.Position.Z)
    local frame = CFrame.lookAt(centre, centre + flat.Unit)

    local raised = Vector3.new(0, 4, 0)
    local toward = frame:VectorToWorldSpace(HAND_SPOT)
    local reach = math.min(toward.Magnitude, clearance(centre + raised, toward, toward.Magnitude + 3.5, params) - 3.5)
    local handAt = centre + toward.Unit * math.max(reach, 3)
    local hand = frame.Rotation + handAt

    local back = frame.LookVector * -1
    local behind = math.min(EYES_BEHIND, clearance(handAt + raised, back, EYES_BEHIND + 2, params) - 2)
    local up = clearance(handAt + Vector3.new(0, 1, 0), Vector3.yAxis, EYES_HEIGHT + 3, params) - 2.5
    local eyes = handAt
        + back * math.max(behind, 0)
        - frame.RightVector * 1.5
        + Vector3.new(0, math.clamp(up, 6, EYES_HEIGHT), 0)

    local made: Layout = { endingAt = endingAt, frame = frame, floorY = floorY, hand = hand, eyes = eyes }
    layouts[model] = made
    return made
end

local function art(): Instance?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    return if folder ~= nil then folder:FindFirstChild(ART_NAME) else nil
end

local function fixed(part: BasePart, parent: Instance)
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Parent = parent
end

local function newPart(name: string, size: Vector3, at: CFrame, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = at
    fixed(part, parent)
    return part
end

local function glowing(part: BasePart)
    part.Material = Enum.Material.Neon
    part.Color = MAGENTA
    for _, child in part:GetChildren() do
        if child:IsA("SurfaceAppearance") then
            child:Destroy()
        end
    end
end

-- The joint a hand piece moves with ("Index_2" for VV_GL_WardenHand_Index_2_Glow),
-- or nil for the palm and forearm.
local function jointOf(name: string): string?
    local rest = string.match(name, "^" .. HAND .. "_(.+)$")
    if rest == nil then
        return nil
    end
    rest = string.gsub(rest, "_Glow$", "")
    if rest == "Glow" or string.match(rest, "^%a+_%d+$") == nil then
        return nil
    end
    return rest
end

-- The hand from the art: each piece kept relative to where the arm leaves the floor,
-- and each finger joint's hinge.
local function buildHand(b: Built, source: Instance)
    local palm = source:FindFirstChild(HAND, true)
    if palm == nil or not palm:IsA("BasePart") then
        return
    end
    local function pivotOf(part: BasePart): Vector3
        return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
    end
    local origin = CFrame.new(pivotOf(palm))
    local thumb = source:FindFirstChild(HAND .. "_Thumb_1", true)
    if thumb ~= nil and thumb:IsA("BasePart") then
        local side = origin:PointToObjectSpace(pivotOf(thumb)).X
        if side * THUMB_SIDE < 0 then
            origin *= CFrame.Angles(0, math.pi, 0)
        end
    end
    for _, descendant in source:GetDescendants() do
        if not descendant:IsA("BasePart") or string.sub(descendant.Name, 1, #HAND) ~= HAND then
            continue
        end
        local part = descendant:Clone()
        local joint = jointOf(part.Name)
        if string.sub(part.Name, -5) == "_Glow" then
            glowing(part)
        end
        fixed(part, b.folder)
        table.insert(b.pieces, { part = part, rel = origin:ToObjectSpace(descendant.CFrame), joint = joint })
        if joint ~= nil and b.joints[joint] == nil and string.sub(part.Name, -5) ~= "_Glow" then
            local finger, index = string.match(joint, "^(%a+)_(%d+)$")
            local n = tonumber(index) or 1
            local curl = CURL[joint]
            b.joints[joint] = {
                name = joint,
                finger = finger or joint,
                parent = if finger ~= nil and n > 1 then `{finger}_{n - 1}` else nil,
                pivot = origin:PointToObjectSpace(pivotOf(descendant)),
                axis = if curl ~= nil then curl.axis.Unit else Vector3.xAxis,
                angle = if curl ~= nil then math.rad(curl.angle) else 0,
            }
        end
    end
end

-- The rift from the art (or slivers of light), the smoke, the eyes and the core.
local function build(layout: Layout): Built
    local folder = Instance.new("Folder")
    folder.Name = "WardenReach"
    folder.Parent = workspace
    local dim = Instance.new("ColorCorrectionEffect")
    dim.Name = "WardenDim"
    dim.Parent = workspace.CurrentCamera

    local spot = layout.hand
    local source = art()
    local rift: { BasePart } = {}
    local riftShown: { [BasePart]: number } = {}
    local slivers: { [BasePart]: Vector3 } = {}
    local riftArt = if source ~= nil then source:FindFirstChild("VV_GL_Rift", true) else nil
    if riftArt ~= nil and riftArt:IsA("BasePart") then
        local origin = CFrame.new((riftArt.CFrame * CFrame.new(riftArt.PivotOffset.Position)).Position)
        for _, name in { "VV_GL_Rift", "VV_GL_Rift_Glow" } do
            local found = (source :: Instance):FindFirstChild(name, true)
            if found ~= nil and found:IsA("BasePart") then
                local part = found:Clone()
                part.CFrame = spot * origin:ToObjectSpace(found.CFrame)
                if name == "VV_GL_Rift_Glow" then
                    glowing(part)
                end
                fixed(part, folder)
                riftShown[part] = part.Transparency
                table.insert(rift, part)
            end
        end
    else
        -- Slivers of light radiating out of a dark centre, a breath above the floor.
        local random = Random.new(7)
        for i = 1, 9 do
            local angle = (i / 9) * math.pi * 2 + random:NextNumber(-0.25, 0.25)
            local length = random:NextNumber(3, 7.5)
            local at = spot
                * CFrame.Angles(0, angle, 0)
                * CFrame.new(0, 0.08 + i * 0.004, -length / 2)
                * CFrame.Angles(0, random:NextNumber(-0.2, 0.2), 0)
            local sliver = newPart("Rift", Vector3.new(random:NextNumber(0.25, 0.55), 0.12, length), at, folder)
            glowing(sliver)
            slivers[sliver] = sliver.Size
            table.insert(rift, sliver)
        end
    end

    local vent = newPart("RiftSmoke", Vector3.new(4, 0.2, 4), spot * CFrame.new(0, 0.3, 0), folder)
    vent.Transparency = 1
    local light = Instance.new("PointLight")
    light.Color = MAGENTA
    light.Range = 26
    light.Brightness = 0
    light.Shadows = false
    light.Parent = vent
    local smoke = Instance.new("ParticleEmitter")
    smoke.Texture = SMOKE
    smoke.Color = ColorSequence.new(Color3.fromHex("#22121C"), Color3.fromHex("#07040A"))
    smoke.LightEmission = 0
    smoke.LightInfluence = 0.4
    smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 11) })
    smoke.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.2, 0.35),
        NumberSequenceKeypoint.new(0.75, 0.45),
        NumberSequenceKeypoint.new(1, 1),
    })
    smoke.Lifetime = NumberRange.new(4, 6)
    smoke.Speed = NumberRange.new(2.5, 4.5)
    smoke.SpreadAngle = Vector2.new(18, 18)
    smoke.Acceleration = Vector3.new(0, 0.5, 0)
    smoke.Rotation = NumberRange.new(0, 360)
    smoke.RotSpeed = NumberRange.new(-12, 12)
    smoke.Rate = 0
    smoke.EmissionDirection = Enum.NormalId.Top
    smoke.Parent = vent

    -- His eyes, narrow and angled down at the inner ends, looking out over the Lion.
    local facing = CFrame.lookAt(layout.eyes, layout.eyes + layout.frame.LookVector)
    local eyes: { BasePart } = {}
    local eyeLights: { PointLight } = {}
    for _, side in { -1, 1 } do
        local at = facing * CFrame.new(1.25 * side, 0, 0) * CFrame.Angles(0, 0, math.rad(13 * side))
        local eye = newPart("WardenEye", Vector3.new(1.2, 0.03, 0.25), at, folder)
        glowing(eye)
        local glow = Instance.new("PointLight")
        glow.Color = MAGENTA
        glow.Range = 7
        glow.Brightness = 0
        glow.Parent = eye
        table.insert(eyes, eye)
        table.insert(eyeLights, glow)
    end
    local core = newPart(
        "WardenCore",
        Vector3.one * 1.1,
        facing * CFrame.new(0, -5.5, 0.6) * CFrame.Angles(0, 0, math.rad(45)),
        folder
    )
    glowing(core)
    core.Transparency = 1
    local coreLight = Instance.new("PointLight")
    coreLight.Color = MAGENTA
    coreLight.Range = 14
    coreLight.Brightness = 0
    coreLight.Parent = core

    local b: Built = {
        layout = layout,
        folder = folder,
        dim = dim,
        rift = rift,
        riftShown = riftShown,
        slivers = slivers,
        light = light,
        smoke = smoke,
        eyes = eyes,
        eyeLights = eyeLights,
        core = core,
        coreLight = coreLight,
        pieces = {},
        joints = {},
        chainTemplate = nil,
        chainAxis = Vector3.yAxis,
        chainLength = CHAIN_PIECE,
        chains = {},
    }
    if source ~= nil then
        buildHand(b, source)
        local link = source:FindFirstChild("VV_GL_ChainSegment", true)
        if link ~= nil and link:IsA("BasePart") then
            -- Which of the piece's own axes runs along the chain (the art's +Y).
            local along = link.CFrame:VectorToObjectSpace(Vector3.yAxis)
            local axis = if math.abs(along.X) > 0.7
                then Vector3.xAxis
                elseif math.abs(along.Z) > 0.7 then Vector3.zAxis
                else Vector3.yAxis
            b.chainTemplate = link
            b.chainAxis = axis
            b.chainLength = (link.Size * axis).Magnitude
        end
    end

    -- Two out of the fist (to his neck and sword arm) if the hand is there, the rest
    -- out of the rift; each lashes out a moment after the last.
    local hasHand = #b.pieces > 0
    local holds = {
        { target = "Head", fist = hasHand, floor = Vector3.new(-0.5, 0, 0.5) },
        { target = "HandR", fist = hasHand, floor = Vector3.new(1.5, 0, -2) },
        { target = "HandL", fist = false, floor = Vector3.new(-3, 0, -1.5) },
        { target = "Torso", fist = false, floor = Vector3.new(-1.5, 0, 1.5) },
    }
    for i, hold in holds do
        local chain: Chain = {
            target = hold.target,
            fromFist = hold.fist,
            floor = hold.floor,
            delay = (i - 1) * 0.12,
            links = {},
            beam = nil,
            ends = {},
        }
        if b.chainTemplate == nil then
            local a = newPart("ChainEnd", Vector3.one * 0.2, CFrame.new(), folder)
            local z = newPart("ChainEnd", Vector3.one * 0.2, CFrame.new(), folder)
            a.Transparency = 1
            z.Transparency = 1
            local a0 = Instance.new("Attachment")
            a0.Parent = a
            local a1 = Instance.new("Attachment")
            a1.Parent = z
            local beam = Instance.new("Beam")
            beam.Attachment0 = a0
            beam.Attachment1 = a1
            beam.Color = ColorSequence.new(MAGENTA)
            beam.LightEmission = 1
            beam.LightInfluence = 0
            beam.Width0 = 0.6
            beam.Width1 = 0.35
            beam.FaceCamera = true
            beam.Segments = 1
            beam.Enabled = false
            beam.Parent = a
            chain.beam = beam
            chain.ends = { a, z }
        end
        table.insert(b.chains, chain)
    end
    return b
end

-- Each finger joint's turn (hand space), each finger `closeOf(finger)` of the way into
-- a fist.
local function jointFrames(b: Built, closeOf: (finger: string) -> number): { [string]: CFrame }
    local frames: { [string]: CFrame } = {}
    local function frameOf(name: string): CFrame
        local known = (frames :: { [string]: CFrame? })[name]
        if known ~= nil then
            return known
        end
        local joint = b.joints[name]
        if joint == nil then
            return CFrame.identity
        end
        local own = CFrame.new(joint.pivot)
            * CFrame.fromAxisAngle(joint.axis, joint.angle * closeOf(joint.finger))
            * CFrame.new(-joint.pivot)
        local parent = joint.parent
        local made = if parent ~= nil and b.joints[parent] ~= nil then frameOf(parent) * own else own
        frames[name] = made
        return made
    end
    for name in b.joints do
        frameOf(name)
    end
    return frames
end

-- One chain from `from` to `to`: lengths of links end to end (each stretched a little to
-- fit), or the beam.
local function drawChain(b: Built, chain: Chain, from: Vector3, to: Vector3, fade: number, shown: boolean)
    local beam = chain.beam
    if beam ~= nil then
        beam.Enabled = shown
        if shown then
            chain.ends[1].CFrame = CFrame.new(from)
            chain.ends[2].CFrame = CFrame.new(to)
            beam.Transparency = NumberSequence.new(0.05 + 0.95 * fade)
        end
        return
    end
    local template = b.chainTemplate
    if template == nil then
        return
    end
    local span = to - from
    local length = span.Magnitude
    local count = if shown and length > 0.05 then math.max(1, math.ceil(length / (CHAIN_PIECE * CHAIN_STRETCH))) else 0
    while #chain.links < count do
        local link = template:Clone()
        link.PivotOffset = CFrame.new()
        fixed(link, b.folder)
        table.insert(chain.links, link)
    end
    while #chain.links > count do
        local link = table.remove(chain.links)
        if link ~= nil then
            link:Destroy()
        end
    end
    if count == 0 then
        return
    end
    local along = span.Unit
    local reference = if math.abs(along.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
    local side = along:Cross(reference).Unit
    local turn = CFrame.fromMatrix(Vector3.zero, side, along) * template.CFrame.Rotation
    local piece = length / count
    local size = template.Size
    local stretched = size + b.chainAxis * (b.chainLength * (piece / CHAIN_PIECE - 1))
    for i, link in chain.links do
        local centre = from + along * (piece * (i - 0.5))
        -- Every other piece turned a quarter about the chain, like real links.
        local twist = if i % 2 == 0 then CFrame.fromAxisAngle(along, math.pi / 2) else CFrame.identity
        link.Size = stretched
        link.CFrame = CFrame.new(centre) * twist * turn
        link.Transparency = fade
    end
end

local function destroy(model: Model)
    local b = built[model]
    if b ~= nil then
        built[model] = nil
        b.folder:Destroy()
        b.dim:Destroy()
    end
end

-- This frame of the Warden's reach, `now` (server time) in the Spare ending, or
-- nothing at all otherwise.
function WardenReach.update(model: Model, now: number)
    local spared = model:GetAttribute("State") == "Defeated" and model:GetAttribute("Ending") == "Spare"
    local scene = lion.spare
    local t = now - numberAttribute(model, "EndingAt", now)
    if not spared or t < 0 or t > scene.seconds + 4 then
        destroy(model)
        return
    end
    local layout = WardenReach.layout(model)
    if layout == nil then
        return
    end
    local existing = built[model]
    if existing ~= nil and existing.layout ~= layout then
        destroy(model)
        existing = nil
    end
    local b: Built = if existing ~= nil then existing else build(layout)
    built[model] = b
    local marks = scene.marks
    local closing = marks.banner - 0.4

    -- The room dims and the rift opens, then both go back.
    local open = smooth((t - marks.presence) / 1.8) * (1 - smooth((t - closing) / 2.2))
    b.dim.Brightness = -0.1 * open
    b.dim.Contrast = 0.12 * open
    b.dim.Saturation = -0.4 * open
    b.dim.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromHex("#F2DDE6"), open)
    local rift = smooth((t - marks.presence) / 0.8) * (1 - smooth((t - closing) / 1.6))
    for _, part in b.rift do
        local size = (b.slivers :: { [BasePart]: Vector3? })[part]
        if size ~= nil then
            part.Size = Vector3.new(size.X, size.Y, math.max(size.Z * rift, 0.05))
            part.Transparency = 1 - rift
        else
            local shown = b.riftShown[part] or 0
            part.Transparency = shown + (1 - shown) * (1 - rift)
        end
    end
    b.light.Brightness = 3 * rift
    b.smoke.Rate = if t >= marks.presence and t < closing then 28 else 0

    -- His eyes open just before he speaks, and close once he has what he came for.
    local eyes = smooth((t - marks.presence - 0.5) / 0.6) * (1 - smooth((t - closing) / 0.5))
    for i, eye in b.eyes do
        local size = eye.Size
        eye.Size = Vector3.new(size.X, 0.03 + 0.31 * eyes, size.Z)
        b.eyeLights[i].Brightness = 2 * eyes
    end
    local core = smooth((t - marks.presence - 0.5) / 1.5) * (1 - smooth((t - closing) / 1.2))
    b.core.Transparency = 1 - 0.75 * core
    b.coreLight.Brightness = 2 * core * (0.85 + 0.15 * math.sin(t * 2.4))

    -- The hand: up out of the rift, the fist closing as the chains drag him down, then
    -- back under the floor.
    local rise = smooth((t - (marks.chains - HAND_RISE - 0.2)) / HAND_RISE)
    local pull = smooth((t - marks.drag) / (marks.ash - marks.drag + 1))
    local gone = smooth((t - marks.ash - 1.5) / 2.5)
    local function closeOf(finger: string): number
        local delay = (CLOSE_DELAY :: { [string]: number? })[finger] or 0
        return smooth((t - marks.drag + 0.4 - delay) / FIST_CLOSE)
    end
    local close = closeOf("Index")
    local shake = if t >= marks.drag and t < marks.ash then 0.06 * math.sin(t * 37) else 0
    local hand = layout.hand
        * CFrame.new(shake, -HAND_DEPTH * (1 - rise) - HAND_PULL * pull - HAND_DEPTH * gone, 0)
        * CFrame.Angles(math.rad(8) * pull, 0, 0)
    if #b.pieces > 0 then
        local frames = jointFrames(b, closeOf)
        for _, piece in b.pieces do
            local joint = piece.joint
            local moved = if joint ~= nil then frames[joint] or CFrame.identity else CFrame.identity
            piece.part.CFrame = hand * moved * piece.rel
        end
    end

    -- The chains: lashing out at the "chains" mark, fading once he burns.
    local fade = smooth((t - marks.ash) / 1.5)
    local grip = hand:PointToWorldSpace(GRIP_OPEN:Lerp(GRIP_CLOSED, close))
    for _, chain in b.chains do
        local lash = smooth((t - marks.chains - chain.delay) / LASH_SECONDS)
        local shown = lash > 0 and fade < 1
        local target = partOf(model, chain.target)
        if target == nil then
            drawChain(b, chain, Vector3.zero, Vector3.zero, 1, false)
            continue
        end
        local from = if chain.fromFist
            then grip
            else layout.hand:PointToWorldSpace(chain.floor) - Vector3.new(0, 0.5, 0)
        local to = from:Lerp(target.Position, lash)
        -- A short chain from the floor starts further down, so its links aren't squashed.
        local length = (to - from).Magnitude
        if not chain.fromFist and lash >= 1 and length < CHAIN_SHORTEST and length > 0.05 then
            from -= (to - from).Unit * (CHAIN_SHORTEST - length)
        end
        drawChain(b, chain, from, to, fade, shown)
    end
end

-- Gone with the Lion.
function WardenReach.clear(model: Model)
    destroy(model)
    layouts[model] = nil
end

return WardenReach
