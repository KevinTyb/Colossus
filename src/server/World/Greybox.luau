--!strict

--[[
    M1 greybox of Verdant Valley, built from code.

    All six environments are blocked out at art bible scale, packed into about 1,000 x 940 studs
    so that trips between areas take about 14 s walking or 9 s sprinting (playtest, 16 Dec 2026),
    with the Forgotten Grove playable: resource nodes, the abandoned workshop with the
    Groundskeeper's core, and the placeholder Groundskeeper. The Guardian stands at full
    height in its Basin as a silhouette (restoration comes in M4).

    North is -Z. The Camp spawn faces north towards the Guardian, about 300 studs away
    (inside the art bible's 250 to 400 stud first-sight range).
    Plain parts coloured by family, so final art can replace them location by location.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local Caverns = require(script.Parent.Caverns)
local DiscoveryProps = require(script.Parent.DiscoveryProps)
local DungeonStone = require(script.Parent.DungeonStone)
local EchoWritings = require(script.Parent.EchoWritings)
local Groundskeeper = require(script.Parent.Groundskeeper)
local ArchiveInterior = require(script.Parent.ArchiveInterior)
local TempleBuild = require(script.Parent.TempleBuild)
local GuardianMesh = require(script.Parent.GuardianMesh)
local GuardianRepairs = require(script.Parent.GuardianRepairs)
local Kit = require(script.Parent.Kit)
local LookoutClimb = require(script.Parent.LookoutClimb)
local MeadowFinds = require(script.Parent.MeadowFinds)
local NetworkPylons = require(script.Parent.NetworkPylons)
local Palette = require(script.Parent.Palette)
local QuarryKit = require(script.Parent.QuarryKit)
local RuinsKit = require(script.Parent.RuinsKit)
local SalvagerBoat = require(script.Parent.SalvagerBoat)
local SanctuaryBuild = require(script.Parent.SanctuaryBuild)
local Stream = require(script.Parent.Stream)
local UiArt = require(ReplicatedStorage.Shared.Config.UiArt)
local TrailPath = require(ReplicatedStorage.Shared.World.TrailPath)
local Trails = require(script.Parent.Trails)
local ValleyFloor = require(script.Parent.ValleyFloor)
local WardenArenaBuild = require(script.Parent.WardenArenaBuild)

local Greybox = {}

Greybox.FolderName = "Greybox"

-- Location centres (ground level).
local CAMP = Vector3.new(0, 0, 250)
local GROVE = Vector3.new(-200, 0, 185)
local QUARRY = Vector3.new(220, 0, 195)
-- The Caverns entrance is a shaft in the Quarry floor (Caverns.luau); the cave lies under
-- the rock mass beyond the east cliff.
local CAVE_MASS = QUARRY + Vector3.new(200, 0, 0)
local BASIN = Vector3.new(0, 0, -20)
local RUINS = Vector3.new(240, 0, -280)
local COMPLEX = Vector3.new(-240, 0, -300)
-- The rock bluff on the northern ridge with the observatory climb (LookoutClimb).
local LOOKOUT = Vector3.new(80, 0, -360)
-- The small wood with the abandoned camp (a discovery), just west of the Archive trail.
local SHORTCUT = Vector3.new(-186, 0, 8)

-- The waterwheel turns in the Camp stream (Stream.luau), which runs north past it.
local WHEEL_AT = Vector3.new(90, 0, CAMP.Z + 20)

-- The playable ground, and the ridges just outside it.
local GROUND_CENTRE = Vector3.new(80, 0, 10)
local GROUND_SIZE = Vector2.new(1000, 940)
-- The valley floor's materials: each place paints its ground here before the floor is
-- written into the Terrain (Greybox.build), so every paint keeps the ground level.
local floor: ValleyFloor.Floor<Enum.Material> =
    ValleyFloor.new(GROUND_CENTRE.X, GROUND_CENTRE.Z, GROUND_SIZE.X, GROUND_SIZE.Y, Enum.Material.LeafyGrass)

local GROVE_KIT = "GroveKit"
-- The Groundskeeper's garden dais (ServerStorage.Art.KeeperDais), at his feet.
local KEEPER_DAIS = "KeeperDais"
-- The repair plinth in front of him (ServerStorage.Art.KeeperPlinth).
local KEEPER_PLINTH = "KeeperPlinth"
local CAMP_KIT = "CampKit"
-- Where the Salvager's boat lies round the square: well clear of the lane out to the north.
local BOAT_ANGLE, BOAT_RADIUS = 200, 60
-- The Restorer's Forge-Bench (M4), replacing the Camp kit's workbench when imported.
local FORGE_KIT = "ForgeKit"
-- The Camp's well, kitchen garden and market stalls (M4), with block stand-ins until imported.
local CAMP_EXTRAS = "CampExtras"
-- Tiered rock ledges and outcrops for the slopes (ServerStorage.Art.HillKit).
local HILL_KIT = "HillKit"
-- Kit props face +Z; CFrame.lookAt faces -Z, so turn a look-at frame round for them.
local TURN_ROUND = CFrame.Angles(0, math.pi, 0)

-- A cheap, stable 0..n-1 pick from a position, so variants and turns don't change between servers.
local function pick(position: Vector3, n: number): number
    return math.floor(math.abs(position.X * 7.3 + position.Z * 3.1)) % n
end

--[[
    Places a kit prop filling the box `size` centred at `centre`, or returns nil if the
    place has no such prop. A box that is long along Z uses the prop turned 90 degrees.
]]
local function kitBoxFrom(
    kitName: string,
    propName: string,
    name: string,
    size: Vector3,
    centre: CFrame,
    parent: Instance
): BasePart?
    local propSize = Kit.size(kitName, propName)
    if propSize == nil then
        return nil
    end
    local turn = CFrame.identity
    local boxSize = size
    if (size.X < size.Z) ~= (propSize.X < propSize.Z) then
        turn = CFrame.Angles(0, math.rad(90), 0)
        boxSize = Vector3.new(size.Z, size.Y, size.X)
    end
    local ground = centre * CFrame.new(0, -size.Y / 2, 0) * turn
    return Kit.place(kitName, propName, name, ground, boxSize / propSize, parent)
end

local function kitBox(propName: string, name: string, size: Vector3, centre: CFrame, parent: Instance): BasePart?
    return kitBoxFrom(GROVE_KIT, propName, name, size, centre, parent)
end

local NODE_PROPS: { [string]: string } = {
    IronVein = "VV_Prop_IronVein",
    CopperVein = "VV_Prop_CopperVein",
    ScrapPile = "VV_Prop_ScrapPile",
    CrystalCluster = "VV_Prop_CrystalCluster",
    -- Rich veins reuse the vein props, scaled up, until the Quarry kit lands.
    RichIronVein = "VV_Prop_IronVein",
    RichCopperVein = "VV_Prop_CopperVein",
    CrystalDeposit = "VV_Prop_CrystalCluster",
    RichCrystalDeposit = "VV_Prop_CrystalCluster",
}

-- The resource node art (ServerStorage.Art.NodeKit), by node type; crystals also have a
-- "_Glow" piece sharing the origin.
local NODE_KIT = "NodeKit"
local NODE_KIT_PROPS: { [string]: string } = {
    IronVein = "VV_Node_IronVein_A",
    RichIronVein = "VV_Node_IronVein_L_A",
    CopperVein = "VV_Node_CopperVein_A",
    RichCopperVein = "VV_Node_CopperVein_L_A",
    ScrapPile = "VV_Node_ScrapPile_A",
    CrystalCluster = "VV_Node_CrystalCluster_A",
    CrystalDeposit = "VV_Node_CrystalCluster_A",
    RichCrystalDeposit = "VV_Node_CrystalCluster_A",
}

-- Places a node from the Node kit, standing on `position`, scaled so its footprint is
-- about `size` wide. Nil if the place doesn't have it.
local function nodeFromKit(
    name: string,
    nodeType: string,
    size: Vector3,
    position: Vector3,
    parent: Instance
): BasePart?
    local propName = NODE_KIT_PROPS[nodeType]
    local propSize = if propName ~= nil then Kit.size(NODE_KIT, propName) else nil
    if propName == nil or propSize == nil then
        return nil
    end
    -- Veins and scrap keep their art size (rich veins have their own bigger art); the
    -- crystal types share one cluster, scaled to their footprint.
    local factor = if propName == "VV_Node_CrystalCluster_A" then math.max(size.X / propSize.X, 0.6) else 1
    local ground = CFrame.new(position) * CFrame.Angles(0, math.rad(pick(position, 4) * 90), 0)
    local part = Kit.place(NODE_KIT, propName, name, ground, Vector3.one * factor, parent) :: BasePart
    part:SetAttribute("NodeArt", NODE_KIT)
    local glow = Kit.place(NODE_KIT, `{propName}_Glow`, `{name}_Glow`, ground, Vector3.one * factor * 1.01, part)
    if glow ~= nil then
        glow.Material = Enum.Material.Neon
        glow.Color = Palette.CoreTeal
        glow.CanCollide = false
        glow.CastShadow = false
    end
    return part
end

-- `inQuarry` uses the Quarry kit's veins and scrap when the place has them.
local function node(
    name: string,
    nodeType: string,
    size: Vector3,
    position: Vector3,
    color: Color3,
    parent: Instance,
    inQuarry: boolean?
)
    -- Outside the Quarry (whose own kit has veins to match its cliffs), the Node kit.
    local fromKit = if inQuarry and QuarryKit.nodeProp(nodeType) ~= nil
        then nil
        else nodeFromKit(name, nodeType, size, position, parent)
    if fromKit ~= nil then
        fromKit:SetAttribute("NodeType", nodeType)
        CollectionService:AddTag(fromKit, "ResourceNode")
        return fromKit
    end
    local kitName = GROVE_KIT
    local propName = NODE_PROPS[nodeType]
    local quarryProp = if inQuarry then QuarryKit.nodeProp(nodeType) else nil
    if quarryProp ~= nil then
        kitName = QuarryKit.Name
        propName = quarryProp
    end
    local propSize = if propName ~= nil then Kit.size(kitName, propName) else nil
    local part: BasePart
    if propName ~= nil and propSize ~= nil then
        -- Uniform scale from the footprint, so the art keeps its proportions.
        local factor = size.X / propSize.X
        local ground = CFrame.new(position) * CFrame.Angles(0, math.rad(pick(position, 4) * 90), 0)
        part = Kit.place(kitName, propName, name, ground, Vector3.one * factor, parent) :: BasePart
    else
        part = Build.onGround(name, size, position.X, position.Y, position.Z, color, parent, {
            material = Enum.Material.Rock,
        })
    end
    part:SetAttribute("NodeType", nodeType)
    CollectionService:AddTag(part, "ResourceNode")
    return part
end

-- An invisible marker where an enemy of this type spawns (EnemyService reads the tag).
local function enemySpawn(name: string, enemyType: string, position: Vector3, parent: Instance)
    local point =
        Build.part(name, Vector3.new(2, 1, 2), CFrame.new(position + Vector3.new(0, 1, 0)), Palette.Ink, parent, {
            transparency = 1,
            canCollide = false,
        })
    point.CanQuery = false
    point:SetAttribute("EnemyType", enemyType)
    CollectionService:AddTag(point, "EnemySpawn")
end

local TREE_PROPS = { "VV_Prop_Tree_A", "VV_Prop_Tree_B", "VV_Prop_Tree_C" }

local function tree(position: Vector3, height: number, parent: Instance)
    local propName = TREE_PROPS[pick(position, #TREE_PROPS) + 1]
    local propSize = Kit.size(GROVE_KIT, propName)
    if propSize ~= nil then
        -- The greybox tree reaches about 1.2 x its trunk height; match that overall height.
        local factor = height * 1.2 / propSize.Y
        local ground = CFrame.new(position.X, 0, position.Z) * CFrame.Angles(0, math.rad(pick(position, 12) * 30), 0)
        Kit.place(GROVE_KIT, propName, propName, ground, Vector3.one * factor, parent)
        return
    end
    Build.onGround("VV_Prop_Tree_Trunk", Vector3.new(3, height, 3), position.X, 0, position.Z, Palette.Timber, parent, {
        material = Enum.Material.Wood,
    })
    Build.part(
        "VV_Prop_Tree_Canopy",
        Vector3.new(height * 0.8, height * 0.8, height * 0.8),
        CFrame.new(position.X, height, position.Z),
        Palette.LeafDeep,
        parent,
        { shape = Enum.PartType.Ball, material = Enum.Material.Grass }
    )
end

-- A rock: the stone kit's angular ones, else the Grove kit's, else a plain block.
local function rock(position: Vector3, size: Vector3, parent: Instance)
    local variant = pick(position, 2)
    local centre = CFrame.new(position.X, size.Y / 2, position.Z)
    local stoneName = if variant == 0 then "VV_Valley_Rock_A" else "VV_Valley_Rock_B"
    if kitBoxFrom(MeadowFinds.StoneKitName, stoneName, stoneName, size, centre, parent) ~= nil then
        return
    end
    local propName = if variant == 0 then "VV_Prop_Rock_A" else "VV_Prop_Rock_B"
    if kitBox(propName, propName, size, centre, parent) ~= nil then
        return
    end
    Build.onGround("VV_Prop_Rock", size, position.X, 0, position.Z, Palette.StoneMid, parent, {
        material = Enum.Material.Slate,
    })
end

local function wall(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance)
    if kitBox(name, name, size, cframe, parent) ~= nil then
        return
    end
    Build.part(name, size, cframe, color, parent, { material = Enum.Material.Slate })
end

local buildRidges: (world: Instance) -> ()

--[[
    The valley floor is Terrain, one voxel layer with its visible top at 0 (ValleyFloor),
    so the places, the stream and the hills all grow out of the same ground instead of
    sitting on a flat part. Each place paints its own ground materials into it first.
]]
-- Paints a disc of the floor (see ValleyFloor) in `material`.
local function paintTerrain(centre: Vector3, radius: number, material: Enum.Material)
    ValleyFloor.disc(floor, centre.X, centre.Z, radius, material)
end

-- True if a disc of `radius` round `spot` keeps out of every area.
local function isClearOf(spot: Vector3, radius: number, areas: { Trails.Area }): boolean
    for _, area in areas do
        local dx, dz = spot.X - area.centre.X, spot.Z - area.centre.Z
        if math.sqrt(dx * dx + dz * dz) < area.radius + radius then
            return false
        end
    end
    return true
end

-- Paints cobbles along a straight line (a lane out of the square), `radius` wide.
local function paintLane(from: Vector3, to: Vector3, radius: number, material: Enum.Material)
    ValleyFloor.lane(floor, from.X, from.Z, to.X, to.Z, radius, material)
end

-- A point on the Camp's ring at `degrees` (the same angles the houses use) and `radius`.
local function campRing(degrees: number, radius: number): Vector3
    local radians = math.rad(degrees)
    return CAMP + Vector3.new(math.sin(radians), 0, math.cos(radians)) * radius
end

-- Leaves the shaft into the Caverns open, out to whole voxels (the stone apron round the
-- shaft covers the part of them outside the hole).
local function paintShaftHole()
    local holeMin, holeMax = Caverns.shaftHole(QUARRY)
    local x0, z0 = math.floor(holeMin.X / 4) * 4, math.floor(holeMin.Y / 4) * 4
    local x1, z1 = math.ceil(holeMax.X / 4) * 4, math.ceil(holeMax.Y / 4) * 4
    ValleyFloor.rect(floor, (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0, 0, Enum.Material.Air)
end

--[[
    Writes the painted floor into the Terrain, then the hills round it. The floor is
    short leafy ground; only the Grass material grows Terrain's tall grass blades, so
    Grass is painted in patches (meadows, the Grove's edge, the hills) and never under
    places, paths or resources.
]]
local function buildGround(world: Instance)
    local terrain = workspace.Terrain
    terrain:SetMaterialColor(Enum.Material.Grass, Palette.LeafMid)
    terrain:SetMaterialColor(Enum.Material.LeafyGrass, Palette.LeafMid)
    terrain:SetMaterialColor(Enum.Material.Cobblestone, Palette.TerrainCobble)
    terrain:SetMaterialColor(Enum.Material.Ground, Palette.Soil)
    terrain:SetMaterialColor(Enum.Material.Slate, Palette.TerrainSlate)
    terrain:SetMaterialColor(Enum.Material.Sandstone, Palette.TerrainSandstone)
    terrain:SetMaterialColor(Enum.Material.Rock, Palette.TerrainRock)
    terrain:SetMaterialColor(Enum.Material.Sand, Palette.QuarryDust)
    paintShaftHole()
    ValleyFloor.write(floor)
    buildRidges(world)
end

--[[
    The hills around the valley, in Terrain: a grassy slope rising from where the old
    ridge walls stood to a crest 64 studs up, rocky bumps along the crest, and a flat top
    out to the edge of the world. An invisible wall on each crest keeps players in.
]]
local RIDGE_HEIGHT = 64
local RIDGE_SLOPE = 90

buildRidges = function(world: Instance)
    local terrain = workspace.Terrain
    terrain:SetMaterialColor(Enum.Material.Grass, Palette.LeafMid)
    local rng = Random.new(5150)
    local cx, cz = GROUND_CENTRE.X, GROUND_CENTRE.Z
    local halfX, halfZ = GROUND_SIZE.X / 2, GROUND_SIZE.Y / 2
    -- Where each slope starts (its foot, 80 studs in from the ground's edge, where the
    -- old walls stood), which way is outwards, and how long it runs.
    type Side = { foot: Vector3, outward: Vector3, length: number }
    local sides: { Side } = {
        { foot = Vector3.new(cx - halfX + 80, 0, cz), outward = -Vector3.xAxis, length = GROUND_SIZE.Y + 400 },
        { foot = Vector3.new(cx + halfX - 80, 0, cz), outward = Vector3.xAxis, length = GROUND_SIZE.Y + 400 },
        { foot = Vector3.new(cx, 0, cz - halfZ + 90), outward = -Vector3.zAxis, length = GROUND_SIZE.X + 400 },
        { foot = Vector3.new(cx, 0, cz + halfZ - 70), outward = Vector3.zAxis, length = GROUND_SIZE.X + 400 },
    }
    local walls = Build.folder("ValleyBounds", world)
    for _, side in sides do
        -- The slope starts 8 below the grass, so its surface never lies level with the
        -- ground slab's top (coplanar faces flicker); it comes out of the grass a few
        -- studs in from the foot.
        local height = RIDGE_HEIGHT + 8
        -- The slope: a wedge whose front (low edge) faces the valley.
        local middle = side.foot + side.outward * (RIDGE_SLOPE / 2)
        local centre = Vector3.new(middle.X, height / 2 - 8, middle.Z)
        terrain:FillWedge(
            CFrame.lookAt(centre, centre - side.outward),
            Vector3.new(side.length, height, RIDGE_SLOPE),
            Enum.Material.Grass
        )
        -- The flat top behind the crest, out past the edge of the ground.
        local crest = side.foot + side.outward * RIDGE_SLOPE
        local top = crest + side.outward * 60
        local along = Vector3.new(side.outward.Z, 0, -side.outward.X)
        local blockSize = if math.abs(side.outward.X) > 0
            then Vector3.new(120, height, side.length)
            else Vector3.new(side.length, height, 120)
        terrain:FillBlock(CFrame.new(top.X, height / 2 - 8, top.Z), blockSize, Enum.Material.Grass)
        -- Rocky and grassy bumps along the crest so it isn't one straight line.
        local spacing = 40
        for offset = -side.length / 2, side.length / 2, spacing do
            local point = crest + along * (offset + rng:NextNumber(-12, 12)) + side.outward * rng:NextNumber(-20, 25)
            local radius = rng:NextNumber(14, 30)
            local material = if rng:NextNumber() < 0.45 then Enum.Material.Rock else Enum.Material.Grass
            terrain:FillBall(Vector3.new(point.X, RIDGE_HEIGHT - radius * 0.35, point.Z), radius, material)
        end
        -- Keep players inside: a tall invisible wall just behind the crest.
        local wallAt = crest + side.outward * 30
        local wallSize = if math.abs(side.outward.X) > 0
            then Vector3.new(4, 300, side.length)
            else Vector3.new(side.length, 300, 4)
        local boundsWall = Build.part(
            "VV_Bounds_Wall",
            wallSize,
            CFrame.new(wallAt.X, 150, wallAt.Z),
            Palette.LeafDeep,
            walls,
            { transparency = 1, castShadow = false }
        )
        boundsWall.CanQuery = false
        boundsWall.Locked = true
    end
end

-- The bridge from the Camp's east edge over the stream to the Quarry gateway.
local QUARRY_GATE = Vector3.new(QUARRY.X - 104, 0, 216)
local BRIDGE_FROM = Vector3.new(CAMP.X + 68, 0, CAMP.Z - 26)
local BRIDGE_TO = QUARRY_GATE - Vector3.new(3, 0, 0)

-- Where the Camp's trails leave its edge: gaps between the houses (angles as in buildCamp).
local function campExit(degrees: number): Vector3
    local radians = math.rad(degrees)
    return CAMP + Vector3.new(math.sin(radians), 0, math.cos(radians)) * 64
end

-- The second Archive set (ArchiveKit): hall, terrace and stairs sharing one origin.
local ARCHIVE_KIT = "ArchiveKit"
-- The broken scholar (StoneKit): where its fallen top half lies from the base's origin
-- (studs at scale 1, base's frame), and its turn in degrees.
local STATUE_TOP_OFFSET = Vector3.new(2.6, -4, 3.2)
local STATUE_TOP_TURN = -135
local ARCHIVE_V2_SCALE = 1.25
-- The stairs' foot and the door are on this line, this far along +X from the origin.
local ARCHIVE_DOOR_X = 8.5
local ARCHIVE_STAIR_Z = 32.2

local function archiveTowardBasin(): Vector3
    return (Vector3.new(BASIN.X, 0, BASIN.Z) - COMPLEX).Unit
end

-- The Temple of the Restorers (TempleKit) stands this far towards the Basin from
-- COMPLEX, so its back clears the northern hills.
local TEMPLE_SHIFT = 15

local function templeOrigin(): CFrame
    local centre = COMPLEX + archiveTowardBasin() * TEMPLE_SHIFT
    -- The kit's front is -Z, so it looks straight at the Basin.
    return CFrame.lookAt(centre, centre + archiveTowardBasin())
end

-- Where the Archive trail ends: at the temple's stair, the new stairs, or the old door.
local function archiveTrailEnd(): Vector3
    if TempleBuild.available() then
        return (templeOrigin() * CFrame.new(0, 0, TempleBuild.StairFootZ)).Position
    end
    if Kit.has(ARCHIVE_KIT, "VV_Valley_Archive_Terrace") then
        return COMPLEX + archiveTowardBasin() * (ARCHIVE_STAIR_Z * ARCHIVE_V2_SCALE + 4)
    end
    return COMPLEX + archiveTowardBasin() * 46
end

--[[
    The long timber bridge from the Camp over the stream to the Quarry gateway: the
    Valley kit's arched bridge stretched to fit, or a plank deck with rails.
]]
local function quarryBridge(parent: Instance)
    local span = BRIDGE_TO - BRIDGE_FROM
    local middle = (BRIDGE_FROM + BRIDGE_TO) / 2
    local direction = span.Unit
    local kitSize = Kit.size(Trails.KitName, "VV_Valley_Bridge")
    if kitSize ~= nil then
        -- Kit fronts face +Z; lookAt aims -Z, so aim backwards.
        Kit.place(
            Trails.KitName,
            "VV_Valley_Bridge",
            "VV_Valley_QuarryBridge",
            CFrame.lookAt(middle, middle - direction),
            Vector3.new(1, 1, span.Magnitude / kitSize.Z),
            parent
        )
        return
    end
    local bridge = Build.model("VV_Valley_QuarryBridge", parent)
    local deck = CFrame.lookAt(middle + Vector3.new(0, 0.4, 0), middle + Vector3.new(0, 0.4, 0) + direction)
    Build.part("Deck", Vector3.new(8, 0.6, span.Magnitude), deck, Palette.Timber, bridge, {
        material = Enum.Material.WoodPlanks,
    })
    for _, side in { -1, 1 } do
        Build.part(
            "Rail",
            Vector3.new(0.4, 0.4, span.Magnitude),
            deck * CFrame.new(side * 3.7, 2.6, 0),
            Palette.Timber,
            bridge,
            { material = Enum.Material.Wood }
        )
        for step = -2, 2 do
            Build.part(
                "Post",
                Vector3.new(0.6, 2.8, 0.6),
                deck * CFrame.new(side * 3.7, 1.2, step * span.Magnitude / 4.4),
                Palette.Timber,
                bridge,
                { material = Enum.Material.Wood }
            )
        end
    end
end

--[[
    A timber gateway over a trail, like an old mine entrance: two posts, a beam, braces
    and a hanging sign. `ground` stands at the middle of the gateway, facing along the trail.
]]
local function gateway(ground: CFrame, text: string, parent: Instance)
    local model = Build.model("VV_Valley_Gateway", parent)
    local wood = { material = Enum.Material.Wood }
    for _, side in { -1, 1 } do
        Build.part("Post", Vector3.new(1.6, 14, 1.6), ground * CFrame.new(side * 11, 7, 0), Palette.Timber, model, wood)
        Build.part(
            "Brace",
            Vector3.new(0.8, 6, 0.8),
            ground * CFrame.new(side * 8.6, 11.4, 0) * CFrame.Angles(0, 0, side * math.rad(-45)),
            Palette.Timber,
            model,
            wood
        )
    end
    Build.part("Beam", Vector3.new(26, 1.6, 1.8), ground * CFrame.new(0, 13.6, 0), Palette.Timber, model, wood)
    for _, side in { -1, 1 } do
        Build.part(
            "Chain",
            Vector3.new(0.2, 1.4, 0.2),
            ground * CFrame.new(side * 4, 12.1, 0),
            Palette.BrassShadow,
            model,
            { material = Enum.Material.Metal, canCollide = false }
        )
    end
    local board = Build.part(
        "Sign",
        Vector3.new(11, 2.2, 0.4),
        ground * CFrame.new(0, 10.3, 0),
        Palette.Timber,
        model,
        { material = Enum.Material.WoodPlanks, canCollide = false }
    )
    for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
        local gui = Instance.new("SurfaceGui")
        gui.Face = face
        gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
        gui.PixelsPerStud = 30
        gui.MaxDistance = 140
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(0.92, 0.8)
        label.Position = UDim2.fromScale(0.04, 0.1)
        label.BackgroundTransparency = 1
        label.Text = text
        label.TextScaled = true
        label.FontFace = Font.new(UiArt.TitleFont)
        label.TextColor3 = Palette.Plaster
        label.TextStrokeColor3 = Palette.Ink
        label.TextStrokeTransparency = 0.4
        label.Parent = gui
        gui.Parent = board
    end
end

--[[
    The trails between the places: curving flagstone paths that arrive somewhere (the
    Camp square, the Grove clearing, a gateway into the Quarry, a landing on the Basin
    rim, the Ruins' gate, the Archive door, the foot of the observatory climb), with
    signposts at the forks. Each place's own ground is kept out of the path list.
]]
-- Paints a winding cobbled lane through `points` into the floor, with a ragged edge, that
-- wears into patchy earth over its last quarter.
local function paintCobbledLane(points: { Vector3 }, seed: number)
    local rng = Random.new(seed)
    local path: { TrailPath.Point } = {}
    for _, point in points do
        table.insert(path, { x = point.X, z = point.Z })
    end
    local segments = TrailPath.segments(path, 3)
    for i, segment in segments do
        local t = i / #segments
        local spot = Vector3.new(segment.x, 0, segment.z)
        local wear = math.clamp((t - 0.75) / 0.25, 0, 1)
        local material = if rng:NextNumber() < wear then Enum.Material.Ground else Enum.Material.Cobblestone
        paintTerrain(spot, rng:NextNumber(4.5, 6), material)
        -- Loose cobbles and worn earth along the edges.
        if rng:NextNumber() < 0.3 then
            local side = Vector3.new(segment.dz, 0, -segment.dx) * (if rng:NextNumber() < 0.5 then -1 else 1)
            local edge = if rng:NextNumber() < 0.6 then Enum.Material.Cobblestone else Enum.Material.Ground
            paintTerrain(spot + side * rng:NextNumber(5, 7), rng:NextNumber(1.5, 3), edge)
        end
    end
end

local function buildPaths(world: Instance): { Trails.Area }
    local paths = Build.folder("Paths", world)
    local basinLanding = BASIN + Vector3.new(0, 0, 124)
    -- North of the Basin, where the trail to the Ruins splits off to the Lookout.
    local fork = Vector3.new(150, 0, -150)
    -- On the Archive trail, where the Ruins trail leaves it to go round behind the
    -- Guardian (east of the Basin the Quarry's hill leaves no room for a trail).
    local junction = Vector3.new(-140, 0, 30)
    local archiveEnd = archiveTrailEnd()
    -- The temple faces the Basin, and its forecourt's axis crosses the Ruins trail's
    -- second leg: there the trail to the temple leaves the Ruins trail and runs
    -- straight up the axis to the forecourt's gateway.
    local ruinsLegFrom, ruinsLegTo = Vector3.new(-122, 0, -95), Vector3.new(-40, 0, -186)
    local templeRoute = TempleBuild.available()
    local templeJunction = ruinsLegFrom
    if templeRoute then
        local toward = archiveTowardBasin()
        local leg = ruinsLegTo - ruinsLegFrom
        -- Solve archiveEnd + toward * s = ruinsLegFrom + leg * t (flat).
        local denominator = toward.X * leg.Z - toward.Z * leg.X
        local offset = ruinsLegFrom - archiveEnd
        local t = (toward.Z * offset.X - toward.X * offset.Z) / denominator
        templeJunction = ruinsLegFrom + leg * math.clamp(t, 0, 1)
    end
    -- Only the Ruins' floor covers a trail's end; everywhere else the trail is the ground.
    local keepOut: { Trails.Area } = {
        { centre = RUINS, radius = 58 },
    }
    local groveEdge = GROVE + (Vector3.new(CAMP.X, 0, CAMP.Z) - GROVE).Unit * 78
    local trails: { Trails.Trail } = {
        {
            name = "Trail_CampBasin",
            points = { campExit(170), Vector3.new(4, 0, 152), basinLanding },
            fadeStart = true,
            layer = 2,
        },
        {
            name = "Trail_BasinRuins",
            -- With the temple, the trunk as far as the temple's junction is the temple
            -- trail's; the Ruins trail carries on from there.
            points = if templeRoute
                then {
                    templeJunction,
                    ruinsLegTo,
                    Vector3.new(60, 0, -192),
                    fork,
                    Vector3.new(226, 0, -132),
                    RUINS + Vector3.new(0, 0, 75),
                    RUINS + Vector3.new(0, 0, 40),
                }
                else {
                    junction,
                    ruinsLegFrom,
                    ruinsLegTo,
                    Vector3.new(60, 0, -192),
                    fork,
                    Vector3.new(226, 0, -132),
                    RUINS + Vector3.new(0, 0, 75),
                    RUINS + Vector3.new(0, 0, 40),
                },
            layer = 3,
        },
        {
            name = "Trail_BasinArchive",
            points = if templeRoute
                then {
                    basinLanding,
                    Vector3.new(-60, 0, 104),
                    junction,
                    ruinsLegFrom,
                    templeJunction,
                    archiveEnd,
                }
                else {
                    basinLanding,
                    Vector3.new(-60, 0, 104),
                    junction,
                    Vector3.new(-172, 0, -90),
                    Vector3.new(-200, 0, -200),
                    archiveEnd,
                },
            fadeEnd = not (TempleBuild.available() or Kit.has(ARCHIVE_KIT, "VV_Valley_Archive_Terrace")),
            layer = 4,
            -- Kevin (23 Dec): no lantern posts in front of the temple.
            noLamps = { { centre = archiveEnd, radius = 90 } },
        },
        {
            name = "Trail_Lookout",
            points = {
                fork,
                Vector3.new(138, 0, -210),
                Vector3.new(128, 0, -262),
                LOOKOUT + LookoutClimb.FOOT + Vector3.new(4, 0, 9),
            },
            fadeEnd = true,
            layer = 5,
        },
    }
    -- Camp to Grove: a cobbled lane painted into the ground, carrying on from the Camp's
    -- cobbles and wearing into earth as it reaches the Grove, instead of flagstones.
    local groveLane: Trails.Trail = {
        name = "Trail_CampGrove",
        points = { campExit(250), Vector3.new(-100, 0, 226), groveEdge },
    }
    paintCobbledLane(groveLane.points, 7301)
    local corridors: { Trails.Area } = Trails.corridor(groveLane, 12)
    for i, trail in trails do
        Trails.build(trail, keepOut, 4401 + i, paths)
        for _, area in Trails.corridor(trail, 12) do
            table.insert(corridors, area)
        end
    end
    Trails.waymarker(basinLanding + Vector3.new(14, 0, 8), {
        { text = "Restorer's Camp", toward = CAMP },
        { text = if templeRoute then "Ruins & Temple" else "Ruins & Archive", toward = Vector3.new(-60, 0, 104) },
    }, paths)
    if templeRoute then
        local side = (ruinsLegTo - ruinsLegFrom).Unit
        Trails.waymarker(templeJunction + Vector3.new(side.Z, 0, -side.X) * 10 + side * 6, {
            { text = "Sentinel Ruins", toward = ruinsLegTo },
            { text = "Temple of the Restorers", toward = archiveEnd },
            { text = "Guardian's Basin", toward = ruinsLegFrom },
        }, paths)
    else
        Trails.waymarker(junction + Vector3.new(12, 0, 4), {
            { text = "Sentinel Ruins", toward = ruinsLegFrom },
            { text = "Sealed Archive", toward = Vector3.new(-172, 0, -90) },
            { text = "Guardian's Basin", toward = Vector3.new(-60, 0, 104) },
        }, paths)
    end
    Trails.waymarker(fork + Vector3.new(10, 0, 8), {
        { text = "Sentinel Ruins", toward = Vector3.new(226, 0, -132) },
        { text = "Lookout", toward = Vector3.new(138, 0, -210) },
        { text = "Guardian's Basin", toward = Vector3.new(60, 0, -192) },
    }, paths)
    -- Timber arches (Camp kit) where the trails and the bridge leave the Camp.
    for _, exit in { campExit(250), campExit(170), BRIDGE_FROM - (BRIDGE_TO - BRIDGE_FROM).Unit * 3 } do
        local outward = Vector3.new(exit.X - CAMP.X, 0, exit.Z - CAMP.Z).Unit
        -- Kit fronts face +Z; lookAt aims -Z, so aim back into the Camp.
        Kit.place(
            CAMP_KIT,
            "VV_Camp_EntranceArch_A",
            "VV_Camp_EntranceArch",
            CFrame.lookAt(exit, exit - outward),
            nil,
            paths
        )
    end
    -- From the Camp's edge, one bridge over the stream straight to the mine gateway.
    quarryBridge(paths)
    gateway(CFrame.lookAt(QUARRY_GATE, QUARRY_GATE + Vector3.xAxis), "IRONWOOD QUARRY", paths)
    table.insert(corridors, { centre = (BRIDGE_FROM + BRIDGE_TO) / 2, radius = 26 })
    return corridors
end

-- The meadow finds' spots.
local MEADOW_FINDS = {
    Vector3.new(-282, 0, -40),
    Vector3.new(-300, 0, -185),
    Vector3.new(-60, 0, -205),
    Vector3.new(340, 0, -112),
    Vector3.new(420, 0, -262),
    Vector3.new(330, 0, -30),
    Vector3.new(398, 0, -70),
    Vector3.new(462, 0, -112),
    Vector3.new(452, 0, 352),
    Vector3.new(-125, 0, 372),
    Vector3.new(250, 0, 385),
}
-- The side resource nodes out in the meadows.
type MeadowNode = { name: string, kind: string, at: Vector3, size: Vector3, color: Color3 }
local MEADOW_NODES: { MeadowNode } = {
    {
        name = "VV_Prop_ScrapPile_Meadow_1",
        kind = "ScrapPile",
        at = Vector3.new(344, 0, -22),
        size = Vector3.new(6, 3, 6),
        color = Palette.BrassShadow,
    },
    {
        name = "VV_Prop_ScrapPile_Meadow_2",
        kind = "ScrapPile",
        at = Vector3.new(-112, 0, -158),
        size = Vector3.new(6, 3, 6),
        color = Palette.BrassShadow,
    },
    {
        name = "VV_Prop_IronVein_Meadow_1",
        kind = "IronVein",
        at = Vector3.new(432, 0, -250),
        size = Vector3.new(6, 4, 5),
        color = Palette.IronRust,
    },
    {
        name = "VV_Prop_CopperVein_Meadow_1",
        kind = "CopperVein",
        at = Vector3.new(-268, 0, -26),
        size = Vector3.new(5, 4, 5),
        color = Palette.Copper,
    },
}

-- Where meadow scatter (finds, copses, grass, wayside props) must not go: the places,
-- the stream, the trails and the finds themselves.
local function meadowKeepOut(corridors: { Trails.Area }): { MeadowFinds.Area }
    local keepOut: { MeadowFinds.Area } = {
        { centre = CAMP, radius = 88 },
        { centre = GROVE, radius = 135 },
        { centre = QUARRY, radius = 178 },
        { centre = CAVE_MASS, radius = 125 },
        { centre = BASIN, radius = 126 },
        { centre = BASIN + Vector3.new(0, 0, -120), radius = 62 }, -- the repair scaffold
        { centre = BASIN + Vector3.new(100, 0, -80), radius = 30 }, -- its crane
        { centre = RUINS, radius = 96 },
        { centre = RUINS + Vector3.new(0, 0, 100), radius = 30 },
        { centre = COMPLEX + archiveTowardBasin() * TEMPLE_SHIFT, radius = 100 },
        -- The temple's forecourt, out in front of it.
        { centre = COMPLEX + archiveTowardBasin() * (TEMPLE_SHIFT + 112), radius = 42 },
        { centre = LOOKOUT, radius = 62 },
        { centre = SHORTCUT, radius = 36 },
        { centre = BASIN + Vector3.new(40, 0, 60), radius = 12 },
    }
    for _, area in Stream.areas(14) do
        table.insert(keepOut, area)
    end
    for _, area in corridors do
        table.insert(keepOut, area)
    end
    for _, find in MEADOW_FINDS do
        table.insert(keepOut, { centre = find, radius = 20 })
    end
    return keepOut
end

--[[
    Drifts of tall grass out in the meadows, each a few overlapping discs so none is a
    circle, kept off the places, trails, stream, finds and nodes. A band of it also runs
    along the foot of the hills, so the grassy slopes grow out of it.
]]
local function paintMeadowGrass(keepOut: { MeadowFinds.Area })
    local rng = Random.new(6060)
    local avoid = table.clone(keepOut)
    for _, spec in MEADOW_NODES do
        table.insert(avoid, { centre = spec.at, radius = 10 })
    end
    local halfX, halfZ = GROUND_SIZE.X / 2, GROUND_SIZE.Y / 2
    for x = GROUND_CENTRE.X - halfX + 60, GROUND_CENTRE.X + halfX - 60, 46 do
        for z = GROUND_CENTRE.Z - halfZ + 60, GROUND_CENTRE.Z + halfZ - 60, 46 do
            if rng:NextNumber() > 0.6 then
                continue
            end
            local spot = Vector3.new(x + rng:NextNumber(-16, 16), 0, z + rng:NextNumber(-16, 16))
            local size = rng:NextNumber(9, 18)
            if not isClearOf(spot, size * 1.6, avoid) then
                continue
            end
            paintTerrain(spot, size, Enum.Material.Grass)
            for _ = 1, rng:NextInteger(1, 3) do
                local angle = rng:NextNumber(0, math.pi * 2)
                local offset = Vector3.new(math.sin(angle), 0, math.cos(angle)) * size * rng:NextNumber(0.5, 0.9)
                paintTerrain(spot + offset, size * rng:NextNumber(0.4, 0.7), Enum.Material.Grass)
            end
        end
    end
    -- Along the hills' feet (as in buildRidges: 80 in from the sides, 90 from the north, 70 from the south).
    local feet = {
        { from = Vector3.new(-halfX + 80, 0, -halfZ), to = Vector3.new(-halfX + 80, 0, halfZ) },
        { from = Vector3.new(halfX - 80, 0, -halfZ), to = Vector3.new(halfX - 80, 0, halfZ) },
        { from = Vector3.new(-halfX, 0, -halfZ + 90), to = Vector3.new(halfX, 0, -halfZ + 90) },
        { from = Vector3.new(-halfX, 0, halfZ - 70), to = Vector3.new(halfX, 0, halfZ - 70) },
    }
    local centre = Vector3.new(GROUND_CENTRE.X, 0, GROUND_CENTRE.Z)
    for _, foot in feet do
        local length = (foot.to - foot.from).Magnitude
        for along = 0, length, 10 do
            local spot = centre + foot.from:Lerp(foot.to, along / length)
            local size = rng:NextNumber(8, 16)
            if isClearOf(spot, size + 4, avoid) then
                paintTerrain(spot, size, Enum.Material.Grass)
            end
        end
    end
end

-- Lets the Stream's banks grow tall grass, away from the Camp's wheel, the bridge and
-- the spring and intake at its ends.
local function paintStreamBanks()
    local rng = Random.new(7117)
    local areas = Stream.areas(8)
    local avoid: { Trails.Area } = {
        { centre = WHEEL_AT, radius = 26 },
        { centre = (BRIDGE_FROM + BRIDGE_TO) / 2, radius = 30 },
        { centre = Stream.Points[1], radius = 18 },
        { centre = Stream.Points[#Stream.Points], radius = 24 },
    }
    for i, area in areas do
        if i % 2 == 0 and isClearOf(area.centre, 0, avoid) then
            local side = if rng:NextNumber() < 0.5 then -1 else 1
            local offset = Vector3.new(side * rng:NextNumber(7, 11), 0, rng:NextNumber(-4, 4))
            paintTerrain(area.centre + offset, rng:NextNumber(5, 9), Enum.Material.Grass)
        end
    end
end

-- One prop in a wayside group: kit, prop, and its spot and turn (degrees) in the group's frame.
type Piece = { kit: string, prop: string, at: Vector3, turn: number, lying: boolean? }

-- Small things the Restorers left by the trails: stashes, woodpiles, a cart, a lean-to.
local WAYSIDE: { { Piece } } = {
    {
        { kit = CAMP_KIT, prop = "VV_Prop_Crate_A", at = Vector3.new(0, 0, 0), turn = 8 },
        { kit = CAMP_KIT, prop = "VV_Prop_Crate_A", at = Vector3.new(3.4, 0, 0.6), turn = -14 },
        { kit = CAMP_KIT, prop = "VV_Prop_Crate_A", at = Vector3.new(1.6, 2.9, 0.3), turn = 30 },
        { kit = CAMP_KIT, prop = "VV_Prop_Barrel_A", at = Vector3.new(-2.8, 0, 1.2), turn = 0 },
        { kit = CAMP_KIT, prop = "VV_Prop_Fence_8", at = Vector3.new(0.6, 0, -2.6), turn = 4 },
    },
    {
        { kit = GROVE_KIT, prop = "VV_Prop_Log_Fallen", at = Vector3.new(0, 0, 0), turn = 80 },
        { kit = GROVE_KIT, prop = "VV_Prop_Stump_A", at = Vector3.new(6, 0, 3), turn = 20 },
        { kit = QuarryKit.Name, prop = "VV_Quarry_Crate_A", at = Vector3.new(-5, 0, 3), turn = -25 },
    },
    {
        { kit = QuarryKit.Name, prop = "VV_Quarry_MineCart_A", at = Vector3.new(0, 0, 0), turn = 15 },
        { kit = QuarryKit.Name, prop = "VV_Quarry_Crate_A", at = Vector3.new(3.6, 0, -1), turn = -10 },
        { kit = QuarryKit.Name, prop = "VV_Quarry_Ladder_8_A", at = Vector3.new(-3, 0.65, 2), turn = 70, lying = true },
        { kit = QuarryKit.Name, prop = "VV_Quarry_Pebbles_A", at = Vector3.new(1, 0, 4), turn = 0 },
    },
    {
        { kit = MeadowFinds.KitName, prop = "VV_Valley_FallenColumn_A", at = Vector3.new(0, 0, 0), turn = 35 },
        { kit = MeadowFinds.KitName, prop = "VV_Valley_ColumnDrum", at = Vector3.new(7, 0, 4), turn = 10 },
        { kit = MeadowFinds.StoneKitName, prop = "VV_Valley_BoulderCluster_B", at = Vector3.new(-6, 0, -4), turn = 0 },
    },
    {
        { kit = QuarryKit.Name, prop = "VV_Quarry_Scaffold_8x8_A", at = Vector3.new(0, 0, 0), turn = 0 },
        { kit = QuarryKit.Name, prop = "VV_Quarry_Crate_A", at = Vector3.new(-2, 0, 3), turn = 12 },
        { kit = CAMP_KIT, prop = "VV_Prop_Barrel_A", at = Vector3.new(2.4, 0, 3.2), turn = 0 },
    },
    {
        { kit = QuarryKit.Name, prop = "VV_Quarry_ToolShed_A", at = Vector3.new(0, 0, 0), turn = 0 },
        { kit = CAMP_KIT, prop = "VV_Prop_Barrel_A", at = Vector3.new(5.6, 0, 2), turn = 0 },
        { kit = QuarryKit.Name, prop = "VV_Quarry_Crate_A", at = Vector3.new(-5.4, 0, 2.4), turn = 20 },
        { kit = GROVE_KIT, prop = "VV_Prop_Log_Fallen", at = Vector3.new(0, 0, 7), turn = 95 },
    },
}

-- Places one wayside group with its front (+Z) towards `facing`. Missing props are skipped.
local function placeWayside(group: { Piece }, at: Vector3, facing: Vector3, parent: Instance)
    local frame = CFrame.lookAt(at, at - facing)
    for _, piece in group do
        local ground = frame * CFrame.new(piece.at) * CFrame.Angles(0, math.rad(piece.turn), 0)
        if piece.lying then
            ground *= CFrame.Angles(math.rad(90), 0, 0)
        end
        local part = Kit.place(piece.kit, piece.prop, piece.prop, ground, nil, parent)
        if part ~= nil and piece.prop == "VV_Quarry_Pebbles_A" then
            part.CanCollide = false
        end
    end
end

--[[
    Wayside groups a little off the trails, facing them, every so often: kept clear of
    the places, the stream and the finds (`keepOut`, which also holds the trails).
]]
local function buildWayside(corridors: { Trails.Area }, keepOut: { MeadowFinds.Area }, parent: Instance)
    local folder = Build.folder("Wayside", parent)
    local rng = Random.new(8128)
    local placed: { Trails.Area } = {}
    local nextGroup = 1
    for i = 5, #corridors, 11 do
        local area = corridors[i]
        for _ = 1, 6 do
            local angle = rng:NextNumber(0, math.pi * 2)
            local away = Vector3.new(math.sin(angle), 0, math.cos(angle))
            local spot = area.centre + away * (area.radius + rng:NextNumber(6, 10))
            if isClearOf(spot, 5, keepOut) and isClearOf(spot, 40, placed) then
                placeWayside(WAYSIDE[nextGroup], spot, -away, folder)
                table.insert(placed, { centre = spot, radius = 0 })
                nextGroup = nextGroup % #WAYSIDE + 1
                break
            end
        end
    end
end

--[[
    The open meadows between the places: finds from MeadowFinds, small copses, and a few
    resource nodes beside the finds so a detour pays. `corridors` keep scatter off the trails.
]]
local function buildMeadows(world: Instance, corridors: { Trails.Area })
    local keepOut = meadowKeepOut(corridors)
    MeadowFinds.build(keepOut, world)

    local meadow = Build.folder("Meadows", world)
    for _, copse in
        {
            Vector3.new(380, 0, 382),
            Vector3.new(-318, 0, 300),
            Vector3.new(470, 0, -205),
            Vector3.new(-318, 0, -255),
            Vector3.new(-30, 0, -310),
            Vector3.new(-250, 0, 60),
        }
    do
        for i = 0, 3 do
            local angle = math.rad(i * 97 + copse.X)
            local radius = if i == 0 then 0 else 9 + (i % 2) * 5
            tree(copse + Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius), 20 + (i % 3) * 5, meadow)
        end
    end
    local nodes = Build.folder("ResourceNodes", meadow)
    for _, spec in MEADOW_NODES do
        node(spec.name, spec.kind, spec.size, spec.at, spec.color, nodes)
    end
    buildWayside(corridors, keepOut, meadow)
end

local function buildGreyboxBench(benchFacing: CFrame, camp: Instance)
    Build.part(
        "VV_Restorer_Workbench_Legs",
        Vector3.new(8, 3, 4),
        benchFacing + Vector3.new(0, 1.5, 0),
        Palette.Timber,
        camp,
        {
            material = Enum.Material.Wood,
        }
    )
    local benchTop = Build.part(
        "VV_Restorer_Workbench_Top",
        Vector3.new(9, 0.6, 4.6),
        benchFacing + Vector3.new(0, 3.3, 0),
        Palette.Brass,
        camp,
        { material = Enum.Material.Metal }
    )
    CollectionService:AddTag(benchTop, "Workbench")
    Build.part(
        "VV_Restorer_Workbench_Vice",
        Vector3.new(1.6, 1.4, 1.6),
        benchFacing * CFrame.new(-3, 4.3, 0),
        Palette.BrassShadow,
        camp,
        { material = Enum.Material.Metal }
    )
end

-- Lamps, crates, barrels and fences around the square; only with the Camp kit.
local function buildCampScatter(camp: Instance)
    if not Kit.has(CAMP_KIT, "VV_Prop_Lamppost_A") then
        return
    end
    for _, angle in { 120, 170, 250, 330, 10 } do
        local radians = math.rad(angle)
        local spot = CFrame.new(CAMP.X + math.sin(radians) * 44, 0, CAMP.Z + math.cos(radians) * 44)
        Kit.place(CAMP_KIT, "VV_Prop_Lamppost_A", "VV_Prop_Lamppost_A", spot, nil, camp)
        local light = Kit.place(CAMP_KIT, "VV_Prop_Lamppost_A_Light", "VV_Prop_Lamppost_A_Light", spot, nil, camp)
        if light ~= nil then
            light.Material = Enum.Material.Neon
            light.CanCollide = false
            light.CastShadow = false
            local glow = Instance.new("PointLight")
            glow.Color = light.Color
            glow.Range = 16
            glow.Brightness = 1
            glow.Shadows = false
            glow.Parent = light
        end
    end
    -- Crates and barrels by the workshop.
    for i, offset in { Vector3.new(-48, 0, 58), Vector3.new(-45, 0, 54), Vector3.new(-12, 0, 56) } do
        local propName = if i == 2 then "VV_Prop_Barrel_A" else "VV_Prop_Crate_A"
        Kit.place(CAMP_KIT, propName, propName, CFrame.new(CAMP + offset) * CFrame.Angles(0, i * 0.6, 0), nil, camp)
    end
    -- Wood, crates and a lean-to between the houses.
    -- (The first keeps clear of the Salvager's boat.)
    for i, angle in { 232, 290, 330 } do
        local spot = campRing(angle, 50)
        placeWayside(WAYSIDE[({ 1, 2, 5 })[i]], spot, (spot - CAMP).Unit, camp)
    end
    -- A fence along the Camp's side of the stream, the whole way between the Camp and
    -- the Quarry, with a gap where the bridge crosses.
    local bridgeFrom, bridgeTo = BRIDGE_FROM, BRIDGE_TO
    for _, spot in Stream.bank(13, 8) do
        if spot.at.Z > CAMP.Z + 110 or spot.at.Z < CAMP.Z - 95 then
            continue
        end
        -- Distance from the bridge's line.
        local line = Vector3.new(bridgeTo.X - bridgeFrom.X, 0, bridgeTo.Z - bridgeFrom.Z)
        local t = math.clamp((spot.at - bridgeFrom):Dot(line) / line:Dot(line), 0, 1)
        if (spot.at - (bridgeFrom + line * t)).Magnitude < 12 then
            continue
        end
        -- Fence pieces run along their X: turn the look-at frame a quarter so X follows the stream.
        local ground = CFrame.lookAt(spot.at, spot.at + spot.along) * CFrame.Angles(0, math.rad(90), 0)
        Kit.place(CAMP_KIT, "VV_Prop_Fence_8", "VV_Prop_Fence_8", ground, nil, camp)
    end
end

-- The World Gate (sealed until Region II) and the Tinker's Shop with its shopkeeper,
-- on the open east side of the square. Only with the CampExtras art.
local function buildCampExtras(camp: Instance)
    local centre = Vector3.new(CAMP.X, 0, CAMP.Z)
    local function facingSquare(angleDegrees: number, radius: number): CFrame
        local radians = math.rad(angleDegrees)
        local spot = centre + Vector3.new(math.sin(radians) * radius, 0, math.cos(radians) * radius)
        return CFrame.lookAt(spot, centre) * TURN_ROUND
    end

    -- North of the Quarry bridge lane (at about 111), so it never stands in the way.
    local gateGround = facingSquare(128, 66)
    if Kit.place(CAMP_EXTRAS, "VV_Restorer_WorldGate", "VV_Restorer_WorldGate", gateGround, nil, camp) ~= nil then
        local glow =
            Kit.place(CAMP_EXTRAS, "VV_Restorer_WorldGate_Glow", "VV_Restorer_WorldGate_Glow", gateGround, nil, camp)
        if glow ~= nil then
            -- Dark until the gate is unlocked in a later region.
            glow.Color = Palette.CaveMid
            glow.Material = Enum.Material.SmoothPlastic
            glow.CanCollide = false
            glow:SetAttribute("UnlockedColor", Palette.CoreTeal)
            -- Lit teal for a player whose Guardian has woken (client GuardianAwakening).
            CollectionService:AddTag(glow, "WorldGateGlow")
        end
        local portal = Kit.place(
            CAMP_EXTRAS,
            "VV_Restorer_WorldGate_Portal",
            "VV_Restorer_WorldGate_Portal",
            gateGround,
            nil,
            camp
        )
        if portal ~= nil then
            CollectionService:AddTag(portal, "WorldGatePortal")
            -- Sealed: a faint shimmering sheet that blocks the way through.
            portal.Color = Palette.TealDeep
            portal.Material = Enum.Material.ForceField
            portal.Transparency = 0.4
            portal.CastShadow = false
        end
        local label = Build.label(
            "World Gate",
            "Sealed · the way to new regions",
            gateGround.Position + Vector3.new(0, 30, 0),
            camp,
            120
        )
        label:SetAttribute("AwakenedSubtitle", "Connected · not yet reachable")
        CollectionService:AddTag(label, "WorldGateLabel")
        -- Where the Shattered Desert's hologram hangs once the Guardian wakes: its
        -- underside centre, facing the square.
        local spot = Build.part(
            "WorldGateProjection",
            Vector3.new(1, 1, 1),
            gateGround * CFrame.new(0, 34, 0),
            Palette.CoreTeal,
            camp,
            { transparency = 1, canCollide = false, castShadow = false }
        )
        spot.CanQuery = false
        spot.CanTouch = false
        CollectionService:AddTag(spot, "WorldGateProjection")
    end

    local shopGround = facingSquare(68, 60)
    if Kit.place(CAMP_EXTRAS, "VV_Restorer_TinkerShop", "VV_Restorer_TinkerShop", shopGround, nil, camp) ~= nil then
        -- The shopkeeper stands behind the middle of the counter.
        local keeper =
            Kit.place(CAMP_EXTRAS, "VV_NPC_Tinker", "VV_NPC_Tinker", shopGround * CFrame.new(0, 0, -3.6), nil, camp)
        if keeper ~= nil then
            keeper.CanCollide = false
            keeper:SetAttribute("DialogueId", "Tinker")
            CollectionService:AddTag(keeper, "DialogueNpc")
        end
        Build.label("Tinker's Shop", "Opening soon", shopGround.Position + Vector3.new(0, 24, 0), camp, 120)
    end
end

-- The Camp stream in Terrain, from the spring in the south hill to the intake by the Basin.
local function buildStream(world: Instance)
    -- A deeper pool for the waterwheel, so its lower half turns in water.
    Stream.build(world, { WHEEL_AT })
end

--[[
    The Camp's ground: warm grey cobbles in the middle with an uneven edge, reaching under
    every building and out along lanes to the trails, and worn earth where it meets the
    meadow. No part lies on top, so the Camp grows out of the same ground as the valley.
]]
local function paintCampGround()
    local rng = Random.new(2507)
    -- Worn earth where the Camp meets the meadow.
    for _ = 1, 30 do
        local angle = rng:NextNumber(0, math.pi * 2)
        local spot = CAMP + Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(66, 86)
        paintTerrain(spot, rng:NextNumber(4, 9), Enum.Material.Ground)
    end
    -- The cobbled square, with an uneven edge that reaches out under the houses.
    paintTerrain(CAMP, 58, Enum.Material.Cobblestone)
    for _ = 1, 34 do
        local angle = rng:NextNumber(0, math.pi * 2)
        local spot = CAMP + Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(52, 68)
        paintTerrain(spot, rng:NextNumber(6, 12), Enum.Material.Cobblestone)
    end
    -- Cobbles under and in front of every building, so nothing grows indoors.
    for _, angle in { 150, 230, 270, 310, 350, 30 } do
        paintTerrain(campRing(angle, 64), 13, Enum.Material.Cobblestone)
    end
    paintTerrain(campRing(BOAT_ANGLE, BOAT_RADIUS), 17, Enum.Material.Cobblestone) -- the Salvager's boat
    paintTerrain(CAMP + Vector3.new(-30, 0, 70), 18, Enum.Material.Cobblestone) -- workshop
    paintTerrain(campRing(68, 62), 16, Enum.Material.Cobblestone) -- Tinker's Shop
    paintTerrain(campRing(128, 68), 15, Enum.Material.Cobblestone) -- World Gate
    -- Cobbled lanes out to the trail arches and the Quarry bridge, so the paths run on
    -- from the square instead of starting in the grass.
    for _, exit in { campExit(250), campExit(170), BRIDGE_FROM } do
        local outward = Vector3.new(exit.X - CAMP.X, 0, exit.Z - CAMP.Z).Unit
        paintLane(CAMP + outward * 50, exit + outward * 10, 7, Enum.Material.Cobblestone)
    end
end

-- The Camp's two houses and their jobs (angles round the square, 0 = south).
local CAMP_HOUSES = {
    { angle = 270, height = 18, variant = "C", name = "Storehouse", subtitle = "Your stores, and room for more" },
    { angle = 350, height = 14, variant = "A", name = "Restorer's Lodge", subtitle = "Rest, and remember" },
}

local function buildCamp(world: Instance)
    local camp = Build.folder("RestorersCamp", world)

    local spawn = Instance.new("SpawnLocation")
    spawn.Name = "CampSpawn"
    spawn.Anchored = true
    spawn.Size = Vector3.new(12, 1, 12)
    spawn.CFrame = CFrame.lookAt(CAMP + Vector3.new(0, 0.5, 30), BASIN + Vector3.new(0, 0.5, 0))
    spawn.Color = Palette.Brass
    spawn.Material = Enum.Material.Metal
    spawn.Neutral = true
    spawn.Duration = 0
    spawn.Parent = camp
    -- With the Camp kit, the stone-and-brass pad is the visible spawn; the SpawnLocation stays as the marker.
    local padGround = spawn.CFrame * CFrame.new(0, -0.5, 0) * TURN_ROUND
    if Kit.place(CAMP_KIT, "VV_Restorer_SpawnPad", "VV_Restorer_SpawnPad", padGround, nil, camp) ~= nil then
        spawn.Transparency = 1
        spawn.CanCollide = false
    end

    -- The houses round the square, each with a job (the north side stays open for the view of
    -- the Guardian).
    for _, house in CAMP_HOUSES do
        local angle = house.angle
        local radians = math.rad(angle)
        local x = CAMP.X + math.sin(radians) * 62
        local z = CAMP.Z + math.cos(radians) * 62
        local facing = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(CAMP.X, 0, CAMP.Z))
        local height = house.height
        local houseName = `VV_Restorer_House_16_{house.variant}`
        -- Kit houses include their roof and have the door on +Z, facing the square.
        Build.label(house.name, house.subtitle, Vector3.new(x, height + 8, z), camp, 110)
        if house.name == "Restorer's Lodge" then
            -- In front of its door: "Remember" replays this player's awakenings (client
            -- MemoriesController).
            local memories = Build.part(
                "LodgeMemories",
                Vector3.new(2, 2, 2),
                facing * CFrame.new(0, 3, -10.5),
                Palette.Brass,
                camp,
                { transparency = 1, canCollide = false, castShadow = false }
            )
            memories.CanQuery = false
            memories.CanTouch = false
            CollectionService:AddTag(memories, "LodgeMemories")
            -- (Read as you walk up to the door.)
            EchoWritings.place("Camp", facing * CFrame.new(0, 0, -22) * TURN_ROUND, camp)
        end
        if Kit.place(CAMP_KIT, houseName, houseName, facing * TURN_ROUND, nil, camp) ~= nil then
            continue
        end
        Build.part(
            "VV_Restorer_House_16_A",
            Vector3.new(16, height, 16),
            facing + Vector3.new(0, height / 2, 0),
            Palette.Plaster,
            camp
        )
        Build.part(
            "VV_Restorer_Roof_16_A",
            Vector3.new(18, 3, 18),
            facing + Vector3.new(0, height + 1.5, 0),
            Palette.RoofRed,
            camp
        )
    end

    -- The Salvager's boat, open to the square: the expeditions.
    local boatSpot = campRing(BOAT_ANGLE, BOAT_RADIUS)
    SalvagerBoat.build(CFrame.lookAt(boatSpot, Vector3.new(CAMP.X, 0, CAMP.Z)) * TURN_ROUND, camp)
    Build.label("The Salvager's Boat", "New jobs every day", boatSpot + Vector3.new(0, 24, 0), camp, 110)

    -- Workshop and a waterwheel on a small stream.
    local workshopSpot = Vector3.new(CAMP.X - 30, 0, CAMP.Z + 70)
    local workshopFacing = CFrame.lookAt(workshopSpot, Vector3.new(CAMP.X, 0, CAMP.Z)) * TURN_ROUND
    if Kit.place(CAMP_KIT, "VV_Restorer_Workshop", "VV_Restorer_Workshop", workshopFacing, nil, camp) == nil then
        Build.onGround(
            "VV_Restorer_Workshop",
            Vector3.new(24, 16, 16),
            workshopSpot.X,
            0,
            workshopSpot.Z,
            Palette.Timber,
            camp
        )
    end
    buildStream(camp)
    -- The waterwheel turns in the stream (axle along X, across the flow), set low enough
    -- that its paddles dip into the water.
    local wheelGround = CFrame.new(WHEEL_AT.X, Stream.SurfaceY - 1.6, WHEEL_AT.Z)
    local wheel = Kit.place(CAMP_KIT, "VV_Restorer_Waterwheel_18", "VV_Restorer_Waterwheel_18", wheelGround, nil, camp)
    if wheel ~= nil then
        Kit.place(CAMP_KIT, "VV_Restorer_Waterwheel_Frame", "VV_Restorer_Waterwheel_Frame", wheelGround, nil, camp)
        wheel.CanCollide = false
    else
        wheel = Build.part(
            "VV_Restorer_Waterwheel_18",
            Vector3.new(4, 18, 18),
            CFrame.new(WHEEL_AT.X, 6.8, WHEEL_AT.Z),
            Palette.Timber,
            camp,
            { shape = Enum.PartType.Cylinder, material = Enum.Material.Wood }
        )
    end
    (wheel :: BasePart):SetAttribute("SpinSecondsPerTurn", 8)
    -- Spray where the paddles meet the water.
    local splash = Build.part(
        "VV_Water_WheelSplash",
        Vector3.new(4, 0.2, 6),
        CFrame.new(WHEEL_AT.X, Stream.SurfaceY, WHEEL_AT.Z),
        Palette.River,
        camp,
        { transparency = 1, canCollide = false, castShadow = false }
    )
    splash.CanQuery = false
    local spray = Instance.new("ParticleEmitter")
    spray.Color = ColorSequence.new(Color3.fromHex("#EAF7FA"))
    spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) })
    spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
    spray.Lifetime = NumberRange.new(0.4, 0.8)
    spray.Speed = NumberRange.new(3, 7)
    spray.SpreadAngle = Vector2.new(35, 35)
    spray.Acceleration = Vector3.new(0, -25, 0)
    spray.Rate = 30
    spray.EmissionDirection = Enum.NormalId.Top
    spray.Parent = splash
    local boardGround = CFrame.new(CAMP.X + 18, 0, CAMP.Z + 10)
    local board =
        Kit.place(CAMP_KIT, "VV_Restorer_ExpeditionBoard", "VV_Restorer_ExpeditionBoard", boardGround, nil, camp)
    if board == nil then
        board = Build.onGround(
            "VV_Restorer_ExpeditionBoard",
            Vector3.new(8, 6, 1),
            CAMP.X + 18,
            0,
            CAMP.Z + 10,
            Palette.Timber,
            camp
        )
    end
    -- The notice board holds the Restorer's Guide (controls and basics).
    CollectionService:AddTag(board :: BasePart, "GuideBoard")

    -- The crafting workbench, a few steps left of the spawn so new players pass it.
    local benchSpot = CAMP + Vector3.new(-22, 0, 22)
    local benchFacing = CFrame.lookAt(benchSpot, Vector3.new(CAMP.X, 0, CAMP.Z + 30))
    -- The Restorer's Forge-Bench (ForgeKit) when imported, else the Camp kit's bench.
    -- The ForgeKit export faces -Z (turned to face the square), so no half turn here.
    local bench = Kit.place(FORGE_KIT, "VV_Restorer_Forge_Main", "VV_Restorer_Forge", benchFacing, nil, camp)
    if bench ~= nil then
        for _, piece in { "VV_Restorer_Forge_Glow", "VV_Restorer_Forge_Lamp" } do
            local glow = Kit.place(FORGE_KIT, piece, piece, benchFacing, nil, bench)
            if glow ~= nil and glow:IsA("BasePart") then
                glow.Material = Enum.Material.Neon
                glow.CanCollide = false
                glow.CastShadow = false
                if piece == "VV_Restorer_Forge_Glow" then
                    glow.Color = Palette.CoreTeal
                    local light = Instance.new("PointLight")
                    light.Color = Palette.CoreTeal
                    light.Range = 14
                    light.Brightness = 1.6
                    light.Parent = glow
                else
                    local light = Instance.new("PointLight")
                    light.Color = Color3.fromHex("#FFC877")
                    light.Range = 16
                    light.Brightness = 1.2
                    light.Parent = glow
                end
            end
        end
    else
        bench =
            Kit.place(CAMP_KIT, "VV_Restorer_Workbench", "VV_Restorer_Workbench", benchFacing * TURN_ROUND, nil, camp)
    end
    if bench ~= nil then
        CollectionService:AddTag(bench, "Workbench")
    else
        buildGreyboxBench(benchFacing, camp)
    end
    local forge = bench ~= nil and bench.Name == "VV_Restorer_Forge"
    Build.label(
        if forge then "Restorer's Forge" else "Workbench",
        "Craft parts here",
        benchSpot + Vector3.new(0, if forge then 14 else 9, 0),
        camp,
        90
    )

    -- The dungeon's stone, to the right behind you as you arrive (tidy ground is laid there).
    local stoneSpot = campRing(30, 58)
    DungeonStone.build(CFrame.lookAt(stoneSpot, Vector3.new(CAMP.X, 0, CAMP.Z)), camp)

    buildCampScatter(camp)
    buildCampExtras(camp)

    Build.label("Restorer's Camp", "Safe zone · Level 1 to 10", CAMP + Vector3.new(0, 30, 0), camp)
end

-- Kit props placed with a random turn, size and slight lean. Missing props are skipped.
local function scatterProp(
    propName: string,
    position: Vector3,
    scale: number,
    lean: number,
    rng: Random,
    parent: Instance
)
    local ground = CFrame.new(position.X, 0, position.Z)
        * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
        * CFrame.Angles(math.rad(rng:NextNumber(-lean, lean)), 0, math.rad(rng:NextNumber(-lean, lean)))
    return Kit.place(GROVE_KIT, propName, propName, ground, Vector3.one * scale, parent)
end

-- Where the Groundskeeper stands, from the Grove centre: 45 studs deeper in, away from
-- the Camp, so the walk in crosses the clearing and passes the garden gate first.
local KEEPER_OFFSET = Vector3.new(-43, 0, -14)
-- The nursery's trellis gate, well out in front of him (see NURSERY).
local GARDEN_GATE_OFFSET = Vector3.new(3, 0, 5)
-- The crystal nook (the scanner tutorial), on the north side of the clearing.
local CRYSTAL_NOOK_OFFSET = Vector3.new(-30, 0, -85)

-- Spots the flora keeps clear of: the Groundskeeper's garden and its gate, the resource
-- nodes, the crystal nook and the workshop. `garden` spots are the nursery's own.
local GROVE_KEEP_CLEAR: { { offset: Vector3, radius: number, garden: boolean? } } = {
    { offset = KEEPER_OFFSET, radius = 40, garden = true },
    { offset = GARDEN_GATE_OFFSET, radius = 12, garden = true },
    { offset = CRYSTAL_NOOK_OFFSET, radius = 18 },
    { offset = Vector3.new(80, 0, 70), radius = 20 },
    { offset = Vector3.new(-5, 0, -40), radius = 6 },
    { offset = Vector3.new(35, 0, -45), radius = 6 },
    { offset = Vector3.new(-55, 0, 25), radius = 6 },
    { offset = Vector3.new(50, 0, 20), radius = 6 },
    { offset = Vector3.new(10, 0, 55), radius = 6 },
    { offset = Vector3.new(-20, 0, 45), radius = 6 },
    { offset = Vector3.new(60, 0, -10), radius = 6 },
    { offset = Vector3.new(-25, 0, 22), radius = 6 },
}

-- The Grove clearing's outline: overlapping round lobes, so the clearing is an uneven
-- blob instead of another circle. Offsets from the Grove centre.
type Lobe = { at: Vector3, radius: number }
local GROVE_SOIL: { Lobe } = {
    { at = Vector3.new(0, 0, 0), radius = 84 },
    { at = Vector3.new(-52, 0, 30), radius = 58 },
    { at = Vector3.new(46, 0, -42), radius = 60 },
    { at = Vector3.new(-40, 0, -62), radius = 50 },
    { at = Vector3.new(58, 0, 44), radius = 50 },
    { at = Vector3.new(-78, 0, -18), radius = 40 },
}

-- How far the soil reaches from the Grove centre in the direction `angle` (radians).
local function groveEdge(angle: number): number
    local dx, dz = math.sin(angle), math.cos(angle)
    local reach = 0
    for _, lobe in GROVE_SOIL do
        local along = dx * lobe.at.X + dz * lobe.at.Z
        local across2 = lobe.at.X * lobe.at.X + lobe.at.Z * lobe.at.Z - along * along
        local inside2 = lobe.radius * lobe.radius - across2
        if inside2 >= 0 then
            reach = math.max(reach, along + math.sqrt(inside2))
        end
    end
    return reach
end

-- Whether a spot (offset from the Grove centre) is inside the clearing, at least
-- `margin` studs in from its edge.
local function insideGroveClearing(offset: Vector3, margin: number): boolean
    local flat = Vector3.new(offset.X, 0, offset.Z)
    for _, lobe in GROVE_SOIL do
        if (flat - lobe.at).Magnitude < lobe.radius - margin then
            return true
        end
    end
    return false
end

-- The garden fence runs right across the clearing through the gate, square to the way
-- in from the Camp (TOWARD_CAMP, the way the Groundskeeper faces).
local TOWARD_CAMP = (Vector3.new(CAMP.X, 0, CAMP.Z) - (GROVE + KEEPER_OFFSET)).Unit

-- Whether a spot (offset from the Grove centre) is on the garden fence's line.
local function onGardenFence(offset: Vector3, margin: number): boolean
    local across = (Vector3.new(offset.X, 0, offset.Z) - GARDEN_GATE_OFFSET):Dot(TOWARD_CAMP)
    return math.abs(across) < margin and insideGroveClearing(offset, 0)
end

local function groveSpotIsClear(offset: Vector3): boolean
    for _, keep in GROVE_KEEP_CLEAR do
        if (offset - keep.offset).Magnitude < keep.radius then
            return false
        end
    end
    return not onGardenFence(offset, 5)
end

--[[
    The Grove's trees and undergrowth from the art kit: an uneven ring of mixed species,
    a landmark tree, fallen logs and scattered undergrowth. A fixed seed keeps the
    layout the same on every server.
]]
local function buildGroveFlora(grove: Instance)
    local flora = Build.folder("Flora", grove)
    local rng = Random.new(1207)

    local species: { string } = {}
    for _, name in { "VV_Prop_Tree_A", "VV_Prop_Tree_B", "VV_Prop_Tree_C", "VV_Prop_Tree_Pine", "VV_Prop_Tree_Willow" } do
        if Kit.has(GROVE_KIT, name) then
            table.insert(species, name)
        end
    end

    -- Trees in a few clumps round the clearing's edge, with wide gaps between them (and
    -- the side towards the Camp left open), instead of an even ring.
    type Clump = { angle: number, count: number }
    local clumps: { Clump } = {
        { angle = 10, count = 4 },
        { angle = 122, count = 3 },
        { angle = 168, count = 5 },
        { angle = 218, count = 3 },
        { angle = 268, count = 4 },
        { angle = 322, count = 3 },
    }
    for _, clump in clumps do
        local angle = math.rad(clump.angle)
        local radius = groveEdge(angle) + 10
        local centre = Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
        for k = 1, clump.count do
            local offset = centre
                + if k == 1 then Vector3.zero else Vector3.new(rng:NextNumber(-13, 13), 0, rng:NextNumber(-13, 13))
            if not groveSpotIsClear(offset) then
                continue
            end
            local name = species[rng:NextInteger(1, #species)]
            if rng:NextNumber() < 0.15 and Kit.has(GROVE_KIT, "VV_Prop_Tree_Dead") then
                name = "VV_Prop_Tree_Dead"
            end
            local size = Kit.size(GROVE_KIT, name) :: Vector3
            local height = if k == 1 then rng:NextNumber(30, 38) else rng:NextNumber(16, 30)
            scatterProp(name, GROVE + offset, height / size.Y, 4, rng, flora)
        end
    end

    -- Two small copses out in the clearing break up the open middle.
    for _, copse in { Vector3.new(-62, 0, 52), Vector3.new(62, 0, -74) } do
        for k = 1, 3 do
            local offset = copse + Vector3.new(rng:NextNumber(-9, 9), 0, rng:NextNumber(-9, 9))
            if k == 1 or groveSpotIsClear(offset) then
                local name = species[rng:NextInteger(1, #species)]
                local size = Kit.size(GROVE_KIT, name) :: Vector3
                scatterProp(name, GROVE + offset, rng:NextNumber(18, 28) / size.Y, 2, rng, flora)
            end
        end
    end

    -- A landmark: one huge ancient tree at the clearing's north-east edge.
    if Kit.has(GROVE_KIT, "VV_Prop_Tree_Hero") then
        scatterProp("VV_Prop_Tree_Hero", GROVE + Vector3.new(68, 0, -78), 1, 0, rng, flora)
    end
    -- Fallen logs between the trees.
    for _, offset in { Vector3.new(-88, 0, 40), Vector3.new(30, 0, 92), Vector3.new(92, 0, -20) } do
        scatterProp("VV_Prop_Log_Fallen", GROVE + offset, rng:NextNumber(0.9, 1.2), 0, rng, flora)
    end

    -- Undergrowth: bushes, flowers, ferns, grass, mushrooms and stumps, never on paths to nodes.
    local undergrowth = {
        { name = "VV_Prop_Bush_A", count = 16, min = 0.8, max = 1.5 },
        { name = "VV_Prop_FlowerClump_A", count = 22, min = 0.8, max = 1.4 },
        { name = "VV_Prop_Fern_A", count = 16, min = 0.8, max = 1.5 },
        { name = "VV_Prop_GrassTuft_A", count = 26, min = 0.8, max = 1.6 },
        { name = "VV_Prop_Mushrooms_A", count = 8, min = 0.8, max = 1.3 },
        { name = "VV_Prop_Stump_A", count = 4, min = 0.8, max = 1.2 },
    }
    for _, kind in undergrowth do
        if not Kit.has(GROVE_KIT, kind.name) then
            continue
        end
        local placed, tries = 0, 0
        while placed < kind.count and tries < kind.count * 6 do
            tries += 1
            local angle = rng:NextNumber(0, math.pi * 2)
            local radius = rng:NextNumber(35, groveEdge(angle) + 10)
            local offset = Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
            if groveSpotIsClear(offset) then
                local part = scatterProp(kind.name, GROVE + offset, rng:NextNumber(kind.min, kind.max), 0, rng, flora)
                if part ~= nil and kind.name ~= "VV_Prop_Stump_A" then
                    part.CanCollide = false
                    part.CanQuery = false
                end
                placed += 1
            end
        end
    end
end

--[[
    The Grove's ground: the clearing stays short and leafy so its nodes are easy to see,
    tall grass grows in drifts round its edge among the trees, and there is a little worn
    earth by each node where the Restorers worked.
]]
local function paintGroveGround(corridors: { Trails.Area })
    local rng = Random.new(1810)
    for step = 0, 29 do
        local angle = math.rad(step * 12 + rng:NextNumber(-4, 4))
        local radius = groveEdge(angle) + rng:NextNumber(-6, 22)
        local spot = Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
        local size = rng:NextNumber(9, 16)
        local clear = true
        for _, keep in GROVE_KEEP_CLEAR do
            if (spot - keep.offset).Magnitude < keep.radius + size + 3 then
                clear = false
                break
            end
        end
        if clear and isClearOf(GROVE + spot, size, corridors) then
            paintTerrain(GROVE + spot, size, Enum.Material.Grass)
        end
    end
    for _, keep in GROVE_KEEP_CLEAR do
        if keep.radius <= 6 then
            paintTerrain(
                GROVE + keep.offset + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)),
                5,
                Enum.Material.Ground
            )
        end
    end
    -- The Groundskeeper's old standing place: worn paving with moss breaking through,
    -- an uneven patch rather than a ring.
    for _ = 1, 14 do
        local angle = rng:NextNumber(0, math.pi * 2)
        local spot = GROVE + KEEPER_OFFSET + Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(0, 12)
        local material = if rng:NextNumber() < 0.6 then Enum.Material.Slate else Enum.Material.Cobblestone
        paintTerrain(spot, rng:NextNumber(4, 8), material)
    end
    for _ = 1, 6 do
        local angle = rng:NextNumber(0, math.pi * 2)
        local spot = GROVE + KEEPER_OFFSET + Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(4, 16)
        paintTerrain(spot, rng:NextNumber(1.5, 3), Enum.Material.LeafyGrass)
    end
end

-- Cracked slabs round the Groundskeeper's feet and a few fallen stones from what once
-- stood there (Ruins and Valley kits; skipped without them).
local function dressGroundskeeperSpot(grove: Instance)
    local folder = Build.folder("KeeperSpot", grove)
    local rng = Random.new(2918)
    for i = 1, 7 do
        local angle = math.rad(i * (360 / 7) + rng:NextNumber(-18, 18))
        local spot = GROVE + KEEPER_OFFSET + Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(10, 16)
        -- Each a hair higher than the last, so overlapping slabs never share a plane.
        local ground = CFrame.new(spot + Vector3.new(0, 0.02 * i - 0.25, 0))
            * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-3, 3)))
        Kit.place(
            RuinsKit.Name,
            "VV_Ruins_FloorSlab_Cracked_8_A",
            "VV_Ruins_FloorSlab_Cracked",
            ground,
            Vector3.one * rng:NextNumber(0.6, 0.85),
            folder
        )
    end
    for i, prop in { "VV_Valley_ColumnDrum", "VV_Valley_ColumnDrum", "VV_Valley_FallenColumn_A" } do
        local angle = math.rad(40 + i * 105)
        local spot = GROVE + KEEPER_OFFSET + Vector3.new(math.sin(angle), 0, math.cos(angle)) * (20 + i * 2)
        local ground = CFrame.new(spot) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
        Kit.place(MeadowFinds.KitName, prop, prop, ground, Vector3.one * (if i == 3 then 0.8 else 1), folder)
    end
end

-- The Restorers' overgrown nursery round the Groundskeeper's garden (NurseryKit): where
-- each piece stands in his frame (X right, Z towards the Camp) and its turn in degrees.
local NURSERY_KIT = "NurseryKit"
local NURSERY: { { prop: string, at: Vector3, turn: number } } = {
    { prop = "VV_Nursery_Greenhouse_A", at = Vector3.new(30, 0, -22), turn = -15 },
    { prop = "VV_Nursery_Planter_A", at = Vector3.new(-22, 0, -12), turn = 75 },
    { prop = "VV_Nursery_Planter_B", at = Vector3.new(24, 0, 14), turn = -100 },
    -- The gate stands well out in front of him (GARDEN_GATE_OFFSET), so you walk in
    -- through it and cross the garden to reach him.
    { prop = "VV_Nursery_TrellisArch_A", at = Vector3.new(-4, 0, 50), turn = 0 },
    { prop = "VV_Nursery_TrellisRun_A", at = Vector3.new(-14.6, 0, 50), turn = 0 },
    { prop = "VV_Nursery_TrellisRun_B", at = Vector3.new(6.6, 0, 50), turn = 0 },
    { prop = "VV_Nursery_PottingBench_A", at = Vector3.new(-25, 0, 6), turn = 95 },
    { prop = "VV_Nursery_PotStack_A", at = Vector3.new(-21, 0, 12), turn = 40 },
    { prop = "VV_Nursery_SeedlingRow_A", at = Vector3.new(-18, 0, -26), turn = 20 },
    { prop = "VV_Nursery_Signpost_A", at = Vector3.new(-12, 0, 56), turn = 10 },
}

-- Places the nursery round `keeperFrame` (the Groundskeeper's spot), skipping any piece
-- that would crowd a resource node, the crystal nook or the workshop.
local function buildNursery(keeperFrame: CFrame, grove: Instance)
    if not Kit.has(NURSERY_KIT, "VV_Nursery_Planter_A") then
        return
    end
    local folder = Build.folder("Nursery", grove)
    local function crowded(ground: CFrame, prop: string): boolean
        local size = Kit.size(NURSERY_KIT, prop) or Vector3.one
        local reach = math.max(size.X, size.Z) / 2
        local offset = ground.Position - GROVE
        for _, keep in GROVE_KEEP_CLEAR do
            if
                not keep.garden
                and (Vector3.new(offset.X, 0, offset.Z) - keep.offset).Magnitude < keep.radius + reach + 3
            then
                return true
            end
        end
        return false
    end
    for _, piece in NURSERY do
        local ground = keeperFrame * CFrame.new(piece.at) * CFrame.Angles(0, math.rad(piece.turn), 0)
        if crowded(ground, piece.prop) then
            continue
        end
        Kit.place(NURSERY_KIT, piece.prop, piece.prop, ground, nil, folder)
        local glass = Kit.place(NURSERY_KIT, `{piece.prop}_Glass`, `{piece.prop}_Glass`, ground, nil, folder)
        if glass ~= nil then
            glass.Material = Enum.Material.Glass
            glass.Transparency = 0.5
            glass.CastShadow = false
        end
    end
    -- The trellis fence carries on out from both sides of the gate, right across the
    -- clearing to the trees, leaving a gap where it would crowd a resource node.
    local runs = { "VV_Nursery_TrellisRun_A", "VV_Nursery_TrellisRun_B" }
    local runSize = Kit.size(NURSERY_KIT, runs[1])
    if runSize == nil then
        return
    end
    local step = runSize.X - 0.3
    for side, from in { -14.6, 6.6 } do
        local direction = if side == 1 then -1 else 1
        for i = 1, 30 do
            local x = from + direction * step * i
            -- Mostly whole runs, with a broken one every so often.
            local prop = if (i + side) % 4 == 0 then runs[2] else runs[1]
            -- Every other run a hair forward, so the overlapping ends never share a plane.
            local ground = keeperFrame * CFrame.new(x, 0, 50 + (i % 2) * 0.15)
            if not insideGroveClearing(ground.Position - GROVE, 6) then
                break
            end
            if not crowded(ground, prop) then
                Kit.place(NURSERY_KIT, prop, prop, ground, nil, folder)
            end
        end
    end
end

-- The crystal shrine (StoneKit): three carved standing stones in a loose arc behind a
-- cracked altar slab, facing the clearing (south). Where each stands from the crystal
-- spot, and its turn in degrees. Returns false without the kit.
local CRYSTAL_SHRINE: { { prop: string, at: Vector3, turn: number } } = {
    { prop = "VV_Valley_ShrineStone_A", at = Vector3.new(-9, 0, -4), turn = 35 },
    { prop = "VV_Valley_ShrineStone_B", at = Vector3.new(-1, 0, -10), turn = -5 },
    { prop = "VV_Valley_ShrineStone_C", at = Vector3.new(8, 0, -7), turn = -40 },
    { prop = "VV_Valley_ShrineSlab_A", at = Vector3.new(0, 0, -4.5), turn = 8 },
}

local function buildCrystalShrine(spot: Vector3, parent: Instance): boolean
    if not Kit.has(MeadowFinds.StoneKitName, "VV_Valley_ShrineStone_A") then
        return false
    end
    local folder = Build.folder("CrystalShrine", parent)
    for _, piece in CRYSTAL_SHRINE do
        local ground = CFrame.new(spot + piece.at) * CFrame.Angles(0, math.rad(piece.turn), 0)
        Kit.place(MeadowFinds.StoneKitName, piece.prop, piece.prop, ground, nil, folder)
        local glow = Kit.place(
            MeadowFinds.StoneKitName,
            `{piece.prop}_Glow`,
            `{piece.prop}_Glow`,
            ground,
            Vector3.one * 1.01,
            folder
        )
        if glow ~= nil then
            glow.Material = Enum.Material.Neon
            glow.Color = Palette.TealDeep
            glow.CastShadow = false
            glow.CanCollide = false
        end
    end
    return true
end

local function buildGrove(world: Instance)
    local grove = Build.folder("ForgottenGrove", world)
    if Kit.has(GROVE_KIT, "VV_Prop_Tree_A") then
        buildGroveFlora(grove)
    else
        for i = 0, 13 do
            local angle = math.rad(i * (360 / 14) + 7)
            local radius = groveEdge(angle) + (i % 3) * 8
            tree(GROVE + Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius), 22 + (i % 4) * 4, grove)
        end
    end

    -- The Groundskeeper, facing the Camp. It is built facing its own +Z, so turn the look-at frame round.
    local keeperAt = GROVE + KEEPER_OFFSET
    local facing = CFrame.lookAt(keeperAt, Vector3.new(CAMP.X, 0, CAMP.Z)) * CFrame.Angles(0, math.pi, 0)
    -- His garden dais from the art when the place has it (he stands 0.4 up, on its top),
    -- otherwise cracked slabs and fallen stones round his feet.
    local dais = Kit.place(KEEPER_DAIS, "VV_Grove_KeeperDais_A", "VV_Grove_KeeperDais", facing, nil, grove)
    local keeper = Groundskeeper.build(if dais ~= nil then facing + Vector3.new(0, 0.4, 0) else facing, grove)
    buildNursery(facing, grove)
    -- On the path between his garden's gate and him.
    EchoWritings.place("Grove", facing * CFrame.new(0, 0, 30), grove)
    -- The repair plinth 12 studs in front of him (where his repair and awaken prompts
    -- are): each socket lights teal once its part of him is repaired.
    local plinthAt = facing * CFrame.new(0, 0, 12)
    if Kit.place(KEEPER_PLINTH, "VV_Grove_KeeperPlinth_A", "VV_Grove_KeeperPlinth", plinthAt, nil, grove) ~= nil then
        for i, componentId in { "Frame", "Actuator", "EnergySystem", "Core" } do
            local owner = keeper:FindFirstChild(componentId)
            local glowName = `VV_Grove_KeeperPlinth_A_Glow_{i}`
            local socket = Kit.place(KEEPER_PLINTH, glowName, glowName, plinthAt, Vector3.one * 1.01, owner or grove)
            if socket ~= nil then
                socket.CanCollide = false
                socket.CastShadow = false
                socket.Color = Palette.TealDeep
                socket.Material = Enum.Material.SmoothPlastic
                Build.restoredLook(socket, Palette.CoreTeal, Enum.Material.Neon)
            end
        end
    end
    if dais == nil then
        dressGroundskeeperSpot(grove)
    else
        -- The lantern crystals glow teal once his core is back, like his own heart.
        local glow = Kit.place(
            KEEPER_DAIS,
            "VV_Grove_KeeperDais_A_Glow",
            "VV_Grove_KeeperDais_Glow",
            facing,
            Vector3.one * 1.01,
            grove
        )
        local core = keeper:FindFirstChild("Core")
        if glow ~= nil and core ~= nil then
            glow.CanCollide = false
            glow.CastShadow = false
            glow.Color = Palette.TealDeep
            glow.Material = Enum.Material.SmoothPlastic
            Build.restoredLook(glow, Palette.CoreTeal, Enum.Material.Neon)
            glow.Parent = core
        end
    end

    -- Resource nodes near the Groundskeeper.
    local nodes = Build.folder("ResourceNodes", grove)
    local iron = { Vector3.new(-5, 0, -40), Vector3.new(35, 0, -45), Vector3.new(-55, 0, 25) }
    for i, offset in iron do
        node(`VV_Prop_IronVein_M_{i}`, "IronVein", Vector3.new(6, 4, 5), GROVE + offset, Palette.IronRust, nodes)
    end
    for i, offset in { Vector3.new(50, 0, 20), Vector3.new(10, 0, 55) } do
        node(`VV_Prop_CopperVein_M_{i}`, "CopperVein", Vector3.new(5, 4, 5), GROVE + offset, Palette.Copper, nodes)
    end
    for i, offset in { Vector3.new(-20, 0, 45), Vector3.new(60, 0, -10), Vector3.new(-25, 0, 22) } do
        local pile = node(
            `VV_Prop_ScrapPile_M_{i}`,
            "ScrapPile",
            Vector3.new(6, 3, 6),
            GROVE + offset,
            Palette.BrassShadow,
            nodes
        )
        if pile:GetAttribute("NodeArt") == nil then
            pile.Material = Enum.Material.CorrodedMetal
        end
    end

    -- The soft crystal cluster, tucked against an old shrine at the edge of the clearing
    -- (the scanner tutorial). The stones stand on the outer side, so the way in from the
    -- clearing is open; their carved runes glow faintly, which draws you over to scan.
    local crystalSpot = GROVE + CRYSTAL_NOOK_OFFSET
    if not buildCrystalShrine(crystalSpot, grove) then
        for _, rockOffset in { Vector3.new(-10, 0, -1), Vector3.new(-4, 0, -11), Vector3.new(8, 0, -9) } do
            rock(crystalSpot + rockOffset, Vector3.new(8, 7, 6), grove)
        end
    end
    for i, offset in { Vector3.new(-2, 0, -2), Vector3.new(3, 0, -4) } do
        local crystal = node(
            `VV_Prop_CrystalCluster_S_{i}`,
            "CrystalCluster",
            Vector3.new(2.5, 5, 2.5),
            crystalSpot + offset,
            Palette.TealDeep,
            nodes
        )
        if crystal:GetAttribute("NodeArt") == nil then
            crystal.Material = Enum.Material.Glass
            crystal.Transparency = 0.15
        end
        -- Hidden from each player until their scanner finds it (the scanner tutorial).
        crystal:SetAttribute("RevealFlag", "ScannerTutorialDone")
    end

    -- The abandoned workshop, where the Groundskeeper's core waits.
    local workshop = Build.folder("AbandonedWorkshop", grove)
    local w = GROVE + Vector3.new(80, 0, 70)
    wall(
        "VV_Restorer_Wall_16x8_Broken",
        Vector3.new(16, 8, 1),
        CFrame.new(w + Vector3.new(0, 4, -8)),
        Palette.Timber,
        workshop
    )
    wall(
        "VV_Restorer_Wall_16x8_Broken",
        Vector3.new(1, 8, 16),
        CFrame.new(w + Vector3.new(-8, 4, 0)),
        Palette.Timber,
        workshop
    )
    wall(
        "VV_Restorer_Wall_8x5_Broken",
        Vector3.new(1, 5, 9),
        CFrame.new(w + Vector3.new(8, 2.5, -3.5)),
        Palette.Timber,
        workshop
    )
    wall(
        "VV_Restorer_Roof_Collapsed",
        Vector3.new(12, 1, 10),
        CFrame.new(w + Vector3.new(-2, 7, -2)) * CFrame.Angles(math.rad(12), 0, math.rad(-8)),
        Palette.RoofRed,
        workshop
    )
    Build.onGround("VV_Restorer_Workbench", Vector3.new(6, 3, 3), w.X - 3, 0, w.Z - 5, Palette.Timber, workshop)
    local coreItem = Build.part(
        "VV_Groundskeeper_CorePickup",
        Vector3.new(2.2, 2.2, 2.2),
        CFrame.new(w + Vector3.new(-3, 4.1, -5)),
        Palette.TealDeep,
        workshop,
        { shape = Enum.PartType.Ball, material = Enum.Material.Glass, transparency = 0.1 }
    )
    coreItem:SetAttribute("QuestItemId", "GroundskeeperCore")
    CollectionService:AddTag(coreItem, "QuestItemPickup")

    Build.label("Forgotten Grove", "Level 1 to 2", GROVE + Vector3.new(0, 40, 0), grove)
end

--[[
    Grassy Terrain slopes against the outside of the Quarry's terraces, so from the valley
    the Quarry reads as a pit dug into a low hill instead of a block wall. The top step
    (24 studs) has its outer faces 158.2 studs from the centre on the north, east and south
    sides; the east slope runs on into the hill over the Caverns.
    Every slope starts 1 stud inside the terrace and runs 4 studs under the ground.
]]
local QUARRY_TOP = 24
local QUARRY_OUTER = 158.2

local function bank(from: Vector3, to: Vector3, outward: Vector3, depth: number)
    local length = (to - from).Magnitude
    local height = QUARRY_TOP + 4
    local middle = QUARRY + (from + to) / 2 + outward * (depth / 2 - 1)
    local centre = Vector3.new(middle.X, height / 2 - 4, middle.Z)
    -- A wedge's slope faces its front (-Z), so point the front outwards: high against the
    -- terrace, down to the ground at the outer edge.
    workspace.Terrain:FillWedge(
        CFrame.lookAt(centre, centre + outward),
        Vector3.new(length, height, depth),
        Enum.Material.Grass
    )
end

local function buildQuarryBanks(quarryRocks: Instance)
    local terrain = workspace.Terrain
    terrain:SetMaterialColor(Enum.Material.Grass, Palette.LeafMid)
    local o, top = QUARRY_OUTER, QUARRY_TOP
    -- The north-east corner between the north and east terraces is open; fill it.
    terrain:FillBlock(
        CFrame.new(QUARRY + Vector3.new((110 + o) / 2, (top - 4) / 2, -(110 + o) / 2)),
        Vector3.new(o - 110, top + 4, o - 110),
        Enum.Material.Grass
    )
    bank(Vector3.new(-110, 0, -o), Vector3.new(o, 0, -o), -Vector3.zAxis, 44)
    bank(Vector3.new(-60, 0, o), Vector3.new(60, 0, o), Vector3.zAxis, 44)
    -- The east side runs into the Caverns hill.
    bank(Vector3.new(o, 0, -o), Vector3.new(o, 0, 110), Vector3.xAxis, 44)
    -- The ends of the top steps: north terrace's west end, both ends of the south
    -- terrace, and the east terrace's south end.
    bank(Vector3.new(-110, 0, -o), Vector3.new(-110, 0, -110), -Vector3.xAxis, 36)
    bank(Vector3.new(-60, 0, 110), Vector3.new(-60, 0, o), -Vector3.xAxis, 30)
    bank(Vector3.new(60, 0, 110), Vector3.new(60, 0, o), Vector3.xAxis, 30)
    bank(Vector3.new(110, 0, 110), Vector3.new(o, 0, 110), Vector3.zAxis, 30)
    -- Rounded mounds on the outer corners, so the slopes meet without notches.
    for _, corner in
        {
            Vector3.new(-110, 0, -o),
            Vector3.new(o, 0, -o),
            Vector3.new(-60, 0, o),
            Vector3.new(60, 0, o),
            Vector3.new(o, 0, 110),
        }
    do
        terrain:FillBall(QUARRY + corner + Vector3.new(0, -4, 0), 26, Enum.Material.Grass)
    end

    -- Rocky ledges sticking out of the slopes, each a flat-topped shelf a few studs above
    -- the grass with a rock face on its downhill side, so the banks aren't one even ramp.
    local rng = Random.new(2211)
    local hillPieces: { string } = {}
    for _, prefix in { "VV_Valley_RockLedge_", "VV_Valley_RockOutcrop_" } do
        for _, name in Kit.findAll(HILL_KIT, prefix) do
            table.insert(hillPieces, name)
        end
    end
    local function ledges(from: Vector3, to: Vector3, outward: Vector3, depth: number)
        local span = to - from
        local count = math.max(1, math.floor(span.Magnitude / 42))
        for i = 1, count do
            local outT = rng:NextNumber(0.3, 0.6)
            local base = QUARRY
                + from:Lerp(to, (i - 0.5) / count)
                + span.Unit * rng:NextNumber(-6, 6)
                + outward * (depth * outT)
            local slopeTop = top - (top + 4) * outT
            -- With the Hill kit: a tiered rock piece, its climbable face (+Z) downhill and
            -- its back sunk into the slope.
            if #hillPieces > 0 then
                local name = hillPieces[rng:NextInteger(1, #hillPieces)]
                local foot = Vector3.new(base.X, slopeTop - 2, base.Z)
                local turn = CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0)
                Kit.place(HILL_KIT, name, name, CFrame.lookAt(foot, foot - outward) * turn, nil, quarryRocks)
                continue
            end
            local ledgeTop = slopeTop + rng:NextNumber(3, 6)
            local middle = Vector3.new(base.X, (ledgeTop - 4) / 2, base.Z)
            terrain:FillBlock(
                CFrame.lookAt(middle, middle + outward) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0),
                Vector3.new(rng:NextNumber(12, 22), ledgeTop + 4, rng:NextNumber(7, 11)),
                Enum.Material.Rock
            )
            terrain:FillBall(
                base + outward * 5 + Vector3.new(0, ledgeTop - 3, 0),
                rng:NextNumber(3, 5),
                Enum.Material.Rock
            )
        end
    end
    ledges(Vector3.new(-110, 0, -o), Vector3.new(o, 0, -o), -Vector3.zAxis, 44)
    ledges(Vector3.new(-60, 0, o), Vector3.new(60, 0, o), Vector3.zAxis, 44)
    ledges(Vector3.new(o, 0, -o), Vector3.new(o, 0, 110), Vector3.xAxis, 44)
end

--[[
    The hill over the Luminous Caverns, east of the Quarry: rocky knolls on a grassy
    skirt, in Terrain. Everything below the valley floor is cleared again afterwards, so
    no terrain pokes into the cave, the tunnel or the hidden chamber underneath.
]]
local function buildCaveHill()
    local terrain = workspace.Terrain
    -- Grass skirts first, then rock cores on top of them.
    for _, mound in
        {
            { at = Vector3.new(0, -34, 0), radius = 62 },
            { at = Vector3.new(-30, -40, -70), radius = 55 },
            { at = Vector3.new(30, -40, 75), radius = 55 },
            { at = Vector3.new(60, -36, -10), radius = 55 },
        }
    do
        terrain:FillBall(CAVE_MASS + mound.at, mound.radius, Enum.Material.Grass)
    end
    for _, knoll in
        {
            { at = Vector3.new(5, -18, -5), radius = 46 },
            { at = Vector3.new(-25, -24, -55), radius = 36 },
            { at = Vector3.new(40, -22, 50), radius = 38 },
            { at = Vector3.new(55, -26, -45), radius = 36 },
        }
    do
        terrain:FillBall(CAVE_MASS + knoll.at, knoll.radius, Enum.Material.Rock)
    end
    -- Clear everything below the valley floor under the hill (the caves are down there).
    terrain:FillBlock(CFrame.new(QUARRY + Vector3.new(190, -40, -10)), Vector3.new(280, 72, 250), Enum.Material.Air)
end

--[[
    The Quarry's dry floor in the Terrain: ochre sandstone, pale dust drifted against the
    cliffs, bands of paler strata running across the pit, bare grey bedrock in patches,
    and a packed-earth haul road from the gateway to the shaft. Worn earth and sandstone
    spill out of the open west side onto the meadow.
]]
local function paintQuarryGround()
    local rng = Random.new(3313)
    local function at(x: number, z: number): Vector3
        return QUARRY + Vector3.new(x, 0, z)
    end
    ValleyFloor.rect(floor, QUARRY.X, QUARRY.Z, 212, 212, 0, Enum.Material.Sandstone)
    -- Strata: long pale bands, all at about the same slant, clipped to the pit.
    local slant = math.rad(28)
    for _ = 1, 7 do
        local centre = at(rng:NextNumber(-70, 70), rng:NextNumber(-70, 70))
        local length = rng:NextNumber(70, 150)
        local width = rng:NextNumber(4, 9)
        local angle = slant + rng:NextNumber(-0.12, 0.12)
        local dx, dz = math.cos(angle), -math.sin(angle)
        local steps = math.ceil(length / 4)
        for i = 0, steps do
            local t = i / steps - 0.5
            local spot = centre + Vector3.new(dx, 0, dz) * (t * length)
            if math.abs(spot.X - QUARRY.X) < 98 and math.abs(spot.Z - QUARRY.Z) < 98 then
                -- Bands thin out towards their ends.
                paintTerrain(spot, width / 2 * (1 - math.abs(t)), Enum.Material.Sand)
            end
        end
    end
    -- Dust drifts at the foot of the three cliffs.
    for _ = 1, 22 do
        local along = rng:NextNumber(-95, 95)
        local depth = 96 - rng:NextNumber(0, 10)
        local side = rng:NextInteger(1, 3)
        local spot = if side == 1 then at(along, -depth) elseif side == 2 then at(depth, along) else at(along, depth)
        paintTerrain(spot, rng:NextNumber(6, 13), Enum.Material.Sand)
    end
    -- Bare bedrock.
    for _ = 1, 12 do
        paintTerrain(at(rng:NextNumber(-85, 85), rng:NextNumber(-85, 85)), rng:NextNumber(5, 11), Enum.Material.Slate)
    end
    -- The haul road: from the gateway (west side) across the pit to the shaft.
    local shaft = Caverns.shaftEntrance(QUARRY)
    local road = { at(-112, 21), at(-70, 18), at(-34, 2), at(0, -18), Vector3.new(shaft.X - 14, 0, shaft.Z) }
    for i = 1, #road - 1 do
        paintLane(road[i], road[i + 1], 5, Enum.Material.Ground)
    end
    -- Out of the open west side: earth and sandstone fading into the meadow.
    for _ = 1, 16 do
        local spot = at(-104 - rng:NextNumber(0, 34), rng:NextNumber(-70, 90))
        paintTerrain(
            spot,
            rng:NextNumber(4, 9),
            if rng:NextNumber() < 0.5 then Enum.Material.Ground else Enum.Material.Sandstone
        )
    end
end

local function buildQuarryAndCaverns(world: Instance)
    local quarry = Build.folder("IronwoodQuarry", world)
    -- The pit floor is painted into the Terrain (paintQuarryGround); a worked-stone apron
    -- round the shaft covers the edge of the hole in the voxels.
    local holeMin, holeMax = Caverns.shaftHole(QUARRY)
    Build.slabWithHole(
        "VV_Ground_ShaftApron",
        holeMin - Vector2.new(7, 7),
        holeMax + Vector2.new(7, 7),
        holeMin,
        holeMax,
        0.3,
        0.8,
        Palette.StoneMid,
        quarry,
        { material = Enum.Material.Slate }
    )
    -- Stepped cliffs on three sides; the west side opens to the Camp road.
    -- Each step is a little shorter along the wall than the one below, so their end faces
    -- never sit in the same plane (which flickers).
    for _, side in { { 0, -110, 220, 24 }, { 110, 0, 24, 220 }, { 0, 110, 120, 24 } } do
        for step = 0, 2 do
            local height = 8 + step * 8
            local grow = step * 12
            local trim = step * 0.6
            Build.onGround(
                "VV_Ancient_Cliff_Terrace",
                Vector3.new(
                    if side[3] > side[4] then side[3] - trim else side[3] + grow,
                    height,
                    if side[4] > side[3] then side[4] - trim else side[4] + grow
                ),
                QUARRY.X + side[1] * (1 + step * 0.11),
                0,
                QUARRY.Z + side[2] * (1 + step * 0.11),
                Palette.QuarryOchre,
                quarry,
                { material = Enum.Material.Sandstone }
            )
        end
    end
    buildQuarryBanks(quarry)
    if not QuarryKit.isImported() then
        for i = 1, 4 do
            local angle = math.rad(i * 80)
            rock(QUARRY + Vector3.new(math.sin(angle) * 55, 0, math.cos(angle) * 55), Vector3.new(10, 8, 9), quarry)
        end
    end
    Build.label("Ironwood Quarry", "Level 2 to 4", QUARRY + Vector3.new(0, 40, 0), quarry)

    -- Deposits across the pit floor: plenty of the basics, and rich veins that only
    -- appear from level 4 and need the Reinforced Gauntlet.
    local nodes = Build.folder("ResourceNodes", quarry)
    type Deposit = { kind: string, spots: { Vector3 }, size: Vector3, color: Color3 }
    local deposits: { Deposit } = {
        {
            kind = "IronVein",
            spots = {
                Vector3.new(-40, 0, 30),
                Vector3.new(-20, 0, -55),
                Vector3.new(10, 0, -20),
                Vector3.new(45, 0, 45),
                Vector3.new(70, 0, -30),
            },
            size = Vector3.new(6, 4, 5),
            color = Palette.IronRust,
        },
        {
            kind = "CopperVein",
            spots = { Vector3.new(-55, 0, -5), Vector3.new(25, 0, 30), Vector3.new(80, 0, 10), Vector3.new(-10, 0, 75) },
            size = Vector3.new(5, 4, 5),
            color = Palette.Copper,
        },
        {
            kind = "ScrapPile",
            spots = { Vector3.new(-35, 0, 5), Vector3.new(40, 0, -62), Vector3.new(5, 0, 40), Vector3.new(65, 0, 60) },
            size = Vector3.new(6, 3, 6),
            color = Palette.BrassShadow,
        },
        {
            kind = "RichIronVein",
            spots = { Vector3.new(75, 0, -45), Vector3.new(-60, 0, 55) },
            size = Vector3.new(9, 6, 8),
            color = Palette.IronRust,
        },
        {
            kind = "RichCopperVein",
            spots = { Vector3.new(75, 0, 45), Vector3.new(-65, 0, -55) },
            size = Vector3.new(8, 6, 8),
            color = Palette.Copper,
        },
    }
    local depositSpots: { Vector3 } = {}
    for _, deposit in deposits do
        for i, offset in deposit.spots do
            local name = `VV_Quarry_{deposit.kind}_{i}`
            local part = node(name, deposit.kind, deposit.size, QUARRY + offset, deposit.color, nodes, true)
            if deposit.kind == "ScrapPile" and not part:IsA("MeshPart") then
                part.Material = Enum.Material.CorrodedMetal
            end
            table.insert(depositSpots, offset)
        end
    end
    -- Rock faces, boulders, ironwoods and the old mine workings from the art kit.
    QuarryKit.dress(QUARRY, depositSpots, quarry)

    -- Scavengers lurk in the pit, away from the road in from the Camp.
    for i, offset in
        {
            Vector3.new(10, 0, -60),
            Vector3.new(55, 0, 15),
            Vector3.new(-5, 0, 50),
            Vector3.new(60, 0, -65),
            Vector3.new(30, 0, 70),
            Vector3.new(-30, 0, -10),
        }
    do
        enemySpawn(`VV_EnemySpawn_Scavenger_{i}`, "Scavenger", QUARRY + offset, quarry)
    end

    -- Luminous Caverns: the rock mass over the cave, and the shaft, tunnel and chamber below.
    local caverns = Caverns.build(QUARRY, world, { node = node, enemySpawn = enemySpawn })
    buildCaveHill()
    -- Shown only once you're in the Quarry, so it doesn't overlap the Quarry's own label
    -- when both are seen from the Camp.
    Build.label(
        "Luminous Caverns",
        "Level 3 to 5 · down the shaft",
        Caverns.shaftEntrance(QUARRY) + Vector3.new(0, 20, 0),
        caverns,
        130
    )
end

-- The Restorers' abandoned repair scaffold behind the Guardian (ScaffoldKit): offsets
-- from his centre (Y only for walkways, whose origin is under the middle of the deck)
-- and turns in degrees; every piece's front faces him.
local SCAFFOLD_KIT = "ScaffoldKit"
local SCAFFOLD: { { prop: string, at: Vector3, turn: number } } = {
    { prop = "VV_Scaffold_Tower_A", at = Vector3.new(73.9, 0, -94.6), turn = -38 },
    { prop = "VV_Scaffold_Tower_A", at = Vector3.new(45, 0, -111.3), turn = -22 },
    { prop = "VV_Scaffold_Walkway_A", at = Vector3.new(59.4, 31.4, -102.9), turn = -30 },
    -- Out on his flank, so from the Camp its top shows beside his shoulder.
    { prop = "VV_Scaffold_Crane_A", at = Vector3.new(98, 0, -78), turn = -52 },
    { prop = "VV_Scaffold_Winch_A", at = Vector3.new(108.5, 0, -85.7), turn = -52 },
    { prop = "VV_Scaffold_Tower_B", at = Vector3.new(-40.4, 0, -110.9), turn = 20 },
    { prop = "VV_Scaffold_Tower_A", at = Vector3.new(-69.4, 0, -95.5), turn = 36 },
    { prop = "VV_Scaffold_Walkway_B", at = Vector3.new(-54.9, 31.4, -103.2), turn = 28 },
    { prop = "VV_Scaffold_PlateRack_A", at = Vector3.new(-22.2, 0, -140.3), turn = 9 },
    { prop = "VV_Scaffold_Tent_A", at = Vector3.new(59.8, 0, -134.3), turn = -24 },
}

local function buildScaffold(basin: Instance)
    if not Kit.has(SCAFFOLD_KIT, "VV_Scaffold_Tower_A") then
        return
    end
    local folder = Build.folder("RepairScaffold", basin)
    for _, piece in SCAFFOLD do
        local ground = CFrame.new(BASIN + piece.at) * CFrame.Angles(0, math.rad(piece.turn), 0)
        Kit.place(SCAFFOLD_KIT, piece.prop, piece.prop, ground, nil, folder)
    end
end

--[[
    The ancient stone wall round the Guardian's pool (BasinWall kit, Kevin approved
    24 Dec 2026): 12 straight sides, each 52.8 long with its middle 98.5 from the
    Basin's centre, squat piers on the corners (radius 102), and on the side facing the
    Camp (+Z) the landing where the footbridge crosses, between two half pieces. Each
    piece's origin is at ground level on the wall's centreline, water side -Z.
]]
local BASIN_WALL_KIT = "BasinWall"
local BASIN_WALL_SIDES = 12
local BASIN_WALL_APOTHEM = 98.5
local BASIN_WALL_CORNER = 102
local BASIN_WALL_PIECE = 13.2

local function buildBasinWall(parent: Instance)
    local folder = Build.folder("BasinWall", parent)
    local centre = Vector3.new(BASIN.X, 0, BASIN.Z)
    local rng = Random.new(2412)
    local function place(piece: string, ground: CFrame)
        Kit.place(BASIN_WALL_KIT, piece, piece, ground, nil, folder)
    end
    for side = 0, BASIN_WALL_SIDES - 1 do
        local angle = side * (2 * math.pi / BASIN_WALL_SIDES)
        local middle = centre + Vector3.new(math.sin(angle), 0, math.cos(angle)) * BASIN_WALL_APOTHEM
        local frame = CFrame.lookAt(middle, centre)
        if side == 0 then
            place("VV_BasinWall_Landing_A", frame)
            for _, along in { -1.5, 1.5 } do
                place("VV_BasinWall_Half_A", frame * CFrame.new(along * BASIN_WALL_PIECE, 0, 0))
            end
        else
            for _, along in { -1, 1 } do
                local roll = rng:NextNumber()
                local piece = if roll < 0.25
                    then "VV_BasinWall_Broken_A"
                    elseif roll < 0.6 then "VV_BasinWall_Straight_B"
                    else "VV_BasinWall_Straight_A"
                place(piece, frame * CFrame.new(along * BASIN_WALL_PIECE, 0, 0))
            end
        end
        local cornerAngle = angle + math.pi / BASIN_WALL_SIDES
        local corner = centre + Vector3.new(math.sin(cornerAngle), 0, math.cos(cornerAngle)) * BASIN_WALL_CORNER
        place("VV_BasinWall_Corner_A", CFrame.lookAt(corner, centre))
    end
end

-- The sign over the Guardian, which knows when he has woken (client GuardianAwakening).
local function labelBasin(height: number, basin: Instance)
    local label = Build.label(
        "Guardian's Basin",
        "Level 1 to 10 · the Guardian sleeps",
        BASIN + Vector3.new(0, height, 0),
        basin,
        450
    )
    label:SetAttribute("AwakenedSubtitle", "The Guardian is awake")
    CollectionService:AddTag(label, "GuardianLabel")
end

local function buildBasin(world: Instance)
    local basin = Build.folder("GuardiansBasin", world)
    -- Real Terrain water (waves, reflections) around the Guardian's feet, inside a low
    -- stone rim. Terrain voxels are 4 studs, so both fills run from y -4 (one full voxel
    -- below the valley floor) to y 2 (a half-full voxel above it): a thinner fill is
    -- dropped by the terrain. The surface sits about 2 studs up, knee-deep on the Guardian.
    local terrain = workspace.Terrain
    terrain.WaterColor = Palette.River
    terrain.WaterTransparency = 0.6
    terrain.WaterReflectance = 0.6
    terrain.WaterWaveSize = 0.12
    terrain.WaterWaveSpeed = 8
    local fillCentre = CFrame.new(BASIN + Vector3.new(0, -1, 0))
    -- With the BasinWall art the pool is held by a low stone wall (Kevin, 24 Dec 2026),
    -- so the slate under it stops at the wall and the valley floor runs up to it.
    -- Without it, the old raised slate rim holds the water.
    local walled = Kit.has(BASIN_WALL_KIT, "VV_BasinWall_Straight_A")
    terrain:FillCylinder(fillCentre, 6, if walled then 104 else 112, Enum.Material.Slate)
    -- Water only fills empty space next to solid terrain (shorelines), so clear the
    -- inside of the rim to air first.
    terrain:FillCylinder(fillCentre, 6, 100, Enum.Material.Air)
    -- The water fills -4 to 0: full voxels, whose surface shows at about y 2 (level with
    -- the wall's wet band, below the walkway at 4 and the bridge landing's sill at 2.3).
    terrain:FillCylinder(CFrame.new(BASIN + Vector3.new(0, -2, 0)), 4, 100, Enum.Material.Water)
    -- The stream's spout stands on the rim, so it goes in once the rim is there.
    -- No spout on the rim any more (Kevin, 24 Dec 2026): the pool is fed from below.
    if walled then
        buildBasinWall(basin)
    end
    buildScaffold(basin)

    -- The Guardian at full height (110 studs), dormant pose: head bowed, arms lowered.
    local guardian = Build.model("VV_Guardian_Silhouette", basin)
    guardian.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
    -- The point between his feet (front +Z): the awakening scene frames its shots from it.
    guardian:SetAttribute("FeetAt", BASIN)
    -- Final art when the place has it (ServerStorage.Art.Guardian), otherwise the greybox below.
    -- Art problems must never stop the server starting.
    local template = GuardianMesh.template()
    if template ~= nil then
        local ok, built = pcall(GuardianMesh.build, template, CFrame.new(BASIN), guardian)
        if ok and built then
            GuardianRepairs.build(guardian, CFrame.new(BASIN), basin)
            labelBasin(140, basin)
            return
        end
        if not ok then
            warn(`[Greybox] The Guardian art failed to build, using the greybox: {built}`)
        end
        guardian:ClearAllChildren()
    end
    local function g(name: string, size: Vector3, offset: Vector3, color: Color3?)
        Build.part(name, size, CFrame.new(BASIN + offset), color or Palette.StoneMid, guardian, {
            material = Enum.Material.Slate,
        })
    end
    g("VV_Guardian_LegL_Broken", Vector3.new(13, 48, 14), Vector3.new(-11, 24, 0))
    g("VV_Guardian_LegR_Broken", Vector3.new(13, 48, 14), Vector3.new(11, 24, 0))
    g("VV_Guardian_Pelvis", Vector3.new(34, 10, 20), Vector3.new(0, 52, 0))
    g("VV_Guardian_Torso", Vector3.new(40, 34, 26), Vector3.new(0, 74, 0))
    g("VV_Guardian_ShoulderL", Vector3.new(14, 12, 18), Vector3.new(-26, 86, 0))
    g("VV_Guardian_ShoulderR", Vector3.new(14, 12, 18), Vector3.new(26, 86, 0))
    g("VV_Guardian_ArmL_Broken", Vector3.new(10, 48, 11), Vector3.new(-28, 56, 3))
    g("VV_Guardian_ArmR_Broken", Vector3.new(10, 48, 11), Vector3.new(28, 56, 3))
    local head = Build.part(
        "VV_Guardian_Head_Bowed",
        Vector3.new(14, 13, 14),
        CFrame.new(BASIN + Vector3.new(0, 98, 6)) * CFrame.Angles(math.rad(25), 0, 0),
        Palette.StoneMid,
        guardian,
        { material = Enum.Material.Slate }
    )
    -- Awake, he lifts his head (ColossusController).
    head:SetAttribute("AwakenedTurnX", -25)
    head:SetAttribute("AwakenedPivot", BASIN + Vector3.new(0, 91.5, 2))
    g("VV_Guardian_Core_Dormant", Vector3.new(8, 8, 2), Vector3.new(0, 76, 13.5), Palette.CaveMid)
    local core = guardian:FindFirstChild("VV_Guardian_Core_Dormant")
    if core ~= nil then
        core:SetAttribute("AwakenedColor", Palette.CoreTeal)
    end
    for i, moss in { Vector3.new(-14, 90, -4), Vector3.new(10, 92, 2), Vector3.new(-6, 60, 12), Vector3.new(16, 30, 6) } do
        local clump = Build.part(
            `VV_Guardian_Overgrowth_{i}`,
            Vector3.new(14, 10, 14),
            CFrame.new(BASIN + moss),
            Palette.Moss,
            guardian,
            { shape = Enum.PartType.Ball, material = Enum.Material.Grass }
        )
        clump:SetAttribute("AwakenedHidden", true)
    end
    GuardianRepairs.build(guardian, CFrame.new(BASIN), basin)
    labelBasin(125, basin)
end

-- Where the Original Directive's altar stands in the Ruins, and which way it turns.
local DIRECTIVE_OFFSET = Vector3.new(8, 0, -6)
local DIRECTIVE_TURN = 20

--[[
    The Ruins' ground: slate under the temple and its plinth, a cobbled processional way
    under the colonnade with grass breaking through it, and broken paving and bare earth
    scattered round the walls.
]]
local function paintRuinsGround()
    local rng = Random.new(4471)
    local hx, hz = RuinsKit.HALF_X, RuinsKit.HALF_Z
    ValleyFloor.rect(floor, RUINS.X, RUINS.Z, hx * 2 + 14, hz * 2 + 14, 0, Enum.Material.Slate)
    paintLane(RUINS + Vector3.new(0, 0, hz), RUINS + Vector3.new(0, 0, hz + 84), 9, Enum.Material.Cobblestone)
    for _ = 1, 9 do
        local spot = RUINS + Vector3.new(rng:NextNumber(-10, 10), 0, hz + rng:NextNumber(14, 84))
        paintTerrain(spot, rng:NextNumber(2, 4), Enum.Material.LeafyGrass)
    end
    for _ = 1, 34 do
        -- A spot in a band 4 to 26 studs outside the plinth.
        local x, z = rng:NextNumber(-hx - 26, hx + 26), rng:NextNumber(-hz - 26, hz + 26)
        if math.abs(x) < hx + 6 and math.abs(z) < hz + 6 then
            continue
        end
        local roll = rng:NextNumber()
        local material = if roll < 0.45
            then Enum.Material.Slate
            elseif roll < 0.75 then Enum.Material.Cobblestone
            else Enum.Material.Ground
        paintTerrain(RUINS + Vector3.new(x, 0, z), rng:NextNumber(3, 7), material)
    end
end

local function buildRuins(world: Instance)
    local ruins = Build.folder("SentinelRuins", world)
    -- A rectangular temple floor on a low stepped plinth (not another round clearing).
    local hx, hz = RuinsKit.HALF_X, RuinsKit.HALF_Z
    Build.part(
        "VV_Ground_RuinsPlinth",
        Vector3.new(hx * 2 + 8, 0.2, hz * 2 + 8),
        CFrame.new(RUINS + Vector3.new(0, 0.1, 0)),
        Palette.StoneMid,
        ruins,
        { material = Enum.Material.Slate }
    )
    Build.part(
        "VV_Ground_RuinsFloor",
        Vector3.new(hx * 2, 0.4, hz * 2),
        CFrame.new(RUINS + Vector3.new(0, 0.15, 0)),
        Palette.StoneShadow,
        ruins,
        { material = Enum.Material.Cobblestone }
    )
    -- Fallen Sentinels to salvage for circuit fragments (Sentinels drop them too).
    local wrecks = {
        Vector3.new(-20, 0, 10),
        Vector3.new(25, 0, -15),
        Vector3.new(5, 0, 30),
        Vector3.new(-10, 0, -45),
        Vector3.new(40, 0, 0),
    }
    local sentinels = { Vector3.new(0, 0, -30), Vector3.new(-35, 0, -5), Vector3.new(30, 0, 20) }
    local keepClear: { Vector3 } = { DIRECTIVE_OFFSET }
    for _, offset in wrecks do
        table.insert(keepClear, offset)
    end
    for _, offset in sentinels do
        table.insert(keepClear, offset)
    end

    -- Final art when the place has the Ruins kit, otherwise plain broken walls with the
    -- same gate and gaps, and plain columns along the approach.
    if not RuinsKit.dress(RUINS, keepClear, ruins) then
        for i, slot in RuinsKit.wallSlots() do
            local position = RUINS + slot.offset
            local facing = CFrame.lookAt(position, position + slot.inward)
            if slot.kind == "Pillar" then
                Build.onGround(
                    "VV_Ancient_Pillar",
                    Vector3.new(4, 14, 4),
                    position.X,
                    0.35,
                    position.Z,
                    Palette.StoneMid,
                    ruins,
                    {
                        material = Enum.Material.Slate,
                    }
                )
            elseif slot.kind == "Arch" then
                for _, side in { -1, 1 } do
                    Build.part(
                        "VV_Ancient_Gate_Post",
                        Vector3.new(3, 16, 3),
                        facing * CFrame.new(side * 7, 8.35, 0),
                        Palette.StoneLight,
                        ruins,
                        { material = Enum.Material.Slate }
                    )
                end
                Build.part(
                    "VV_Ancient_Gate_Lintel",
                    Vector3.new(18, 3, 3.4),
                    facing * CFrame.new(0, 17.8, 0),
                    Palette.StoneLight,
                    ruins,
                    {
                        material = Enum.Material.Slate,
                    }
                )
            elseif slot.kind ~= "Gap" then
                local height = 6 + (i % 3) * 5
                Build.part(
                    "VV_Ancient_Wall_16x16_Broken",
                    Vector3.new(15.8, height, 2),
                    facing + Vector3.new(0, height / 2 + 0.35, 0),
                    Palette.StoneMid,
                    ruins,
                    { material = Enum.Material.Slate }
                )
            end
        end
        for _, column in RuinsKit.approachColumns() do
            local position = RUINS + column.offset
            local height = if column.standing then 14 else 3
            Build.onGround(
                "VV_Ancient_Pillar",
                Vector3.new(4, height, 4),
                position.X,
                0,
                position.Z,
                Palette.StoneMid,
                ruins,
                {
                    material = Enum.Material.Slate,
                }
            )
        end
    end
    for i, offset in wrecks do
        local name = `VV_Prop_SentinelWreck_{i}`
        local kitWreck = RuinsKit.salvage(name, RUINS + offset, math.rad(i * 67), i % 2 == 1, ruins)
        if kitWreck ~= nil then
            kitWreck:SetAttribute("NodeType", "RuinSalvage")
            CollectionService:AddTag(kitWreck, "ResourceNode")
        else
            local wreck = node(name, "RuinSalvage", Vector3.new(6, 9, 5), RUINS + offset, Palette.CorruptDusk, ruins)
            wreck.Material = Enum.Material.Slate
        end
    end
    Build.label("Sentinel Ruins", "Level 4 to 6", RUINS + Vector3.new(0, 34, 0), ruins)

    -- Sentinels guard the inside of the broken ring of walls.
    for i, offset in sentinels do
        enemySpawn(`VV_EnemySpawn_Sentinel_{i}`, "Sentinel", RUINS + offset, ruins)
    end
end

local function buildArchiveGreybox(c: Vector3, complex: Instance)
    Build.onGround("VV_Ancient_Complex_Hall", Vector3.new(96, 28, 72), c.X, 0, c.Z, Palette.StoneLight, complex, {
        material = Enum.Material.Slate,
    })
    -- Ancient door (16 x 20) facing the Basin road, sealed for now.
    local doorFacing = CFrame.lookAt(c, BASIN) * CFrame.new(0, 10, -37)
    Build.part("VV_Ancient_Door_16x20_Sealed", Vector3.new(16, 20, 2), doorFacing, Palette.StoneShadow, complex)
    local seam = Build.part(
        "VV_Ancient_Door_Seam",
        Vector3.new(1, 18, 0.4),
        doorFacing * CFrame.new(0, 0, -1.2),
        Palette.CoreTeal,
        complex,
        { material = Enum.Material.Neon, canCollide = false }
    )
    seam.CastShadow = false
    -- The sealed descent to the Warden's Vault, well clear of the hall.
    Build.onGround(
        "VV_Ancient_VaultHatch_Sealed",
        Vector3.new(20, 2, 20),
        c.X + 78,
        0,
        c.Z + 20,
        Palette.CorruptDusk,
        complex
    )
    local vaultSeam = Build.onGround(
        "VV_Corrupt_VaultSeal",
        Vector3.new(16, 0.4, 2),
        c.X + 78,
        2,
        c.Z + 20,
        Palette.CorruptMagenta,
        complex,
        { material = Enum.Material.Neon }
    )
    vaultSeam.CastShadow = false
end

-- The Archive set from the second Valley kit: hall, sealed door and the Vault courtyard,
-- all sharing one origin (the middle of the whole footprint), front (+Z) to the Basin.
local ARCHIVE_SCALE = 1.5
-- The hall's middle (and its door) sits this far along the set's +X from the origin.
local ARCHIVE_HALL_X = 8.5
local ARCHIVE_VAULT_X = -27.5

-- Neon glow over a kit piece's glow mesh, a hair bigger than the solid so their faces
-- never coincide (that flickers). Corrupt glow flickers magenta on the clients.
local function archiveGlow(
    kit: string,
    name: string,
    origin: CFrame,
    scale: Vector3,
    corrupt: boolean,
    parent: Instance
)
    local glow = Kit.place(kit, name, name, origin, scale * 1.01, parent)
    if glow == nil then
        return
    end
    glow.Material = Enum.Material.Neon
    glow.Color = if corrupt then Palette.CorruptMagenta else Palette.CoreTeal
    glow.CastShadow = false
    glow.CanCollide = false
    if corrupt then
        CollectionService:AddTag(glow, "CorruptGlow")
    end
end

-- The scholar on the east stair cheek, snapped at the waist: its legs still on the plinth
-- and its top half lying on the ground below (StoneKit), else the old leaning statue.
local function placeBrokenStatue(origin: CFrame, scale: Vector3, parent: Instance)
    local stoneKit = MeadowFinds.StoneKitName
    if
        Kit.place(
            stoneKit,
            "VV_Valley_Archive_StatueBroken_Base",
            "VV_Valley_Archive_StatueBase",
            origin,
            scale,
            parent
        ) == nil
    then
        Kit.place(ARCHIVE_KIT, "VV_Valley_Archive_Statue_B", "VV_Valley_Archive_StatueFallen", origin, scale, parent)
        return
    end
    local top = origin * CFrame.new(STATUE_TOP_OFFSET * scale) * CFrame.Angles(0, math.rad(STATUE_TOP_TURN), 0)
    Kit.place(stoneKit, "VV_Valley_Archive_StatueBroken_Top", "VV_Valley_Archive_StatueTop", top, scale, parent)
end

--[[
    The second Archive set (ArchiveKit): the hall in four pieces on its stone terrace,
    grand stairs down to the trail, scholar statues on the stair cheeks, lecterns and
    fallen tablets, teal script, and a corner of the terrace cracked open by magenta
    corruption from the Vault. Returns where the Vault hatch is, or nil without the kit.
]]
local function buildArchiveV2(c: Vector3, complex: Instance): Vector3?
    if not Kit.has(ARCHIVE_KIT, "VV_Valley_Archive_Terrace") then
        return nil
    end
    local scale = Vector3.one * ARCHIVE_V2_SCALE
    local towardBasin = archiveTowardBasin()
    -- Front (+Z) to the Basin, slid sideways so the door and stairs sit on the trail's line.
    local facing = CFrame.lookAt(c, c - towardBasin)
    local origin = facing * CFrame.new(-ARCHIVE_DOOR_X * ARCHIVE_V2_SCALE, 0, 0)
    local function at(x: number, y: number, z: number): CFrame
        return origin * CFrame.new(x * ARCHIVE_V2_SCALE, y * ARCHIVE_V2_SCALE, z * ARCHIVE_V2_SCALE)
    end
    for _, name in
        {
            "VV_Valley_Archive_Terrace",
            "VV_Valley_Archive_WallsWest",
            "VV_Valley_Archive_WallsEast",
            "VV_Valley_Archive_Portico",
            "VV_Valley_Archive_Door",
            "VV_Valley_Archive_VaultHatch",
            "VV_Valley_Archive_CorruptCorner",
        }
    do
        Kit.place(ARCHIVE_KIT, name, name, origin, scale, complex)
    end
    archiveGlow(ARCHIVE_KIT, "VV_Valley_Archive_Door_Glow", origin, scale, false, complex)
    archiveGlow(ARCHIVE_KIT, "VV_Valley_Archive_ScriptBands_Glow", origin, scale, false, complex)
    archiveGlow(ARCHIVE_KIT, "VV_Valley_Archive_VaultHatch_Glow", origin, scale, true, complex)
    archiveGlow(ARCHIVE_KIT, "VV_Valley_Archive_CorruptCorner_Glow", origin, scale, true, complex)
    -- Scholars on the stair cheeks: one still standing with its book, one fallen.
    Kit.place(
        ARCHIVE_KIT,
        "VV_Valley_Archive_Statue_A",
        "VV_Valley_Archive_Statue",
        at(ARCHIVE_DOOR_X - 11.8, 4, 31.4),
        scale,
        complex
    )
    placeBrokenStatue(at(ARCHIVE_DOOR_X + 11.8, 4, 31.4), scale, complex)
    -- Lecterns and fallen tablets on the terrace and just inside the door.
    for _, prop in
        {
            { name = "VV_Valley_Archive_Lectern_A", x = -24, z = 19.5, turn = 0 },
            { name = "VV_Valley_Archive_Tablets_A", x = -31, z = 20.5, turn = 25 },
            { name = "VV_Valley_Archive_Lectern_A", x = 18, z = 8, turn = 0 },
            { name = "VV_Valley_Archive_Tablets_A", x = 4, z = 10, turn = -30 },
        }
    do
        Kit.place(
            ARCHIVE_KIT,
            prop.name,
            prop.name,
            at(prop.x, 3, prop.z) * CFrame.Angles(0, math.rad(prop.turn), 0),
            scale,
            complex
        )
    end
    -- Inside: the power nodes, the inner study, and the stair down to the Vault (M4).
    ArchiveInterior.build(origin, complex)
    return at(-27.5, 3.8, 2).Position
end

local function buildArchiveFromKit(c: Vector3, complex: Instance): Vector3?
    local kit = MeadowFinds.KitName
    if not Kit.has(kit, "VV_Valley_Archive_Hall") then
        return nil
    end
    local towardBasin = (Vector3.new(BASIN.X, 0, BASIN.Z) - c).Unit
    -- lookAt aims -Z, so aim away from the Basin to turn the set's front towards it, then
    -- slide the set sideways so the hall's door lines up with the trail.
    local facing = CFrame.lookAt(c, c - towardBasin)
    local origin = facing * CFrame.new(-ARCHIVE_HALL_X * ARCHIVE_SCALE, 0, 0)
    local scale = Vector3.one * ARCHIVE_SCALE
    Kit.place(kit, "VV_Valley_Archive_Hall", "VV_Valley_Archive_Hall", origin, scale, complex)
    Kit.place(kit, "VV_Valley_Archive_Door", "VV_Ancient_Door_Sealed", origin, scale, complex)
    Kit.place(kit, "VV_Valley_Archive_VaultHatch", "VV_Ancient_VaultHatch_Sealed", origin, scale, complex)
    -- Glow pieces a hair bigger than the solid so their faces never coincide (flicker).
    for _, glowSpec in
        {
            { name = "VV_Valley_Archive_Door_Glow", color = Palette.CoreTeal, corrupt = false },
            { name = "VV_Valley_Archive_VaultHatch_Glow", color = Palette.CorruptMagenta, corrupt = true },
        }
    do
        local glow = Kit.place(kit, glowSpec.name, glowSpec.name, origin, scale * 1.01, complex)
        if glow ~= nil then
            glow.Material = Enum.Material.Neon
            glow.Color = glowSpec.color
            glow.CastShadow = false
            glow.CanCollide = false
            if glowSpec.corrupt then
                CollectionService:AddTag(glow, "CorruptGlow")
            end
        end
    end
    return (origin * CFrame.new(ARCHIVE_VAULT_X * ARCHIVE_SCALE, 0, 0)).Position
end

-- Broken paving and worn earth round the Archive's terrace, and a cobbled end to its trail.
local function paintArchiveGround()
    local rng = Random.new(5821)
    for _ = 1, 26 do
        local angle = rng:NextNumber(0, math.pi * 2)
        local spot = COMPLEX + Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(30, 66)
        local material = if rng:NextNumber() < 0.6 then Enum.Material.Slate else Enum.Material.Ground
        paintTerrain(spot, rng:NextNumber(3, 8), material)
    end
    paintTerrain(COMPLEX, 34, Enum.Material.Slate)
    -- The temple's forecourt has its own broken paving, with leafy ground between.
    if not TempleBuild.available() then
        local trailEnd = archiveTrailEnd()
        paintLane(trailEnd, trailEnd:Lerp(COMPLEX, 0.5), 6, Enum.Material.Cobblestone)
    end
    -- The descent to the Undercroft cuts through the valley floor's layer (Y -4..0).
    -- Voxels are 4 studs on the world grid and the temple is turned, so a cleared
    -- voxel reaches about 2.9 studs past the rectangle; it stays well inside the
    -- stylobate's edge (X ±39), so the ground never opens round the temple.
    if TempleBuild.available() then
        local origin = templeOrigin()
        local _, yaw, _ = origin:ToEulerAnglesYXZ()
        local box = TempleBuild.GroundClear
        local centre = (origin * CFrame.new((box.minX + box.maxX) / 2, 0, (box.minZ + box.maxZ) / 2)).Position
        ValleyFloor.rect(floor, centre.X, centre.Z, box.maxX - box.minX, box.maxZ - box.minZ, yaw, Enum.Material.Air)
    end
end

local function buildComplex(world: Instance)
    local complex = Build.folder("ResearchComplex", world)
    local c = COMPLEX
    -- The Temple of the Restorers replaces the Archive when its kit is in the place.
    if TempleBuild.available() then
        local origin = templeOrigin()
        -- Nothing in the ground under the descent and the Undercroft: the northern and
        -- western ridges reach down to Y -8 there. The box stops at Y -4, under the
        -- valley floor's layer.
        local box = TempleBuild.UndergroundClear
        workspace.Terrain:FillBlock(
            origin * CFrame.new((box.minX + box.maxX) / 2, (box.minY + box.maxY) / 2, (box.minZ + box.maxZ) / 2),
            Vector3.new(box.maxX - box.minX, box.maxY - box.minY, box.maxZ - box.minZ),
            Enum.Material.Air
        )
        TempleBuild.build(origin, complex)
        Build.label("Temple of the Restorers", "Level 7 and up", (origin * CFrame.new(0, 62, 0)).Position, complex, 450)
        return
    end
    local vaultSpot = buildArchiveV2(c, complex)
    if vaultSpot == nil then
        vaultSpot = buildArchiveFromKit(c, complex)
    end
    if vaultSpot == nil then
        vaultSpot = c + Vector3.new(78, 0, 20)
        buildArchiveGreybox(c, complex)
    end
    local vault = vaultSpot :: Vector3
    Build.label("Sealed Archive", "Level 6 to 8", c + Vector3.new(0, 44, 0), complex)
    -- Only shown close up, so from the road it never overlaps the Archive's own label.
    Build.label("Warden's Vault", "Level 8 to 10 · below the Archive", vault + Vector3.new(0, 12, 0), complex, 110)
end

--[[
    The three hidden Ancient Alloy seams (M4): in the Caverns' hidden chamber, at the
    foot of the observatory bluff on the northern ridge, and among the Restorers'
    abandoned scaffold behind the Guardian. Each stays hidden from a player until their
    scanner finds it.
]]
local function buildAlloySeams(world: Instance)
    local folder = Build.folder("AlloySeams", world)
    local seams = {
        { flag = "FoundAlloyCaverns", at = Caverns.hiddenChamberCentre(QUARRY) + Vector3.new(8, -2, 2) },
        { flag = "FoundAlloyRidge", at = LOOKOUT + LookoutClimb.FOOT + Vector3.new(-14, 0, 6) },
        { flag = "FoundAlloyScaffold", at = BASIN + Vector3.new(58, 0, -125) },
    }
    for i, seam in seams do
        local part = node(
            `AlloySeam{i}`,
            "AncientAlloyDeposit",
            Vector3.new(3, 2, 3),
            seam.at,
            Color3.fromHex("#3A3F48"),
            folder
        )
        part:SetAttribute("RevealFlag", seam.flag)
        if part:GetAttribute("NodeArt") == nil then
            part.Material = Enum.Material.Basalt
            -- A thin teal seam of light across the dark metal.
            Build.part(
                `AlloySeam{i}_Glow`,
                Vector3.new(part.Size.X * 0.9, 0.18, 0.25),
                part.CFrame * CFrame.new(0, part.Size.Y * 0.1, -part.Size.Z / 2 - 0.05),
                Palette.CoreTeal,
                part,
                { material = Enum.Material.Neon }
            )
        end
    end
end

--[[
    The hidden discoveries placed in M3, and the set pieces two of them need: a small
    wood beside the Archive trail (west of it) around an abandoned camp, and the climb up
    a rock bluff on the northern ridge to the observatory.
    The Archive and Vault discoveries come in M4 with those rooms.
]]
local function buildDiscoveries(world: Instance)
    local folder = Build.folder("Discoveries", world)
    local function at(position: Vector3, turn: number?): CFrame
        return CFrame.new(position) * CFrame.Angles(0, math.rad(turn or 0), 0)
    end
    DiscoveryProps.place("RestorersJournal", at(GROVE + Vector3.new(-70, 0, 40), 30), folder)
    DiscoveryProps.place("MiningInsignia", at(QUARRY + Vector3.new(-68, 0, 74), -60), folder)
    -- Set into the foot of the Quarry's east cliff, face towards the pit (-X).
    DiscoveryProps.place("FossilisedFragment", at(QUARRY + Vector3.new(94, 0, 62), -90), folder)
    local heart = Caverns.hiddenChamberCentre(QUARRY)
    DiscoveryProps.place("LuminousHeart", at(heart), folder)
    -- The Directive tablet stands on the Ruins kit's altar when there is one (a touch
    -- above its top, so the two surfaces don't flicker).
    local directive = at(RUINS + DIRECTIVE_OFFSET + Vector3.new(0, 0.35, 0), DIRECTIVE_TURN)
    local altarTop = RuinsKit.altar(directive, folder)
    local standOn = if altarTop ~= nil then altarTop + 0.03 else -0.35
    DiscoveryProps.place("OriginalDirective", directive + Vector3.new(0, standOn, 0), folder)
    -- The old writing that only Echo can read (the rest is in the Camp, the Grove, the temple
    -- and the sanctuary): by the Quarry's rails, beside the Heart, before the altar, and on
    -- the boards at the Guardian's feet.
    EchoWritings.place("Quarry", at(QUARRY + Vector3.new(-76, 0, -70)), folder)
    EchoWritings.place("Caverns", at(heart + Vector3.new(-9, -2, 2)), folder)
    EchoWritings.place("Ruins", directive * CFrame.new(0, 0, 11), folder)
    EchoWritings.place("Basin", at(BASIN + Vector3.new(13, GuardianRepairs.DeckTop, 25)), folder)
    -- On the east end of the front walkway, where he would always see it (it stood in
    -- the open water before 24 Dec 2026).
    DiscoveryProps.place("FirstRestorersEmblem", at(BASIN + Vector3.new(40, GuardianRepairs.DeckTop, 22), 200), folder)

    local shortcut = SHORTCUT
    for i = 0, 6 do
        local angle = math.rad(i * 51 + 10)
        local radius = 16 + (i % 3) * 5
        tree(shortcut + Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius), 20 + (i % 3) * 4, folder)
    end
    -- Its front towards the trail, which runs past it to the east.
    DiscoveryProps.place("AbandonedCamp", at(shortcut, 105), folder)

    -- Up a boardwalk, a rope ladder and a rope bridge to the observatory's spire.
    DiscoveryProps.place("BrokenObservatory", LookoutClimb.build(LOOKOUT, folder), folder)
end

-- Builds the greybox under `parent` and returns its folder.
function Greybox.build(parent: Instance): Folder
    local world = Build.folder(Greybox.FolderName, parent)
    -- Paths first (they say where the trails run), then the floor is painted and
    -- written into the Terrain before anything carves into it or stands on it.
    local corridors = buildPaths(world)
    paintCampGround()
    paintGroveGround(corridors)
    paintQuarryGround()
    paintRuinsGround()
    paintArchiveGround()
    paintMeadowGrass(meadowKeepOut(corridors))
    paintStreamBanks()
    buildGround(world)
    buildCamp(world)
    buildGrove(world)
    buildQuarryAndCaverns(world)
    buildBasin(world)
    buildRuins(world)
    buildComplex(world)
    buildDiscoveries(world)
    buildAlloySeams(world)
    buildMeadows(world, corridors)
    -- (Off the trails, and out of the stream.)
    local keepOut = table.clone(corridors)
    for _, area in Stream.areas(8) do
        table.insert(keepOut, area)
    end
    NetworkPylons.build(keepOut, world)
    WardenArenaBuild.build(world)
    SanctuaryBuild.build(world)
    return world
end

return Greybox
