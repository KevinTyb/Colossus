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

local SCAVENGER_NEON = { Core = true, Shell_Cracks = true, Shell_AntennaTip = true, Shell_Glint = true }

-- A joint that holds `part1` exactly where it is now, pivoting at `joint` (in part0's space).
local function motor(name: string, part0: BasePart, part1: BasePart, joint: CFrame)
    local m = Instance.new("Motor6D")
    m.Name = name
    m.Part0 = part0
    m.Part1 = part1
    m.C0 = joint
    m.C1 = part1.CFrame:ToObjectSpace(part0.CFrame * joint)
    m.Parent = part1
end

local function weldTo(parent: BasePart, part: BasePart)
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = parent
    weld.Part1 = part
    weld.Parent = part
end

--[[
    The Scavenger from the Blender art (ServerStorage.Art.Scavenger): Shell with its
    Shell_* children and the Core, and Leg1..Leg6 each with a LegN_Shin. The parts keep
    their art positions around the body centre (the Shell joint sits 0.3 above it) and
    get the same named joints as the greybox, so EnemyAnimator drives them unchanged.
    Returns nil if a required part is missing, so the caller can use the greybox.
]]
function EnemyModels.scavengerFromArt(template: Model, position: Vector3, scale: number): Built?
    local s = scale
    local source = template:Clone()
    local parts: { [string]: BasePart } = {}
    for _, descendant in source:GetDescendants() do
        if descendant:IsA("BasePart") then
            parts[descendant.Name] = descendant
        end
    end
    local required = { "Shell", "Core", "Leg1", "Leg2", "Leg3", "Leg4", "Leg5", "Leg6" }
    for _, name in required do
        if (parts :: { [string]: BasePart? })[name] == nil then
            warn(`[EnemyModels] The Scavenger art is missing {name}; using the greybox instead`)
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
    local centre = CFrame.new(pivots.Shell - Vector3.new(0, 0.3, 0))
    -- Where each part sits relative to the body centre, scaled for this size.
    local relative: { [string]: CFrame } = {}
    for name, part in parts do
        local rel = centre:ToObjectSpace(part.CFrame)
        relative[name] = CFrame.new(rel.Position * s) * rel.Rotation
    end

    local model, root, humanoid = rig("Scavenger", Vector3.new(3, 1, 3) * s, 1.2 * s, position)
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
        if SCAVENGER_NEON[name] then
            part.Material = Enum.Material.Neon
        end
        if name ~= "Core" then
            table.insert(body, part)
        end
    end
    source:Destroy()

    local shell = parts.Shell
    motor("Shell", root, shell, CFrame.new(0, 0.3 * s, 0))
    for name, part in parts do
        if name == "Core" or string.sub(name, 1, 6) == "Shell_" then
            weldTo(shell, part)
        end
    end
    for i = 1, 6 do
        local thigh = parts[`Leg{i}`]
        local hip = centre:PointToObjectSpace(pivots[`Leg{i}`]) * s
        motor(`Leg{i}`, root, thigh, CFrame.new(hip))
        local shin = (parts :: { [string]: BasePart? })[`Leg{i}_Shin`]
        if shin ~= nil then
            weldTo(thigh, shin)
        end
    end

    local core = parts.Core
    glow(core, 10 * s)
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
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

return EnemyModels
