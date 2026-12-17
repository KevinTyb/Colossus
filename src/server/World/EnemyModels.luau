--!strict

--[[
    Greybox enemy models, built from parts until the final art lands.

    Each model is a Humanoid rig: an invisible root part the Humanoid walks, with
    the visible parts welded to it. Nothing collides, so enemies never block paths;
    the Humanoid keeps the root at its HipHeight above the ground. The core part is
    named "Core" so the server can flash it for the wind-up telegraph.
]]

local Palette = require(script.Parent.Palette)

local EnemyModels = {}

export type Built = { model: Model, root: BasePart, humanoid: Humanoid, core: BasePart, body: { BasePart } }

local function weldPart(
    model: Model,
    root: BasePart,
    name: string,
    size: Vector3,
    offset: CFrame,
    color: Color3,
    options: { shape: Enum.PartType?, material: Enum.Material? }?
): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = root.CFrame * offset
    part.Color = color
    part.Material = if options ~= nil and options.material ~= nil then options.material else Enum.Material.SmoothPlastic
    if options ~= nil and options.shape ~= nil then
        part.Shape = options.shape
    end
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Anchored = false
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.Parent = model
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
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

-- Scavenger: a 3.5-stud six-legged beetle-crab with a bowl shell and a teal core (art bible).
function EnemyModels.scavenger(position: Vector3): Built
    local model, root, humanoid = rig("Scavenger", Vector3.new(3, 1, 3), 1.2, position)
    local shell = weldPart(
        model,
        root,
        "Shell",
        Vector3.new(3.6, 1.8, 3.6),
        CFrame.new(0, 0.5, 0),
        Palette.StoneMid,
        { shape = Enum.PartType.Ball, material = Enum.Material.Slate }
    )
    local rim = weldPart(
        model,
        root,
        "Rim",
        Vector3.new(0.4, 3.8, 3.8),
        CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
        Palette.BrassShadow,
        {
            shape = Enum.PartType.Cylinder,
            material = Enum.Material.Metal,
        }
    )
    local core = weldPart(
        model,
        root,
        "Core",
        Vector3.new(1, 1, 1),
        CFrame.new(0, 0.6, -1.5),
        Palette.CoreTeal,
        { shape = Enum.PartType.Ball, material = Enum.Material.Neon }
    )
    local body: { BasePart } = { shell, rim }
    for side = -1, 1, 2 do
        for i = -1, 1 do
            local leg = weldPart(
                model,
                root,
                "Leg",
                Vector3.new(1.6, 0.3, 0.3),
                CFrame.new(side * 1.9, -0.3, i * 1.1) * CFrame.Angles(0, math.rad(i * 20 * side), math.rad(-side * 35)),
                Palette.Ink,
                { material = Enum.Material.Metal }
            )
            table.insert(body, leg)
        end
    end
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
end

-- Sentinel: an 11-stud stone-and-metal golem around a glowing core (art bible).
function EnemyModels.sentinel(position: Vector3): Built
    local model, root, humanoid = rig("Sentinel", Vector3.new(4, 4, 3), 3.5, position)
    local torso = weldPart(model, root, "Torso", Vector3.new(6, 5, 4), CFrame.new(0, 1.5, 0), Palette.StoneMid, {
        material = Enum.Material.Slate,
    })
    local head = weldPart(model, root, "Head", Vector3.new(2.6, 2, 2.6), CFrame.new(0, 5, 0), Palette.StoneShadow, {
        material = Enum.Material.Slate,
    })
    local core = weldPart(
        model,
        root,
        "Core",
        Vector3.new(1.6, 1.6, 1.6),
        CFrame.new(0, 1.8, -2),
        Palette.CoreTeal,
        { shape = Enum.PartType.Ball, material = Enum.Material.Neon }
    )
    local body: { BasePart } = { torso, head }
    for side = -1, 1, 2 do
        table.insert(
            body,
            weldPart(model, root, "Arm", Vector3.new(1.6, 5, 1.6), CFrame.new(side * 4, 0.5, 0), Palette.StoneShadow, {
                material = Enum.Material.Slate,
            })
        )
        table.insert(
            body,
            weldPart(
                model,
                root,
                "Leg",
                Vector3.new(1.8, 3.5, 1.8),
                CFrame.new(side * 1.5, -3.2, 0),
                Palette.BrassShadow,
                {
                    material = Enum.Material.Metal,
                }
            )
        )
    end
    return { model = model, root = root, humanoid = humanoid, core = core, body = body }
end

return EnemyModels
