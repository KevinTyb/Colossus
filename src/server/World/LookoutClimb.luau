--!strict

--[[
    The climb to the Broken Observatory on the northern ridge, so reaching it is a
    small adventure instead of a flight of steps:

    1. A timber boardwalk runs up along the south face of a rock bluff, in two ramps
       with a landing between them.
    2. From the second landing, a rope ladder climbs the bluff's west face.
    3. On top, a rope bridge crosses a cleft to the spire the observatory stands on.

    The bluff is Terrain rock on the 4-stud voxel grid (tops at 24); every stone pad and
    deck sits a stud or more above it so no surface lies level with the terrain (that
    flickers). With the Valley art kit the boardwalk, landings, ladder and bridge are
    its meshes (an invisible truss makes the ladder climbable); without it, plain
    timber parts stand in. Offsets are from `origin`, which must be on the 4-stud grid.
]]

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Trails = require(script.Parent.Trails)

local LookoutClimb = {}

local KIT = Trails.KitName
local TERRAIN_TOP = 24
local PAD_TOP = 25
local PLATFORM_TOP = 25.5
-- Where the boardwalk runs (its centre line), along the bluff's south face.
local WALK_Z = 13
local WALK_WIDTH = 6

-- Where the trail should end: the foot of the first ramp.
LookoutClimb.FOOT = Vector3.new(34, 0, WALK_Z)

local function wood(): Build.PartOptions
    return { material = Enum.Material.WoodPlanks }
end

-- A ground frame at `position` with a kit prop's front (+Z) pointing along `direction`.
local function along(position: Vector3, direction: Vector3): CFrame
    return CFrame.lookAt(position, position - direction)
end

local function buildBluff(origin: Vector3)
    local terrain = workspace.Terrain
    terrain:SetMaterialColor(Enum.Material.Rock, Palette.StoneShadow)
    local function block(x0: number, x1: number, z0: number, z1: number, top: number, material: Enum.Material)
        local size = Vector3.new(x1 - x0, top + 4, z1 - z0)
        local centre = origin + Vector3.new((x0 + x1) / 2, (top - 4) / 2, (z0 + z1) / 2)
        terrain:FillBlock(CFrame.new(centre), size, material)
    end
    -- West bluff (ladder side), the observatory spire, and a taller back wall joining
    -- them behind the cleft.
    block(-28, -8, -28, 8, TERRAIN_TOP, Enum.Material.Rock)
    block(8, 28, -32, 4, TERRAIN_TOP, Enum.Material.Rock)
    block(-28, 28, -44, -28, 32, Enum.Material.Rock)
    -- Crags along the back so the skyline isn't flat.
    for _, crag in
        {
            { at = Vector3.new(-20, 30, -40), radius = 9 },
            { at = Vector3.new(0, 36, -42), radius = 11 },
            { at = Vector3.new(22, 32, -38), radius = 8 },
            { at = Vector3.new(30, 20, -24), radius = 7 },
        }
    do
        terrain:FillBall(origin + crag.at, crag.radius, Enum.Material.Rock)
    end
end

-- A plank ramp from `from` to `to` (deck heights in their Y), on posts.
local function plainRamp(from: Vector3, to: Vector3, parent: Instance)
    local length = (to - from).Magnitude
    local middle = (from + to) / 2
    local deck = CFrame.lookAt(middle, to)
    Build.part(
        "Deck",
        Vector3.new(WALK_WIDTH, 0.6, length),
        deck * CFrame.new(0, -0.3, 0),
        Palette.Timber,
        parent,
        wood()
    )
    local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
    local right = Vector3.new(flat.Z, 0, -flat.X).Unit
    for t = 0, 1, 0.5 do
        local spot = from:Lerp(to, t)
        for _, side in { -1, 1 } do
            local base = spot + right * side * (WALK_WIDTH / 2 - 0.4)
            local height = base.Y + 3.2
            Build.part(
                "Post",
                Vector3.new(0.6, height, 0.6),
                CFrame.new(base.X, height / 2, base.Z),
                Palette.Timber,
                parent,
                { material = Enum.Material.Wood }
            )
        end
    end
    -- A rope rail on the open (valley) side.
    Build.part(
        "Rail",
        Vector3.new(0.3, 0.3, length),
        deck * CFrame.new(WALK_WIDTH / 2 - 0.4, 2.9, 0),
        Palette.BrassShadow,
        parent,
        { material = Enum.Material.Fabric, canCollide = false }
    )
end

-- A boardwalk ramp rising `rise` over its run from `from` to `to` (on the ground plane).
local function ramp(from: Vector3, to: Vector3, parent: Instance)
    local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
    local size = Kit.size(KIT, "VV_Valley_Boardwalk_Ramp")
    if size ~= nil then
        -- The kit ramp rises 6 over its length from -Z to +Z; stretch it to this run.
        local base = Vector3.new((from.X + to.X) / 2, from.Y, (from.Z + to.Z) / 2)
        local scale = Vector3.new(WALK_WIDTH / size.X, (to.Y - from.Y) / 6, flat.Magnitude / size.Z)
        Kit.place(KIT, "VV_Valley_Boardwalk_Ramp", "Ramp", along(base, flat.Unit), scale, parent)
        return
    end
    plainRamp(from, to, parent)
end

-- A flat landing with its deck top at `top`, `size` across (X) and deep (Z).
local function landing(centre: Vector3, top: number, size: Vector2, parent: Instance)
    local kitSize = Kit.size(KIT, "VV_Valley_Boardwalk_Landing")
    if kitSize ~= nil then
        local scale = Vector3.new(size.X / kitSize.X, top / 8, size.Y / kitSize.Z)
        Kit.place(KIT, "VV_Valley_Boardwalk_Landing", "Landing", CFrame.new(centre.X, 0, centre.Z), scale, parent)
        return
    end
    Build.part(
        "Landing",
        Vector3.new(size.X, 0.6, size.Y),
        CFrame.new(centre.X, top - 0.3, centre.Z),
        Palette.Timber,
        parent,
        wood()
    )
    for _, sx in { -1, 1 } do
        for _, sz in { -1, 1 } do
            Build.part(
                "Post",
                Vector3.new(0.8, top, 0.8),
                CFrame.new(centre.X + sx * (size.X / 2 - 0.5), top / 2, centre.Z + sz * (size.Y / 2 - 0.5)),
                Palette.Timber,
                parent,
                { material = Enum.Material.Wood }
            )
        end
    end
end

-- A warm lantern on a post, so the climb reads from the valley at dusk.
local function lantern(position: Vector3, parent: Instance)
    Build.part(
        "LanternPost",
        Vector3.new(0.5, 5, 0.5),
        CFrame.new(position + Vector3.new(0, 2.5, 0)),
        Palette.Timber,
        parent,
        { material = Enum.Material.Wood }
    )
    local lamp = Build.part(
        "Lantern",
        Vector3.new(0.9, 1.1, 0.9),
        CFrame.new(position + Vector3.new(0, 5.4, 0)),
        Palette.Brass,
        parent,
        { material = Enum.Material.Neon, canCollide = false }
    )
    lamp.CastShadow = false
    local light = Instance.new("PointLight")
    light.Color = Palette.FlowerYellow
    light.Range = 14
    light.Brightness = 1.2
    light.Shadows = false
    light.Parent = lamp
end

local function ladder(foot: Vector3, height: number, parent: Instance)
    -- The climbable part: a truss against the rock (invisible under the kit's rope ladder).
    local truss = Instance.new("TrussPart")
    truss.Name = "LadderTruss"
    truss.Size = Vector3.new(2, height, 2)
    truss.CFrame = CFrame.new(foot + Vector3.new(0, height / 2, 0))
    truss.Anchored = true
    truss.Color = Palette.Timber
    truss.Material = Enum.Material.Wood
    truss.Parent = parent
    -- The kit ladder hangs on the rock's west face; its front (+Z) faces the climber (west).
    local kitSize = Kit.size(KIT, "VV_Valley_RopeLadder")
    if kitSize ~= nil then
        local placed = Kit.place(
            KIT,
            "VV_Valley_RopeLadder",
            "RopeLadder",
            along(foot - Vector3.new(0.2, 0, 0), -Vector3.xAxis),
            Vector3.new(1, height / kitSize.Y, 1),
            parent
        )
        if placed ~= nil then
            truss.Transparency = 1
            placed.CanCollide = false
        end
    end
end

local function ropeBridge(from: Vector3, to: Vector3, parent: Instance)
    local span = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
    local kitSize = Kit.size(KIT, "VV_Valley_RopeBridge")
    if kitSize ~= nil then
        local middle = (from + to) / 2
        Kit.place(
            KIT,
            "VV_Valley_RopeBridge",
            "RopeBridge",
            along(middle, span.Unit),
            Vector3.new(1, 1, span.Magnitude / kitSize.Z),
            parent
        )
        return
    end
    -- Planks on a gentle sag, and rope rails either side.
    local planks = 12
    local right = Vector3.new(span.Z, 0, -span.X).Unit
    for i = 0, planks - 1 do
        local t = (i + 0.5) / planks
        local sag = math.sin(t * math.pi) * 0.9
        local spot = from:Lerp(to, t) - Vector3.new(0, sag + 0.15, 0)
        Build.part(
            "Plank",
            Vector3.new(4, 0.3, span.Magnitude / planks - 0.25),
            along(spot, span.Unit),
            Palette.Timber,
            parent,
            wood()
        )
    end
    for _, side in { -1, 1 } do
        local a = from + right * side * 2.2 + Vector3.new(0, 2.6, 0)
        local b = to + right * side * 2.2 + Vector3.new(0, 2.6, 0)
        Build.part(
            "Rope",
            Vector3.new(0.25, 0.25, (b - a).Magnitude),
            CFrame.lookAt((a + b) / 2, b),
            Palette.BrassShadow,
            parent,
            { material = Enum.Material.Fabric, canCollide = false }
        )
    end
end

--[[
    Builds the climb around `origin` (on the 4-stud grid) and returns the ground frame
    the observatory stands on, facing out over the valley.
]]
function LookoutClimb.build(origin: Vector3, parent: Instance): CFrame
    local folder = Build.folder("LookoutClimb", parent)
    buildBluff(origin)
    local function at(x: number, y: number, z: number): Vector3
        return origin + Vector3.new(x, y, z)
    end

    -- 1. Up the south face: ramp, landing, ramp, landing.
    ramp(at(34, 0, WALK_Z), at(8, 8, WALK_Z), folder)
    landing(at(3, 0, WALK_Z), 8, Vector2.new(10, WALK_WIDTH), folder)
    ramp(at(-2, 8, WALK_Z), at(-28, 16, WALK_Z), folder)
    landing(at(-33, 0, 6), 16, Vector2.new(10, 20), folder)
    lantern(at(36, 0, WALK_Z + 4), folder)
    lantern(at(6, 8, WALK_Z + 2.4), folder)

    -- 2. The rope ladder up the bluff's west face (x -28), from the second landing to the top.
    ladder(at(-29, 16, -1), TERRAIN_TOP + 2 - 16, folder)

    -- 3. Stone pads either side of the cleft, the rope bridge between them, and the
    -- observatory's platform on the spire.
    for _, x in { -10, 10 } do
        Build.part(
            "VV_Ancient_BridgePad",
            Vector3.new(6, 2, 8),
            CFrame.new(at(x, PAD_TOP - 1, -8)),
            Palette.StoneMid,
            folder,
            { material = Enum.Material.Slate }
        )
    end
    ropeBridge(at(-7, PAD_TOP, -8), at(7, PAD_TOP, -8), folder)
    Build.part(
        "VV_Ancient_ObservatoryPlatform",
        Vector3.new(20, 2, 22),
        CFrame.new(at(18, PLATFORM_TOP - 1, -14)),
        Palette.StoneLight,
        folder,
        { material = Enum.Material.Slate }
    )
    lantern(at(10, PAD_TOP, -3), folder)
    return CFrame.new(at(18, PLATFORM_TOP, -14)) * CFrame.Angles(0, math.rad(200), 0)
end

return LookoutClimb
