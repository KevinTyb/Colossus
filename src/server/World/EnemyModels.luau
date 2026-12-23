--!strict

--[[
    Greybox enemy models, built from parts until the final art lands.

    Each model is a Humanoid rig: an invisible root part the Humanoid walks, with the
    visible parts attached by Motor6Ds so the clients can animate them (legs, shell,
    arms, head) without uploaded animations. Nothing collides, so enemies never block
    paths; the Humanoid keeps the root at its HipHeight above the ground.

    Every size is built from one design times `scale`. Moving joints are named
    (Leg1..Leg6, Shell, ArmL, ArmR, LegL, LegR, Head) for the client animator.
]]

local Palette = require(script.Parent.Palette)

local EnemyModels = {}

export type Built = { model: Model, root: BasePart, humanoid: Humanoid, core: BasePart, body: { BasePart } }

-- `ellipsoid` draws a stretched sphere (a Ball part is always round).
type PartOptions = { shape: Enum.PartType?, material: Enum.Material?, transparency: number?, ellipsoid: boolean? }

local function makePart(model: Model, name: string, size: Vector3, color: Color3, options: PartOptions?): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.Material = if options ~= nil and options.material ~= nil then options.material else Enum.Material.SmoothPlastic
    if options ~= nil and options.shape ~= nil then
        part.Shape = options.shape
    end
    if options ~= nil and options.transparency ~= nil then
        part.Transparency = options.transparency
    end
    if options ~= nil and options.ellipsoid == true then
        local mesh = Instance.new("SpecialMesh")
        mesh.MeshType = Enum.MeshType.Sphere
        mesh.Parent = part
    end
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Anchored = false
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.Parent = model
    return part
end

-- A part moved by a joint: `joint` is where it pivots (relative to `parent`), and
-- `offset` is where the part's centre sits relative to that pivot.
local function jointed(
    model: Model,
    parent: BasePart,
    jointName: string,
    joint: CFrame,
    name: string,
    size: Vector3,
    offset: CFrame,
    color: Color3,
    options: PartOptions?
): Part
    local part = makePart(model, name, size, color, options)
    part.CFrame = parent.CFrame * joint * offset
    local motor = Instance.new("Motor6D")
    motor.Name = jointName
    motor.Part0 = parent
    motor.Part1 = part
    motor.C0 = joint
    motor.C1 = offset:Inverse()
    motor.Parent = part
    return part
end

-- A part fixed to another part (it follows that part's animation).
local function fixed(
    model: Model,
    parent: BasePart,
    name: string,
    size: Vector3,
    offset: CFrame,
    color: Color3,
    options: PartOptions?
): Part
    local part = makePart(model, name, size, color, options)
    part.CFrame = parent.CFrame * offset
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = parent
    weld.Part1 = part
    weld.Parent = part
    return part
end

local function rig(name: string, rootSize: Vector3, hipHeight: number, position: Vector3): (Model, BasePart, Humanoid)
    local model = Instance.new("Model")
    model.Name = name
    local root = Instance.new("Part")
    root.Name = "HumanoidRootPart"
    root.Size = rootSize
    root.Transparency = 1
    root.CanCollide = false
    root.CanTouch = false
    root.CanQuery = true
    root.CFrame = CFrame.new(position + Vector3.new(0, hipHeight + rootSize.Y / 2, 0))
        * CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
    root.Parent = model
    model.PrimaryPart = root

    local humanoid = Instance.new("Humanoid")
    humanoid.HipHeight = hipHeight
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.Parent = model
    return model, root, humanoid
end

local function glow(core: BasePart, range: number)
    local light = Instance.new("PointLight")
    light.Name = "CoreLight"
    light.Color = Palette.CoreTeal
    light.Range = range
    light.Brightness = 1.5
    light.Shadows = false
    light.Parent = core
end

-- Scavenger: a six-legged beetle-crab with a bowl shell and a teal core (art bible),
-- about 3.5 studs at scale 1. Moss on the shell says it has slept a long time.
function EnemyModels.scavenger(position: Vector3, scale: number): Built
    local s = scale
    local model, root, humanoid = rig("Scavenger", Vector3.new(3, 1, 3) * s, 1.2 * s, position)

    -- The shell pivots on the root so it can bob, look around and rear up.
    local shell = jointed(
        model,
        root,
        "Shell",
        CFrame.new(0, 0.3 * s, 0),
        "Shell",
        Vector3.new(3.6, 1.8, 3.6) * s,
        CFrame.new(0, 0.2 * s, 0),
        Palette.StoneMid,
        { ellipsoid = true, material = Enum.Material.Slate }
    )
    local body: { BasePart } = { shell }
    table.insert(
        body,
        fixed(
            model,
            shell,
            "Rim",
            Vector3.new(0.45, 3.9, 3.9) * s,
            CFrame.new(0, -0.35 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
            Palette.BrassShadow,
            { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal }
        )
    )
    -- Three brass ridge plates over the top of the shell.
    for i = -1, 1 do
        table.insert(
            body,
            fixed(
                model,
                shell,
                "Ridge",
                Vector3.new(0.35, 0.35, 2.6) * s,
                CFrame.new(i * 0.9 * s, 0.75 * s, 0.2 * s) * CFrame.Angles(0, 0, math.rad(-i * 28)),
                Palette.Brass,
                { material = Enum.Material.Metal }
            )
        )
    end
    table.insert(
        body,
        fixed(
            model,
            shell,
            "Moss",
            Vector3.new(1.6, 0.3, 1.3) * s,
            CFrame.new(0.5 * s, 0.85 * s, 0.7 * s) * CFrame.Angles(0, 0, math.rad(-12)),
            Palette.Moss,
            { material = Enum.Material.Grass }
        )
    )
    -- Face: the core is the "eye", with two small glints and two mandibles under it.
    local core = fixed(
        model,
        shell,
        "Core",
        Vector3.new(1, 1, 1) * s,
        CFrame.new(0, 0.05 * s, -1.65 * s),
        Palette.CoreTeal,
        { shape = Enum.PartType.Ball, material = Enum.Material.Neon }
    )
    glow(core, 10 * s)
    for side = -1, 1, 2 do
        table.insert(
            body,
            fixed(
                model,
                shell,
                "Glint",
                Vector3.new(0.3, 0.3, 0.3) * s,
                CFrame.new(side * 0.8 * s, 0.35 * s, -1.55 * s),
                Palette.TealPale,
                { shape = Enum.PartType.Ball, material = Enum.Material.Neon }
            )
        )
        table.insert(
            body,
            fixed(
                model,
                shell,
                "Mandible",
                Vector3.new(0.3, 0.3, 1.1) * s,
                CFrame.new(side * 0.45 * s, -0.5 * s, -1.9 * s) * CFrame.Angles(0, math.rad(side * 25), 0),
                Palette.Ink,
                { material = Enum.Material.Metal }
            )
        )
    end
    -- A bent antenna with a glowing tip.
    local antenna = fixed(
        model,
        shell,
        "Antenna",
        Vector3.new(0.15, 1.4, 0.15) * s,
        CFrame.new(-0.6 * s, 1.3 * s, 0.6 * s) * CFrame.Angles(math.rad(-20), 0, math.rad(15)),
        Palette.Ink,
        { material = Enum.Material.Metal }
    )
    table.insert(body, antenna)
    table.insert(
        body,
        fixed(
            model,
            antenna,
            "AntennaTip",
            Vector3.new(0.3, 0.3, 0.3) * s,
            CFrame.new(0, 0.75 * s, 0),
            Palette.CoreTeal,
            { shape = Enum.PartType.Ball, material = Enum.Material.Neon }
        )
    )

    -- Six legs, each a thigh on a hip joint with a shin fixed to it.
    local index = 0
    for _, row in { -1.1, 0, 1.1 } do
        for side = -1, 1, 2 do
            index += 1
            local hip = CFrame.new(side * 1.5 * s, 0, row * s) * CFrame.Angles(0, math.rad(row * 18 * side), 0)
            local thigh = jointed(
                model,
                root,
                `Leg{index}`,
                hip,
                "Thigh",
                Vector3.new(1.4, 0.32, 0.32) * s,
                CFrame.new(side * 0.6 * s, 0.25 * s, 0) * CFrame.Angles(0, 0, math.rad(side * 25)),
                Palette.Ink,
                { material = Enum.Material.Metal }
            )
            local shin = fixed(
                model,
                thigh,
                "Shin",
                Vector3.new(0.28, 1.4, 0.28) * s,
                CFrame.new(side * 0.6 * s, -0.55 * s, 0) * CFrame.Angles(0, 0, math.rad(-side * 15)),
                Palette.BrassShadow,
                { material = Enum.Material.Metal }
            )
            table.insert(body, thigh)
            table.insert(body, shin)
        end
    end
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
end

-- The imported art for an enemy, if it is in this place (ServerStorage.Art.<name>).
function EnemyModels.template(name: string): Model?
    local art = game:GetService("ServerStorage"):FindFirstChild("Art")
    local template = if art ~= nil then art:FindFirstChild(name) else nil
    if template ~= nil and template:IsA("Model") then
        return template
    end
    return nil
end

-- How to assemble one enemy from its Blender art.
type ArtSpec = {
    name: string,
    rootSize: Vector3,
    hipHeight: number,
    -- The body centre (the root's centre) is this part's origin minus `centreOffset`.
    centreFrom: string,
    centreOffset: Vector3,
    required: { string },
    -- Jointed parts and what they hang from ("root" or a part name). The joint is the
    -- part's own Blender origin, and its name is the part's name, which the animator uses.
    joints: { { part: string, from: string } },
    -- A part fixed straight to the root, if any (the Sentinel's torso).
    fixedToRoot: string?,
    -- What the Core is fixed to.
    coreParent: string,
    neon: { [string]: boolean },
    lightRange: number,
    -- Parts fixed to a named part by the start of their name, checked before the
    -- underscore rule (the Gate Lion's spear and shield go in its hands).
    attach: { { prefix: string, to: string } }?,
    -- If set, the body centre is this high above the art's lowest point (its feet),
    -- instead of `centreOffset` below `centreFrom`'s origin.
    groundToCentre: number?,
}

local SCAVENGER_ART: ArtSpec = {
    name = "Scavenger",
    rootSize = Vector3.new(3, 1, 3),
    hipHeight = 1.2,
    centreFrom = "Shell",
    centreOffset = Vector3.new(0, 0.3, 0),
    required = { "Shell", "Core", "Leg1", "Leg2", "Leg3", "Leg4", "Leg5", "Leg6" },
    joints = {
        { part = "Shell", from = "root" },
        { part = "Leg1", from = "root" },
        { part = "Leg2", from = "root" },
        { part = "Leg3", from = "root" },
        { part = "Leg4", from = "root" },
        { part = "Leg5", from = "root" },
        { part = "Leg6", from = "root" },
    },
    fixedToRoot = nil,
    coreParent = "Shell",
    neon = { Core = true, Shell_Cracks = true, Shell_AntennaTip = true, Shell_Glint = true },
    lightRange = 10,
}

local SENTINEL_ART: ArtSpec = {
    name = "Sentinel",
    rootSize = Vector3.new(4, 4, 3),
    hipHeight = 3.5,
    centreFrom = "Torso",
    centreOffset = Vector3.new(0, 1.5, 0),
    required = { "Torso", "Core", "Head", "ArmL", "ArmR", "LegL", "LegR" },
    joints = {
        { part = "Head", from = "Torso" },
        { part = "ArmL", from = "Torso" },
        { part = "ArmR", from = "Torso" },
        { part = "LegL", from = "Torso" },
        { part = "LegR", from = "Torso" },
    },
    fixedToRoot = "Torso",
    coreParent = "Torso",
    neon = { Core = true, Head_Visor = true, Torso_Cracks = true },
    lightRange = 14,
}

local function weldTo(parent: BasePart, part: BasePart)
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = parent
    weld.Part1 = part
    weld.Parent = part
end

-- A joint that holds `part1` exactly where it is now and pivots at `jointWorld`.
local function motorAt(name: string, part0: BasePart, part1: BasePart, jointWorld: CFrame)
    local m = Instance.new("Motor6D")
    m.Name = name
    m.Part0 = part0
    m.Part1 = part1
    m.C0 = part0.CFrame:ToObjectSpace(jointWorld)
    m.C1 = part1.CFrame:ToObjectSpace(jointWorld)
    m.Parent = part1
end

--[[
    Builds an enemy from its imported art. The parts keep their art positions around the
    body centre, scaled for this size, and get the same named joints as the greybox, so
    EnemyAnimator drives them unchanged. Any other part fixes to its owner by name prefix
    (Shell_Moss to Shell, Leg3_Shin to Leg3, ArmR_Fist to ArmR). Returns nil if a required
    part is missing, so the caller can use the greybox.
]]
local function fromArt(spec: ArtSpec, template: Model, position: Vector3, s: number): Built?
    local source = template:Clone()
    local parts: { [string]: BasePart } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") then
            parts[descendant.Name] = descendant
        end
    end
    local find = parts :: { [string]: BasePart? }
    for _, name in spec.required do
        if find[name] == nil then
            warn(`[EnemyModels] The {spec.name} art is missing {name}; using the greybox instead`)
            source:Destroy()
            return nil
        end
    end

    -- Pivots are the Blender origins. Drop any rotation the importer baked into them.
    local pivots: { [string]: Vector3 } = {}
    for name, part in parts do
        part.PivotOffset = CFrame.new(part.PivotOffset.Position)
        pivots[name] = part:GetPivot().Position
    end
    -- The body centre, turned so the Core is in front (-Z, the way the Humanoid walks).
    -- The importer can bring a model in facing backwards; this puts it right either way.
    local centre = CFrame.new(pivots[spec.centreFrom] - spec.centreOffset)
    local groundToCentre = spec.groundToCentre
    if groundToCentre ~= nil then
        -- The ground is under the feet (other pieces, like the Lion's hanging flail, can
        -- reach lower in the rest pose).
        local lowest = math.huge
        for name, part in parts do
            if string.sub(name, 1, 4) == "Foot" then
                lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2)
            end
        end
        if lowest == math.huge then
            for _, part in parts do
                lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2)
            end
        end
        local from = pivots[spec.centreFrom]
        centre = CFrame.new(from.X, lowest + groundToCentre, from.Z)
    end
    if centre:PointToObjectSpace(pivots.Core).Z > 0 then
        centre *= CFrame.Angles(0, math.pi, 0)
    end
    local relative: { [string]: CFrame } = {}
    for name, part in parts do
        local rel = centre:ToObjectSpace(part.CFrame)
        relative[name] = CFrame.new(rel.Position * s) * rel.Rotation
    end

    local model, root, humanoid = rig(spec.name, spec.rootSize * s, spec.hipHeight * s, position)
    local body: { BasePart } = {}
    for name, part in parts do
        part.Parent = model
        part.Anchored = false
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.Size *= s
        part.CFrame = root.CFrame * relative[name]
        if spec.neon[name] then
            part.Material = Enum.Material.Neon
        end
        if name ~= "Core" then
            table.insert(body, part)
        end
    end
    source:Destroy()

    local placed: { [string]: boolean } = {}
    local fixedRoot = spec.fixedToRoot
    if fixedRoot ~= nil then
        weldTo(root, parts[fixedRoot])
        placed[fixedRoot] = true
    end
    for _, joint in spec.joints do
        local part1 = find[joint.part]
        local part0 = if joint.from == "root" then root else find[joint.from]
        -- Optional joints (the flail's chain) are skipped when the art has no such piece.
        if part0 ~= nil and part1 ~= nil then
            local jointWorld = root.CFrame * CFrame.new(centre:PointToObjectSpace(pivots[joint.part]) * s)
            motorAt(joint.part, part0, part1, jointWorld)
            placed[joint.part] = true
        end
    end
    for name, part in parts do
        if not placed[name] then
            local owner = if name == "Core" then spec.coreParent else string.match(name, "^([^_]+)_")
            local rules = spec.attach
            if rules ~= nil then
                for _, rule in rules do
                    if string.sub(name, 1, #rule.prefix) == rule.prefix then
                        owner = rule.to
                        break
                    end
                end
            end
            local parent = if owner ~= nil then find[owner] else nil
            weldTo(parent or parts[spec.centreFrom], part)
        end
    end

    local core = parts.Core
    glow(core, spec.lightRange * s)
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
end

-- The Scavenger from ServerStorage.Art.Scavenger: Shell (with Shell_* and the Core) and
-- Leg1..Leg6 each with a LegN_Shin.
function EnemyModels.scavengerFromArt(template: Model, position: Vector3, scale: number): Built?
    return fromArt(SCAVENGER_ART, template, position, scale)
end

-- The Sentinel from ServerStorage.Art.Sentinel: a fixed Torso (with Torso_* and the Core),
-- and Head, ArmL, ArmR, LegL, LegR each with their own pieces.
function EnemyModels.sentinelFromArt(template: Model, position: Vector3, scale: number): Built?
    return fromArt(SENTINEL_ART, template, position, scale)
end

-- Sentinel: an 11-stud stone-and-metal golem around a glowing core (art bible).
function EnemyModels.sentinel(position: Vector3, scale: number): Built
    local s = scale
    local model, root, humanoid = rig("Sentinel", Vector3.new(4, 4, 3) * s, 3.5 * s, position)
    local torso = fixed(model, root, "Torso", Vector3.new(6, 5, 4) * s, CFrame.new(0, 1.5 * s, 0), Palette.StoneMid, {
        material = Enum.Material.Slate,
    })
    local head = jointed(
        model,
        torso,
        "Head",
        CFrame.new(0, 2.5 * s, 0),
        "Head",
        Vector3.new(2.6, 2, 2.6) * s,
        CFrame.new(0, 1 * s, 0),
        Palette.StoneShadow,
        { material = Enum.Material.Slate }
    )
    local visor = fixed(
        model,
        head,
        "Visor",
        Vector3.new(1.8, 0.4, 0.3) * s,
        CFrame.new(0, 0.1 * s, -1.3 * s),
        Palette.CoreTeal,
        { material = Enum.Material.Neon }
    )
    local core = fixed(
        model,
        torso,
        "Core",
        Vector3.new(1.6, 1.6, 1.6) * s,
        CFrame.new(0, 0.3 * s, -2 * s),
        Palette.CoreTeal,
        { shape = Enum.PartType.Ball, material = Enum.Material.Neon }
    )
    glow(core, 14 * s)
    local body: { BasePart } = { torso, head, visor }
    for side = -1, 1, 2 do
        local sideName = if side < 0 then "L" else "R"
        local arm = jointed(
            model,
            torso,
            `Arm{sideName}`,
            CFrame.new(side * 3.6 * s, 1.8 * s, 0),
            "Arm",
            Vector3.new(1.6, 5, 1.6) * s,
            CFrame.new(side * 0.3 * s, -2.3 * s, 0),
            Palette.StoneShadow,
            { material = Enum.Material.Slate }
        )
        table.insert(body, arm)
        table.insert(
            body,
            fixed(
                model,
                arm,
                "Fist",
                Vector3.new(2.2, 2, 2.2) * s,
                CFrame.new(0, -2.8 * s, 0),
                Palette.BrassShadow,
                { material = Enum.Material.Metal }
            )
        )
        table.insert(
            body,
            fixed(
                model,
                torso,
                "Pauldron",
                Vector3.new(2.4, 1, 2.6) * s,
                CFrame.new(side * 3.4 * s, 2.6 * s, 0) * CFrame.Angles(0, 0, math.rad(-side * 15)),
                Palette.Brass,
                { material = Enum.Material.Metal }
            )
        )
        table.insert(
            body,
            jointed(
                model,
                torso,
                `Leg{sideName}`,
                CFrame.new(side * 1.5 * s, -2.5 * s, 0),
                "Leg",
                Vector3.new(1.8, 3.5, 1.8) * s,
                CFrame.new(0, -1.7 * s, 0),
                Palette.BrassShadow,
                { material = Enum.Material.Metal }
            )
        )
    end
    table.insert(
        body,
        fixed(
            model,
            torso,
            "Moss",
            Vector3.new(2.6, 0.4, 2) * s,
            CFrame.new(-1.2 * s, 2.6 * s, 0.4 * s),
            Palette.Moss,
            { material = Enum.Material.Grass }
        )
    )
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
end

--[[
    The Gate Lion (M4 mini boss, docs 13-Gate-Lion.md): a man-lion 16 studs tall,
    once the Restorers' Gatekeeper. Its joints are named like the Blender pieces
    (Pelvis, Torso, Head, Jaw, UpperArmL, ForearmL, HandL, ThighL, ShinL, FootL and the
    same on the right, Tail), so the client's BossAnimator poses the greybox and the
    final art the same way: on all fours as a beast, or upright.
]]

local LION_ROOT_SIZE = Vector3.new(6, 5, 6)
local LION_HIP_HEIGHT = 7
-- The root's centre above the ground between its feet.
local LION_CENTRE = LION_HIP_HEIGHT + LION_ROOT_SIZE.Y / 2

local LION_ART: ArtSpec = {
    name = "GateLion",
    rootSize = LION_ROOT_SIZE,
    hipHeight = LION_HIP_HEIGHT,
    centreFrom = "Pelvis",
    centreOffset = Vector3.zero,
    required = {
        "Pelvis",
        "Torso",
        "Head",
        "Jaw",
        "Core",
        "UpperArmL",
        "UpperArmR",
        "ForearmL",
        "ForearmR",
        "HandL",
        "HandR",
        "ThighL",
        "ThighR",
        "ShinL",
        "ShinR",
        "FootL",
        "FootR",
        "Tail",
        "Spear",
        "Shield",
    },
    joints = {
        { part = "Pelvis", from = "root" },
        { part = "Torso", from = "Pelvis" },
        { part = "Head", from = "Torso" },
        { part = "Jaw", from = "Head" },
        { part = "UpperArmL", from = "Torso" },
        { part = "UpperArmR", from = "Torso" },
        { part = "ForearmL", from = "UpperArmL" },
        { part = "ForearmR", from = "UpperArmR" },
        { part = "HandL", from = "ForearmL" },
        { part = "HandR", from = "ForearmR" },
        { part = "ThighL", from = "Pelvis" },
        { part = "ThighR", from = "Pelvis" },
        { part = "ShinL", from = "ThighL" },
        { part = "ShinR", from = "ThighR" },
        { part = "FootL", from = "ShinL" },
        { part = "FootR", from = "ShinR" },
        { part = "Tail", from = "Pelvis" },
        -- The brows frown in the phase change (skipped if the art has none).
        { part = "BrowL", from = "Head" },
        { part = "BrowR", from = "Head" },
    },
    fixedToRoot = nil,
    coreParent = "Torso",
    neon = { Core = true, Core_Corruption = true, Head_Eyes = true, Mace_Embers = true },
    lightRange = 18,
    attach = {
        { prefix = "Spear", to = "HandR" },
        { prefix = "ShieldShard", to = "ForearmL" },
        { prefix = "Shield", to = "ForearmL" },
        -- Phase 2's burning mace sits in the same grip as the spear.
        { prefix = "Mace", to = "HandR" },
    },
    groundToCentre = LION_CENTRE,
}

local EMBER = Color3.fromHex("#FF7A2E")

-- The Gate Lion from ServerStorage.Art.GateLion (Blender pieces named as above).
function EnemyModels.gateLionFromArt(template: Model, position: Vector3): Built?
    local made = fromArt(LION_ART, template, position, 1)
    if made ~= nil then
        -- The glowing pieces are plain colour in the art: the Core keeps a little of the
        -- old teal, the Warden's magenta glows in the eyes and through every crack, and
        -- the mace burns orange.
        for _, part in made.model:GetDescendants() do
            if not part:IsA("BasePart") then
                continue
            end
            local name = part.Name
            local color: Color3? = nil
            if name == "Core" then
                color = Palette.CoreTeal
            elseif name == "Core_Corruption" or name == "Head_Eyes" or string.sub(name, -6) == "_Veins" then
                color = Palette.CorruptMagenta
            elseif name == "Mace_Embers" then
                color = EMBER
            end
            if color ~= nil then
                part.Material = Enum.Material.Neon
                part.Color = color
                for _, child in part:GetChildren() do
                    if child:IsA("SurfaceAppearance") then
                        child:Destroy()
                    end
                end
            end
        end
        local light = made.core:FindFirstChild("CoreLight")
        if light ~= nil and light:IsA("PointLight") then
            light.Color = Palette.CorruptMagenta
        end
    end
    return made
end

-- True for the Lion's pieces that are neither body nor hide: the weapons, the Core and
-- the hidden cut faces, which the body swap leaves alone.
local function outsideForms(name: string): boolean
    return string.sub(name, 1, 4) == "Core"
        or string.sub(name, 1, 4) == "Mace"
        or string.sub(name, 1, 5) == "Spear"
        or string.sub(name, 1, 5) == "Flail"
        or string.sub(name, 1, 11) == "ShieldShard"
        or string.sub(name, -7) == "NeckCut"
end

--[[
    Phase 2's burned body (ServerStorage.Art.GateLionBurned: every piece named
    B_<bone>, B_<bone>_<detail>, with the Lion's own pivots). Each piece is welded to the
    bone it rides on, hidden until the phase change. The Lion's own pieces are marked
    Form = "Beast" and the new ones Form = "Burned", each with the see-through it should
    have when shown (Shown), so BossService can swap the two. Returns how many pieces
    were added (0 if the art doesn't fit).
]]
function EnemyModels.addBurnedForm(made: Built, template: Model): number
    local source = template:Clone()
    local parts: { [string]: BasePart } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, 2) == "B_" then
            parts[descendant.Name] = descendant
        end
    end
    local find = parts :: { [string]: BasePart? }
    local pelvis = find.B_Pelvis
    if pelvis == nil then
        warn("[EnemyModels] The GateLionBurned art has no B_Pelvis; phase 2 keeps the first body")
        source:Destroy()
        return 0
    end
    local pivots: { [string]: Vector3 } = {}
    for name, part in parts do
        part.PivotOffset = CFrame.new(part.PivotOffset.Position)
        pivots[name] = part:GetPivot().Position
    end
    local bones: { [string]: BasePart } = {}
    for _, descendant in made.model:GetDescendants() do
        if descendant:IsA("BasePart") and descendant ~= made.root then
            bones[descendant.Name] = descendant
            if not outsideForms(descendant.Name) then
                descendant:SetAttribute("Form", "Beast")
                descendant:SetAttribute("Shown", descendant.Transparency)
            end
        end
    end
    -- The two bodies share their pivots, so the burned pelvis goes where the Lion's is
    -- (still at rest here), turned so the face is in front (-Z) and the tail behind,
    -- the way the importer may have flipped it.
    local optional = pivots :: { [string]: Vector3? }
    local centre = CFrame.new(pivots.B_Pelvis)
    local head, tail = optional.B_Head, optional.B_Tail
    local front = if head ~= nil and tail ~= nil then head - tail elseif tail ~= nil then pivots.B_Pelvis - tail else nil
    if front ~= nil and front.Z > 0 then
        centre *= CFrame.Angles(0, math.pi, 0)
    end
    local pelvisBone = (bones :: { [string]: BasePart? }).Pelvis
    local anchor = if pelvisBone ~= nil
        then CFrame.new(pelvisBone:GetPivot().Position) * made.root.CFrame.Rotation
        else made.root.CFrame * CFrame.new(0, pivots.B_Pelvis.Y - LION_CENTRE, 0)

    local findBone = bones :: { [string]: BasePart? }
    local count = 0
    for name, part in parts do
        local relative = centre:ToObjectSpace(part.CFrame)
        part.Parent = made.model
        part.Anchored = false
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.CFrame = anchor * relative
        local color: Color3? = nil
        if string.sub(name, -7) == "_Embers" then
            color = EMBER
        elseif string.sub(name, -6) == "_Veins" or name == "B_Head_Eyes" then
            color = Palette.CorruptMagenta
        end
        if color ~= nil then
            part.Material = Enum.Material.Neon
            part.Color = color
            for _, child in part:GetChildren() do
                if child:IsA("SurfaceAppearance") then
                    child:Destroy()
                end
            end
        end
        local owner = string.match(name, "^B_([^_]+)")
        local bone = if owner ~= nil then findBone[owner] else nil
        weldTo(bone or bones.Pelvis or made.root, part)
        -- The cut faces stay hidden until the beheading; the rest wait for the swap.
        if string.sub(name, -7) ~= "NeckCut" then
            part:SetAttribute("Form", "Burned")
            part:SetAttribute("Shown", part.Transparency)
        end
        part.Transparency = 1
        count += 1
    end
    source:Destroy()
    return count
end

-- One greybox bone: `joint` is where it pivots and `centre` where the part sits, both
-- from the ground between the feet (front -Z), in the rest pose (standing).
local function bone(
    model: Model,
    root: BasePart,
    parent: BasePart,
    name: string,
    joint: Vector3,
    centre: Vector3,
    size: Vector3,
    color: Color3,
    material: Enum.Material
): Part
    local lift = Vector3.new(0, LION_CENTRE, 0)
    local part = makePart(model, name, size, color, { material = material })
    part.CFrame = root.CFrame * CFrame.new(centre - lift)
    motorAt(name, parent, part, root.CFrame * CFrame.new(joint - lift))
    return part
end

-- A greybox piece fixed to a bone, placed from the ground like the bones.
local function piece(
    model: Model,
    root: BasePart,
    parent: BasePart,
    name: string,
    centre: Vector3,
    size: Vector3,
    color: Color3,
    material: Enum.Material
): Part
    local part = makePart(model, name, size, color, { material = material })
    part.CFrame = root.CFrame * CFrame.new(centre - Vector3.new(0, LION_CENTRE, 0))
    weldTo(parent, part)
    return part
end

-- The greybox Gate Lion, until the Blender art is imported.
function EnemyModels.gateLion(position: Vector3): Built
    local model, root, humanoid = rig("GateLion", LION_ROOT_SIZE, LION_HIP_HEIGHT, position)
    root.CFrame = CFrame.new(root.Position)
    local stone = Palette.StoneMid
    local dark = Palette.StoneShadow
    local bronze = Palette.Brass
    local slate = Enum.Material.Slate
    local metal = Enum.Material.Metal
    local cloth = Enum.Material.Fabric
    local body: { BasePart } = {}
    local function add(part: BasePart): BasePart
        table.insert(body, part)
        return part
    end

    local pelvis = add(
        bone(
            model,
            root,
            root,
            "Pelvis",
            Vector3.new(0, 7.6, 0),
            Vector3.new(0, 7.4, 0.1),
            Vector3.new(4.2, 2.2, 2.6),
            dark,
            slate
        )
    )
    local torso = add(
        bone(
            model,
            root,
            pelvis,
            "Torso",
            Vector3.new(0, 8.4, 0),
            Vector3.new(0, 10.8, -0.2),
            Vector3.new(5.4, 5, 3.4),
            stone,
            slate
        )
    )
    local head = add(
        bone(
            model,
            root,
            torso,
            "Head",
            Vector3.new(0, 13.3, -0.8),
            Vector3.new(0, 14.3, -1.6),
            Vector3.new(3, 2.8, 3.2),
            stone,
            slate
        )
    )
    add(
        bone(
            model,
            root,
            head,
            "Jaw",
            Vector3.new(0, 13.6, -2.2),
            Vector3.new(0, 13.2, -3.1),
            Vector3.new(1.6, 0.6, 1.8),
            dark,
            slate
        )
    )
    add(piece(model, root, head, "Head_Mane", Vector3.new(0, 14.1, -0.5), Vector3.new(4.8, 4.6, 3.4), dark, slate))
    add(piece(model, root, head, "Head_Muzzle", Vector3.new(0, 13.9, -3.4), Vector3.new(1.8, 1.3, 1.6), stone, slate))
    local eyes = piece(
        model,
        root,
        head,
        "Head_Eyes",
        Vector3.new(0, 14.75, -3.22),
        Vector3.new(2, 0.3, 0.2),
        Palette.CorruptMagenta,
        Enum.Material.Neon
    )
    add(eyes)
    local core = piece(
        model,
        root,
        torso,
        "Core",
        Vector3.new(0, 11.2, -1.95),
        Vector3.new(1.3, 1.3, 0.6),
        Palette.CoreTeal,
        Enum.Material.Neon
    )
    add(
        piece(
            model,
            root,
            torso,
            "Torso_Corruption",
            Vector3.new(0.5, 11, -1.92),
            Vector3.new(1.6, 1.8, 0.5),
            Palette.CorruptMagenta,
            Enum.Material.Neon
        )
    )
    add(piece(model, root, torso, "Torso_Collar", Vector3.new(0, 13.1, -0.6), Vector3.new(3.4, 0.8, 3), bronze, metal))
    add(
        piece(
            model,
            root,
            torso,
            "Torso_Cloak",
            Vector3.new(0, 10.2, 1.75),
            Vector3.new(5.6, 6.2, 0.4),
            Palette.Ink,
            cloth
        )
    )
    add(
        piece(
            model,
            root,
            pelvis,
            "Pelvis_Tabard",
            Vector3.new(0, 6.3, -1.45),
            Vector3.new(2.6, 3.2, 0.3),
            Palette.Ink,
            cloth
        )
    )

    for side = -1, 1, 2 do
        local letter = if side < 0 then "L" else "R"
        local upper = add(
            bone(
                model,
                root,
                torso,
                `UpperArm{letter}`,
                Vector3.new(side * 3.2, 12.4, -0.2),
                Vector3.new(side * 3.4, 10.6, -0.3),
                Vector3.new(1.6, 3.6, 1.6),
                stone,
                slate
            )
        )
        local fore = add(
            bone(
                model,
                root,
                upper,
                `Forearm{letter}`,
                Vector3.new(side * 3.5, 8.8, -0.4),
                Vector3.new(side * 3.6, 7.1, -0.5),
                Vector3.new(1.4, 3.4, 1.4),
                stone,
                slate
            )
        )
        local hand = add(
            bone(
                model,
                root,
                fore,
                `Hand{letter}`,
                Vector3.new(side * 3.7, 5.4, -0.6),
                Vector3.new(side * 3.7, 4.6, -0.8),
                Vector3.new(1.5, 1.6, 1.7),
                dark,
                slate
            )
        )
        add(
            piece(
                model,
                root,
                fore,
                `Forearm{letter}_Bracer`,
                Vector3.new(side * 3.6, 7.6, -0.5),
                Vector3.new(1.6, 1.6, 1.6),
                bronze,
                metal
            )
        )
        local thigh = add(
            bone(
                model,
                root,
                pelvis,
                `Thigh{letter}`,
                Vector3.new(side * 1.4, 7, 0.2),
                Vector3.new(side * 1.4, 5.6, -0.4),
                Vector3.new(1.9, 3.2, 1.9),
                stone,
                slate
            )
        )
        local shin = add(
            bone(
                model,
                root,
                thigh,
                `Shin{letter}`,
                Vector3.new(side * 1.4, 4.2, -1),
                Vector3.new(side * 1.4, 2.9, -0.1),
                Vector3.new(1.4, 3, 1.4),
                dark,
                slate
            )
        )
        add(
            bone(
                model,
                root,
                shin,
                `Foot{letter}`,
                Vector3.new(side * 1.4, 1.5, 0.9),
                Vector3.new(side * 1.4, 0.5, -0.2),
                Vector3.new(1.6, 1, 2.6),
                dark,
                slate
            )
        )
        if side > 0 then
            -- The spear in the right hand, carried forward and low.
            add(
                piece(
                    model,
                    root,
                    hand,
                    "Spear",
                    Vector3.new(3.7, 4.8, -4),
                    Vector3.new(0.35, 0.35, 18),
                    Palette.BrassShadow,
                    metal
                )
            )
            add(
                piece(
                    model,
                    root,
                    hand,
                    "Spear_Tip",
                    Vector3.new(3.7, 4.8, -14),
                    Vector3.new(0.9, 0.25, 2.2),
                    bronze,
                    metal
                )
            )
        else
            -- The shield strapped to the left forearm, facing out.
            add(
                piece(
                    model,
                    root,
                    fore,
                    "Shield",
                    Vector3.new(-4.7, 7.2, -0.7),
                    Vector3.new(0.5, 5.4, 4.2),
                    bronze,
                    metal
                )
            )
        end
    end
    add(
        bone(
            model,
            root,
            pelvis,
            "Tail",
            Vector3.new(0, 7.4, 1.3),
            Vector3.new(0, 6.6, 3.6),
            Vector3.new(0.8, 0.8, 5),
            dark,
            slate
        )
    )

    glow(core, 18)
    local light = core:FindFirstChild("CoreLight")
    if light ~= nil and light:IsA("PointLight") then
        -- Half taken by the Warden: the light is his.
        light.Color = Palette.CorruptMagenta
    end
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
end

return EnemyModels
