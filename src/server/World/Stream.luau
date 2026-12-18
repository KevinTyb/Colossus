--!strict

--[[
    The Camp stream, carved into the Terrain valley floor: it rises from a rocky spring
    in the south hill, winds past the Camp and the waterwheel, and runs into an old stone
    intake where it drops underground. It comes out again from an ancient conduit spout
    in the Guardian's Basin wall and pours into the Guardian's pool: the old builders fed
    the Guardian on purpose.

    The channel is carved with overlapping balls along a smooth curve (TrailPath), so it
    winds with soft round banks and rounded ends instead of a straight box. A bed of mud
    goes under it first (the valley floor is only one voxel deep), then the channel is
    hollowed out, then the water goes in a little below the grass, so the water surface
    never lies level with any ground (that flickers).

    With the Valley art kits the spring, intake and spout are kit pieces; without them,
    plain stone parts stand in.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local TrailPath = require(ReplicatedStorage.Shared.World.TrailPath)

local Stream = {}

-- Where the water surface sits, a little below the grass.
Stream.SurfaceY = -0.8
-- The kit the stream pieces (spring, intake, spout) come from.
Stream.KitName = "StreamKit"

-- The stream's course from the spring to the intake. It runs straight north past the
-- waterwheel (x 90, z 270) and under the Quarry bridge (x 90, z 220).
Stream.Points = {
    Vector3.new(108, 0, 432),
    Vector3.new(101, 0, 392),
    Vector3.new(93, 0, 340),
    Vector3.new(90, 0, 300),
    Vector3.new(90, 0, 270),
    Vector3.new(90, 0, 232),
    Vector3.new(88, 0, 205),
    Vector3.new(78, 0, 172),
    Vector3.new(64, 0, 146),
    Vector3.new(60, 0, 134),
}

-- How wide the channel is at the grass, roughly.
local CARVE_RADIUS = 8
local CARVE_Y = 1
local BED_RADIUS = 11
local BED_Y = -11.5
local WATER_WIDTH = 13

-- How far the water runs on past the last point, into the intake's tunnel (9 deep).
local INTO_INTAKE = 7

-- Which way the water flows at the intake.
local function intakeFlow(): Vector3
    local last, before = Stream.Points[#Stream.Points], Stream.Points[#Stream.Points - 1]
    return Vector3.new(last.X - before.X, 0, last.Z - before.Z).Unit
end

-- Pieces along the stream; `intoIntake` carries the last one on into the intake's tunnel.
local function samples(step: number, intoIntake: boolean?): { TrailPath.Segment }
    local points: { TrailPath.Point } = {}
    for _, point in Stream.Points do
        table.insert(points, { x = point.X, z = point.Z })
    end
    if intoIntake then
        local beyond = Stream.Points[#Stream.Points] + intakeFlow() * INTO_INTAKE
        table.insert(points, { x = beyond.X, z = beyond.Z })
    end
    return TrailPath.segments(points, step)
end

-- Circles along the stream, for scatter and paths that should keep off it.
function Stream.areas(radius: number): { { centre: Vector3, radius: number } }
    local areas = {}
    for _, segment in samples(radius) do
        table.insert(areas, { centre = Vector3.new(segment.x, 0, segment.z), radius = radius })
    end
    return areas
end

--[[
    Spots along one bank, `offset` studs from the middle of the stream (positive is the
    west bank, the Camp's side), every `step` studs, each with the stream's direction there.
]]
function Stream.bank(offset: number, step: number): { { at: Vector3, along: Vector3 } }
    local spots = {}
    for _, segment in samples(step) do
        local along = Vector3.new(segment.dx, 0, segment.dz)
        local across = Vector3.new(segment.dz, 0, -segment.dx)
        table.insert(spots, { at = Vector3.new(segment.x, 0, segment.z) + across * offset, along = along })
    end
    return spots
end

-- A ground frame at `position` with a kit prop's front (+Z) pointing along `direction`.
local function along(position: Vector3, direction: Vector3): CFrame
    return CFrame.lookAt(position, position - direction)
end

local function stone(name: string, size: Vector3, frame: CFrame, parent: Instance): Part
    return Build.part(name, size, frame, Palette.StoneMid, parent, { material = Enum.Material.Slate })
end

-- How wide and deep a pool on the stream is (the waterwheel turns in one).
local POOL_RADIUS = 11
local POOL_DEPTH = 12

local function carve(pools: { Vector3 })
    local terrain = workspace.Terrain
    terrain:SetMaterialColor(Enum.Material.Mud, Palette.Soil)
    local path = samples(2.5, true)
    -- Mud under the whole course first, then hollow it out, then fill the water, so no
    -- later ball refills an earlier hollow.
    for _, segment in path do
        terrain:FillBall(Vector3.new(segment.x, BED_Y, segment.z), BED_RADIUS, Enum.Material.Mud)
    end
    for _, pool in pools do
        terrain:FillBall(Vector3.new(pool.X, -POOL_DEPTH - 6, pool.Z), POOL_RADIUS + 6, Enum.Material.Mud)
    end
    for _, segment in path do
        terrain:FillBall(Vector3.new(segment.x, CARVE_Y, segment.z), CARVE_RADIUS, Enum.Material.Air)
    end
    for _, pool in pools do
        terrain:FillCylinder(
            CFrame.new(pool.X, -POOL_DEPTH / 2 + 1, pool.Z),
            POOL_DEPTH + 2,
            POOL_RADIUS,
            Enum.Material.Air
        )
    end
    -- The water goes in voxel column by voxel column with WriteVoxels: a Fill call rounds
    -- a part-full voxel up to full, which would put the surface 2 studs above the grass.
    -- A voxel's surface sits 4 x (occupancy - 0.5) above its top (measured in Studio), so
    -- the top layer (y -4 to 0) is written part full to put the surface at SurfaceY, with
    -- a full layer of water under it.
    local topOccupancy = 0.5 + Stream.SurfaceY / 4
    -- Each column once, by its corner (x, z on the 4-stud grid).
    local columns: { [string]: Vector2 } = {}
    local half = WATER_WIDTH / 2
    for _, segment in path do
        local across = Vector3.new(segment.dz, 0, -segment.dx)
        for offset = -half, half, 2 do
            local spot = Vector3.new(segment.x, 0, segment.z) + across * offset
            local x, z = math.floor(spot.X / 4) * 4, math.floor(spot.Z / 4) * 4
            columns[`{x},{z}`] = Vector2.new(x, z)
        end
    end
    -- Pools are deeper: three layers of columns down to -12.
    local deep: { [string]: boolean } = {}
    for _, pool in pools do
        for x = pool.X - POOL_RADIUS, pool.X + POOL_RADIUS, 2 do
            for z = pool.Z - POOL_RADIUS, pool.Z + POOL_RADIUS, 2 do
                if (Vector2.new(x - pool.X, z - pool.Z)).Magnitude <= POOL_RADIUS - 1 then
                    local cx, cz = math.floor(x / 4) * 4, math.floor(z / 4) * 4
                    columns[`{cx},{cz}`] = Vector2.new(cx, cz)
                    deep[`{cx},{cz}`] = true
                end
            end
        end
    end
    -- One column: [x][y][z], layers from the bottom up, the top one (-4..0) part full.
    local shallow = {
        materials = { { { Enum.Material.Water }, { Enum.Material.Water } } },
        occupancies = { { { 1 }, { topOccupancy } } },
    }
    local pooled = {
        materials = { { { Enum.Material.Water }, { Enum.Material.Water }, { Enum.Material.Water } } },
        occupancies = { { { 1 }, { 1 }, { topOccupancy } } },
    }
    for key, corner in columns do
        local fill = if deep[key] then pooled else shallow
        local bottom = if deep[key] then -12 else -8
        local region = Region3.new(Vector3.new(corner.X, bottom, corner.Y), Vector3.new(corner.X + 4, 0, corner.Y + 4))
        terrain:WriteVoxels(region, 4, fill.materials, fill.occupancies)
    end
end

-- The spring: the stream comes out of a rocky face in the south hill.
local function spring(parent: Instance)
    local first, second = Stream.Points[1], Stream.Points[2]
    local downstream = Vector3.new(second.X - first.X, 0, second.Z - first.Z).Unit
    local terrain = workspace.Terrain
    terrain:SetMaterialColor(Enum.Material.Rock, Palette.StoneShadow)
    -- Rocks round the spring, behind and either side of the channel's head.
    local right = Vector3.new(downstream.Z, 0, -downstream.X)
    for _, rock in
        {
            { at = -downstream * 10 + Vector3.new(0, 6, 0), radius = 10 },
            { at = right * 10 - downstream * 4 + Vector3.new(0, 3, 0), radius = 7 },
            { at = -right * 10 - downstream * 4 + Vector3.new(0, 4, 0), radius = 8 },
        }
    do
        terrain:FillBall(first + rock.at, rock.radius, Enum.Material.Rock)
    end
    Kit.place(Stream.KitName, "VV_Valley_Spring_A", "VV_Valley_Spring", along(first, downstream), nil, parent)
end

-- A low leafy mound behind the intake, as if the water runs into the hillside. Built
-- before the channel is carved, so the water runs on into the arch.
local function intakeMound()
    local last = Stream.Points[#Stream.Points]
    workspace.Terrain:FillBall(last + intakeFlow() * 11 + Vector3.new(0, -3, 0), 10, Enum.Material.LeafyGrass)
end

-- The intake at the end: an old stone arch the water runs into and vanishes.
local function intake(parent: Instance)
    local last = Stream.Points[#Stream.Points]
    local flow = intakeFlow()
    -- The kit piece's front faces upstream, towards the water coming in. Its tunnel floor
    -- sits a little under the water, so the water visibly runs in.
    local frame = along(last, -flow)
    local kitFrame = frame + Vector3.new(0, Stream.SurfaceY - 0.7, 0)
    if Kit.place(Stream.KitName, "VV_Valley_Culvert_A", "VV_Valley_Culvert", kitFrame, nil, parent) ~= nil then
        return
    end
    local model = Build.model("VV_Valley_Culvert", parent)
    -- An arch set into a low mound: two piers, a lintel with a teal glyph, a dark mouth.
    for _, side in { -1, 1 } do
        stone("Pier", Vector3.new(3, 9, 5), frame * CFrame.new(side * 7.5, 3.5, 0), model)
    end
    stone("Lintel", Vector3.new(18, 3, 5.4), frame * CFrame.new(0, 8.5, 0), model)
    stone("Back", Vector3.new(14, 10, 3), frame * CFrame.new(0, 2, 3.5), model)
    local mouth = Build.part(
        "Mouth",
        Vector3.new(11.8, 6.4, 0.4),
        frame * CFrame.new(0, 0.6, 1.9),
        Palette.Ink,
        model,
        { material = Enum.Material.SmoothPlastic, canCollide = false }
    )
    mouth.CastShadow = false
    local glyph = Build.part(
        "Glyph",
        Vector3.new(3, 1, 0.2),
        frame * CFrame.new(0, 8.5, -2.75),
        Palette.TealDeep,
        model,
        { material = Enum.Material.Neon, canCollide = false }
    )
    glyph.CastShadow = false
end

--[[
    The spout in the Basin wall at `rim` (on the rim, ground level), facing `inward`
    (towards the Guardian), with water falling from it into the pool.
]]
local function spout(rim: Vector3, inward: Vector3, parent: Instance)
    -- Stand it on the rim's real surface (the Basin's terrain rim is higher than the
    -- valley floor), a little sunk in, so its base never lies along the terrain surface
    -- (that flickers).
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { workspace.Terrain }
    local hit = workspace:Raycast(rim + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), params)
    local groundY = if hit ~= nil then hit.Position.Y - 0.5 else rim.Y
    local frame = along(Vector3.new(rim.X, groundY, rim.Z), inward)
    local model = Build.model("VV_Valley_BasinSpout", parent)
    local lip: CFrame
    if Kit.place(Stream.KitName, "VV_Valley_Spout_A", "Spout", frame, nil, model) ~= nil then
        lip = frame * CFrame.new(0, 5.8, 3.3)
    else
        stone("Wall", Vector3.new(12, 8, 4), frame * CFrame.new(0, 4, 0), model)
        Build.part(
            "Pipe",
            Vector3.new(2.6, 2.6, 4),
            frame * CFrame.new(0, 6, 3.4),
            Palette.BrassShadow,
            model,
            { material = Enum.Material.Metal }
        )
        lip = frame * CFrame.new(0, 6, 5.4)
    end
    -- The falling water: a pale sheet with a little spray where it lands.
    local fall = Build.part(
        "Waterfall",
        Vector3.new(2.2, 6, 0.5),
        lip * CFrame.new(0, -3, 0.4),
        Palette.River,
        model,
        { material = Enum.Material.Glass, transparency = 0.35, canCollide = false }
    )
    fall.CastShadow = false
    local splash = Instance.new("Attachment")
    splash.Position = Vector3.new(0, -3, 0)
    splash.Parent = fall
    local spray = Instance.new("ParticleEmitter")
    spray.Color = ColorSequence.new(Palette.TealPale)
    spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.6) })
    spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
    spray.Lifetime = NumberRange.new(0.5, 1)
    spray.Rate = 18
    spray.Speed = NumberRange.new(2, 4)
    spray.SpreadAngle = Vector2.new(60, 60)
    spray.Parent = splash
end

-- Builds the stream, its spring and intake, and the spout into the Basin centred at `basin`.
-- Builds the stream, its spring and its intake, with a deeper pool round each of `pools`
-- (spots on the stream). The spout comes later (Stream.buildSpout).
function Stream.build(parent: Instance, pools: { Vector3 })
    local folder = Build.folder("Stream", parent)
    intakeMound()
    carve(pools)
    -- Close the notch the carving leaves in the mound behind the tunnel's back wall.
    local last = Stream.Points[#Stream.Points]
    workspace.Terrain:FillBall(
        last + intakeFlow() * (INTO_INTAKE + 10) + Vector3.new(0, -2, 0),
        7,
        Enum.Material.LeafyGrass
    )
    spring(folder)
    intake(folder)
end

--[[
    The spout where the stream comes out into the Basin centred at `basin`, on its rim
    `basinRim` studs out, on the side nearest the intake. Call it once the Basin's
    terrain rim is built, so the spout stands on it.
]]
function Stream.buildSpout(basin: Vector3, basinRim: number, parent: Instance)
    local intakeAt = Stream.Points[#Stream.Points]
    local outward = Vector3.new(intakeAt.X - basin.X, 0, intakeAt.Z - basin.Z).Unit
    spout(Vector3.new(basin.X, 0, basin.Z) + outward * basinRim, -outward, parent)
end

return Stream
