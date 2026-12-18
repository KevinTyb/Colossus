--!strict

--[[
    The Luminous Caverns on greybox: a collapsed shaft in the Ironwood Quarry floor,
    a ramp and tunnel down under the east cliffs, and a cave chamber below the valley
    with crystal deposits, glowing pools, Scavengers and a hidden side chamber.

    Rubble fills the shaft (parts tagged "ShaftRubble"). It is the same for everyone on
    the server; each player's client hides it once they have cleared it with a Tier II
    strike (ShaftService and ShaftController), the same way restoration is personal.

    All positions are offsets from the Quarry centre. The shaft runs east: the ramp
    starts at the Quarry floor at x +28 and reaches the chamber floor (y -36) at x +130.
    The valley ground and the Quarry floor leave a hole over the open part of the shaft.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local CollisionGroups = require(script.Parent.CollisionGroups)
local Palette = require(script.Parent.Palette)

export type Hooks = {
    -- Places a resource node (the Greybox's node builder).
    node: (
        name: string,
        nodeType: string,
        size: Vector3,
        position: Vector3,
        color: Color3,
        parent: Instance
    ) -> BasePart,
    -- Places an enemy spawn marker.
    enemySpawn: (name: string, enemyType: string, position: Vector3, parent: Instance) -> (),
}

local Caverns = {}

-- The open part of the shaft (x along the ramp, z across it), as offsets from the Quarry centre.
local HOLE_MIN = Vector2.new(28, -47)
local HOLE_MAX = Vector2.new(62, -33)
local SHAFT_Z = -40
local RAMP_WIDTH = 12
-- The ramp: Quarry floor to the bottom of the open shaft, then the tunnel down to the chamber.
local TOP = Vector3.new(28, 0, SHAFT_Z)
local MIDDLE = Vector3.new(62, -12, SHAFT_Z)
local BOTTOM = Vector3.new(130, -36, SHAFT_Z)
-- The chamber, offsets from the Quarry centre: x 130 to 250, z -70 to 50, floor top at y -36.
local FLOOR_Y = -36
local CEILING_Y = -6
local CHAMBER_MIN = Vector2.new(130, -70)
local CHAMBER_MAX = Vector2.new(250, 50)
-- The hidden side chamber behind the north wall, reached through a narrow gap.
local GAP_X = Vector2.new(224, 229)
local HIDDEN_MIN = Vector2.new(212, -96)
local HIDDEN_MAX = Vector2.new(246, -70)
local HIDDEN_CEILING_Y = -18

-- The hole the valley ground and the Quarry floor leave open, in world X and Z.
function Caverns.shaftHole(quarry: Vector3): (Vector2, Vector2)
    local centre = Vector2.new(quarry.X, quarry.Z)
    return centre + HOLE_MIN, centre + HOLE_MAX
end

-- The spot that the Caverns label, the scanner and the objective point at.
function Caverns.shaftEntrance(quarry: Vector3): Vector3
    return quarry + Vector3.new((HOLE_MIN.X + HOLE_MAX.X) / 2, 0, SHAFT_Z)
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number)
    local pointLight = Instance.new("PointLight")
    pointLight.Color = color
    pointLight.Range = range
    pointLight.Brightness = brightness
    pointLight.Shadows = false
    pointLight.Parent = parent
end

-- An axis-aligned box from (x0, y0, z0) to (x1, y1, z1), offsets from `origin`.
local function box(
    name: string,
    origin: Vector3,
    from: Vector3,
    to: Vector3,
    color: Color3,
    parent: Instance,
    material: Enum.Material?
): Part
    local low = Vector3.new(math.min(from.X, to.X), math.min(from.Y, to.Y), math.min(from.Z, to.Z))
    local high = Vector3.new(math.max(from.X, to.X), math.max(from.Y, to.Y), math.max(from.Z, to.Z))
    return Build.part(name, high - low, CFrame.new(origin + (low + high) / 2), color, parent, {
        material = material or Enum.Material.Slate,
    })
end

-- A clump of teal crystal shards with a glow, for dressing (not minable).
local function crystalClump(name: string, position: Vector3, scale: number, rng: Random, parent: Instance)
    local clump = Build.model(name, parent)
    for i = 1, 4 do
        local height = rng:NextNumber(3, 7) * scale
        local width = rng:NextNumber(0.8, 1.6) * scale
        local tilt = CFrame.Angles(
            math.rad(rng:NextNumber(-25, 25)),
            rng:NextNumber(0, math.pi * 2),
            math.rad(rng:NextNumber(-25, 25))
        )
        local shard = Build.part(
            `{name}_Shard{i}`,
            Vector3.new(width, height, width),
            CFrame.new(position) * tilt * CFrame.new(0, height / 2 - 0.5, 0),
            Palette.CoreTeal,
            clump,
            { material = Enum.Material.Neon, castShadow = false }
        )
        shard.CanCollide = i == 1
        CollectionService:AddTag(shard, "HeartPulse")
        if i == 1 then
            light(shard, Palette.CoreTeal, 18 * scale, 1.6)
        end
    end
end

-- The surface landmark: an ancient stone frame and curbs around the hole, with rubble in it.
local function buildShaftTop(quarry: Vector3, parent: Instance)
    local shaft = Build.folder("Shaft", parent)
    local z0, z1 = HOLE_MIN.Y, HOLE_MAX.Y
    -- Low curbs along the sides and the far end, so nobody walks in sideways.
    box(
        "VV_Ancient_ShaftCurb_N",
        quarry,
        Vector3.new(HOLE_MIN.X, 0, z0 - 2),
        Vector3.new(HOLE_MAX.X + 2, 2.5, z0),
        Palette.StoneShadow,
        shaft
    )
    box(
        "VV_Ancient_ShaftCurb_S",
        quarry,
        Vector3.new(HOLE_MIN.X, 0, z1),
        Vector3.new(HOLE_MAX.X + 2, 2.5, z1 + 2),
        Palette.StoneShadow,
        shaft
    )
    box(
        "VV_Ancient_ShaftCurb_E",
        quarry,
        Vector3.new(HOLE_MAX.X, 0, z0),
        Vector3.new(HOLE_MAX.X + 2, 2.5, z1),
        Palette.StoneShadow,
        shaft
    )
    -- An ancient frame over the way in, at the top of the ramp.
    box(
        "VV_Ancient_ShaftPillar_N",
        quarry,
        Vector3.new(HOLE_MIN.X - 1, 0, z0 - 3),
        Vector3.new(HOLE_MIN.X + 2, 18, z0),
        Palette.StoneMid,
        shaft
    )
    box(
        "VV_Ancient_ShaftPillar_S",
        quarry,
        Vector3.new(HOLE_MIN.X - 1, 0, z1),
        Vector3.new(HOLE_MIN.X + 2, 18, z1 + 3),
        Palette.StoneMid,
        shaft
    )
    box(
        "VV_Ancient_ShaftLintel",
        quarry,
        Vector3.new(HOLE_MIN.X - 1.5, 18, z0 - 3.5),
        Vector3.new(HOLE_MIN.X + 2.5, 21, z1 + 3.5),
        Palette.StoneMid,
        shaft
    )
    local band = box(
        "VV_Ancient_ShaftLintelGlow",
        quarry,
        Vector3.new(HOLE_MIN.X - 1.6, 19, z0 - 1),
        Vector3.new(HOLE_MIN.X - 1.4, 20, z1 + 1),
        Palette.CoreTeal,
        shaft,
        Enum.Material.Neon
    )
    band.CanCollide = false
    band.CastShadow = false

    -- The rubble: a fallen slab across the hole, boulders and broken beams, with teal
    -- light seeping out around it. All of it disappears for a player who clears it.
    local rubble = Build.model("ShaftRubble", shaft)
    local centre = quarry + Vector3.new((HOLE_MIN.X + HOLE_MAX.X) / 2, 0.6, SHAFT_Z)
    local pieces: { BasePart } = {}
    local slabFrame = CFrame.new(centre) * CFrame.Angles(math.rad(3), 0, math.rad(-4))
    table.insert(
        pieces,
        Build.part(
            "VV_Ancient_ShaftRubble_Slab",
            Vector3.new(HOLE_MAX.X - HOLE_MIN.X + 1, 2, HOLE_MAX.Y - HOLE_MIN.Y + 1),
            slabFrame,
            Palette.StoneShadow,
            rubble,
            { material = Enum.Material.Slate }
        )
    )
    for i, spec in
        {
            { Vector3.new(-10, 2.5, -2), Vector3.new(6, 5, 5) },
            { Vector3.new(-4, 2, 3), Vector3.new(5, 4, 4) },
            { Vector3.new(5, 2.2, -1), Vector3.new(7, 4.5, 6) },
            { Vector3.new(12, 1.8, 2.5), Vector3.new(4, 3.5, 4) },
            { Vector3.new(0, 1.6, -4), Vector3.new(3, 3, 3) },
        }
    do
        local rock = Build.part(
            `VV_Ancient_ShaftRubble_Rock{i}`,
            spec[2],
            CFrame.new(centre + spec[1]) * CFrame.Angles(0.3 * i, 0.7 * i, 0.2 * i),
            Palette.StoneMid,
            rubble,
            { material = Enum.Material.Slate }
        )
        table.insert(pieces, rock)
    end
    type Beam = { at: Vector3, turn: number }
    local beams: { Beam } = { { at = Vector3.new(-6, 2.6, 1), turn = 0.5 }, { at = Vector3.new(7, 3, 0), turn = -0.4 } }
    for i, spec in beams do
        table.insert(
            pieces,
            Build.part(
                `VV_Ancient_ShaftRubble_Beam{i}`,
                Vector3.new(18, 1.2, 1.2),
                CFrame.new(centre + spec.at) * CFrame.Angles(0, spec.turn, math.rad(12)),
                Palette.Timber,
                rubble,
                { material = Enum.Material.WoodPlanks }
            )
        )
    end
    -- Teal light leaking through the cracks.
    for i, x in { -14, 0, 13 } do
        local crack = Build.part(
            `VV_Ancient_ShaftRubble_Glow{i}`,
            Vector3.new(0.6, 0.3, HOLE_MAX.Y - HOLE_MIN.Y - 2),
            slabFrame * CFrame.new(x, 1.05, 0) * CFrame.Angles(0, 0.2 * i, 0),
            Palette.CoreTeal,
            rubble,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        crack.CanQuery = false
        if i == 2 then
            light(crack, Palette.CoreTeal, 24, 2)
        end
        table.insert(pieces, crack)
    end
    for _, piece in pieces do
        CollectionService:AddTag(piece, "ShaftRubble")
        -- Enemies pass through it (their barrier keeps them out of the hole), and the
        -- strike's line-of-sight check sees through it.
        piece.CollisionGroup = CollisionGroups.ShaftRubble
        piece.CanQuery = false
    end
    -- Invisible walls round the opening that only enemies bump into.
    local barrierHeight = 10
    for i, wall in
        {
            { Vector3.new(HOLE_MIN.X - 1, 0, z0 - 1), Vector3.new(HOLE_MAX.X + 1, barrierHeight, z0) },
            { Vector3.new(HOLE_MIN.X - 1, 0, z1), Vector3.new(HOLE_MAX.X + 1, barrierHeight, z1 + 1) },
            { Vector3.new(HOLE_MIN.X - 1, 0, z0), Vector3.new(HOLE_MIN.X, barrierHeight, z1) },
            { Vector3.new(HOLE_MAX.X, 0, z0), Vector3.new(HOLE_MAX.X + 1, barrierHeight, z1) },
        }
    do
        local barrier = box(`VV_Cave_EnemyBarrier_{i}`, quarry, wall[1], wall[2], Palette.Ink, shaft)
        barrier.Transparency = 1
        barrier.CanQuery = false
        barrier.CanTouch = false
        barrier.CastShadow = false
        barrier.CollisionGroup = CollisionGroups.EnemyBarrier
    end
    local slab = pieces[1]
    slab:SetAttribute("ScanTitle", "Collapsed Shaft")
    slab:SetAttribute(
        "ScanDetail",
        "Rubble blocks an old shaft. Teal light glows below. A Reinforced Gauntlet strike could break through."
    )
    slab:SetAttribute("ScanHideFlag", "ShaftCleared")
    CollectionService:AddTag(slab, "ScanLandmark")
end

-- The ramp and tunnel from the Quarry floor down to the chamber.
local function buildDescent(quarry: Vector3, parent: Instance)
    local descent = Build.folder("Descent", parent)
    local z0, z1 = HOLE_MIN.Y, HOLE_MAX.Y
    Build.ramp("VV_Cave_Ramp_Upper", quarry + TOP, quarry + MIDDLE, RAMP_WIDTH + 2, 2, Palette.StoneShadow, descent, {
        material = Enum.Material.Slate,
    })
    Build.ramp(
        "VV_Cave_Ramp_Lower",
        quarry + MIDDLE,
        quarry + BOTTOM,
        RAMP_WIDTH + 2,
        2,
        Palette.StoneShadow,
        descent,
        {
            material = Enum.Material.Slate,
        }
    )
    -- Shaft walls: open to the sky over the upper ramp, then a roofed tunnel. They stand
    -- a little inside the hole and up to the Quarry floor's top, so the cut edges of the
    -- grass and floor slabs sit inside them (faces in the same plane flicker).
    local inset, top = 0.15, 0.45
    box(
        "VV_Cave_ShaftWall_W",
        quarry,
        Vector3.new(HOLE_MIN.X - 2, -16, z0 - 2),
        Vector3.new(HOLE_MIN.X + inset, -0.2, z1 + 2),
        Palette.CaveDark,
        descent
    )
    box(
        "VV_Cave_ShaftWall_N",
        quarry,
        Vector3.new(HOLE_MIN.X - 2, -16, z0 - 2),
        Vector3.new(HOLE_MAX.X + 2, top, z0 + inset),
        Palette.CaveDark,
        descent
    )
    box(
        "VV_Cave_ShaftWall_S",
        quarry,
        Vector3.new(HOLE_MIN.X - 2, -16, z1 - inset),
        Vector3.new(HOLE_MAX.X + 2, top, z1 + 2),
        Palette.CaveDark,
        descent
    )
    -- Over the tunnel mouth at the far end of the open shaft.
    box(
        "VV_Cave_ShaftLintel",
        quarry,
        Vector3.new(HOLE_MAX.X - inset, -5, z0 - 2),
        Vector3.new(HOLE_MAX.X + 2, top, z1 + 2),
        Palette.CaveDark,
        descent
    )
    local x0, x1 = HOLE_MAX.X, CHAMBER_MIN.X
    box(
        "VV_Cave_TunnelWall_N",
        quarry,
        Vector3.new(x0, -40, z0 - 2),
        Vector3.new(x1, -4, z0),
        Palette.CaveDark,
        descent
    )
    box(
        "VV_Cave_TunnelWall_S",
        quarry,
        Vector3.new(x0, -40, z1),
        Vector3.new(x1, -4, z1 + 2),
        Palette.CaveDark,
        descent
    )
    box(
        "VV_Cave_TunnelRoof",
        quarry,
        Vector3.new(x0, -5, z0 - 2),
        Vector3.new(x1, -4, z1 + 2),
        Palette.CaveDark,
        descent
    )
    -- Teal guide strips along both walls and lamps every 16 studs, brighter as you go down.
    for _, side in { z0 + 0.3, z1 - 0.3 } do
        for i = 0, 1 do
            local from = if i == 0 then TOP else MIDDLE
            local to = if i == 0 then MIDDLE else BOTTOM
            local strip = Build.ramp(
                `VV_Cave_GuideStrip_{i + 1}`,
                quarry + Vector3.new(from.X, from.Y + 0.6, side),
                quarry + Vector3.new(to.X, to.Y + 0.6, side),
                0.4,
                0.3,
                Palette.CoreTeal,
                descent,
                { material = Enum.Material.Neon, canCollide = false, castShadow = false }
            )
            strip.CanQuery = false
        end
    end
    -- Lamps on the north wall, starting where they sit well below the Quarry floor.
    for x = HOLE_MIN.X + 24, CHAMBER_MIN.X - 4, 16 do
        local t = (x - TOP.X) / (BOTTOM.X - TOP.X)
        local y = if x <= MIDDLE.X
            then TOP.Y + (MIDDLE.Y - TOP.Y) * (x - TOP.X) / (MIDDLE.X - TOP.X)
            else MIDDLE.Y + (BOTTOM.Y - MIDDLE.Y) * (x - MIDDLE.X) / (BOTTOM.X - MIDDLE.X)
        local lamp = Build.part(
            "VV_Cave_Lamp",
            Vector3.new(1, 1, 1),
            CFrame.new(quarry + Vector3.new(x, y + 5, z0 + 0.65)),
            Palette.CoreTeal,
            descent,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        lamp.CanQuery = false
        light(lamp, Palette.CoreTeal, 16 + t * 8, 1 + t)
    end
end

local function buildChamber(quarry: Vector3, parent: Instance, hooks: Hooks)
    local chamber = Build.folder("Chamber", parent)
    local min, max = CHAMBER_MIN, CHAMBER_MAX
    local z0, z1 = HOLE_MIN.Y, HOLE_MAX.Y
    local dark = Palette.CaveDark
    box(
        "VV_Cave_Floor",
        quarry,
        Vector3.new(min.X, FLOOR_Y - 2, min.Y),
        Vector3.new(max.X, FLOOR_Y, max.Y),
        dark,
        chamber
    )
    box("VV_Cave_Ceiling", quarry, Vector3.new(min.X, CEILING_Y, min.Y), Vector3.new(max.X, -4, max.Y), dark, chamber)
    -- Walls, with the tunnel mouth in the west wall and the hidden gap in the north wall.
    local low, high = FLOOR_Y - 2, -4
    box(
        "VV_Cave_Wall_W1",
        quarry,
        Vector3.new(min.X - 2, low, min.Y - 2),
        Vector3.new(min.X, high, z0 - 2),
        dark,
        chamber
    )
    box(
        "VV_Cave_Wall_W2",
        quarry,
        Vector3.new(min.X - 2, low, z1 + 2),
        Vector3.new(min.X, high, max.Y + 2),
        dark,
        chamber
    )
    box(
        "VV_Cave_Wall_E",
        quarry,
        Vector3.new(max.X, low, min.Y - 2),
        Vector3.new(max.X + 2, high, max.Y + 2),
        dark,
        chamber
    )
    box("VV_Cave_Wall_S", quarry, Vector3.new(min.X, low, max.Y), Vector3.new(max.X, high, max.Y + 2), dark, chamber)
    box("VV_Cave_Wall_N1", quarry, Vector3.new(min.X, low, min.Y - 2), Vector3.new(GAP_X.X, high, min.Y), dark, chamber)
    box("VV_Cave_Wall_N2", quarry, Vector3.new(GAP_X.Y, low, min.Y - 2), Vector3.new(max.X, high, min.Y), dark, chamber)
    box(
        "VV_Cave_Wall_NGapTop",
        quarry,
        Vector3.new(GAP_X.X, FLOOR_Y + 8, min.Y - 2),
        Vector3.new(GAP_X.Y, high, min.Y),
        dark,
        chamber
    )

    local rng = Random.new(3101)
    -- Rock pillars from floor to ceiling. The last one hides the gap to the side chamber.
    type Round = { at: Vector2, size: number }
    local pillars: { Round } = {
        { at = Vector2.new(160, -50), size = 9 },
        { at = Vector2.new(200, 20), size = 10 },
        { at = Vector2.new(235, -30), size = 8 },
        { at = Vector2.new(172, 36), size = 7 },
        { at = Vector2.new(226.5, -61), size = 9 },
    }
    for _, spec in pillars do
        local height = CEILING_Y - FLOOR_Y
        Build.part(
            "VV_Cave_Pillar",
            Vector3.new(height, spec.size, spec.size),
            CFrame.new(quarry + Vector3.new(spec.at.X, FLOOR_Y + height / 2, spec.at.Y))
                * CFrame.Angles(0, 0, math.rad(90)),
            Palette.StoneShadow,
            chamber,
            { shape = Enum.PartType.Cylinder, material = Enum.Material.Slate }
        )
    end
    -- Glowing pools that heal.
    local pools: { Round } = {
        { at = Vector2.new(150, 10), size = 14 },
        { at = Vector2.new(215, 30), size = 18 },
        { at = Vector2.new(190, -55), size = 12 },
    }
    for i, spec in pools do
        local centre = quarry + Vector3.new(spec.at.X, FLOOR_Y, spec.at.Y)
        local pool = Build.disc(
            "VV_Cave_HealPool",
            spec.size,
            0.3,
            centre + Vector3.new(0, 0.12, 0),
            Palette.CoreTeal,
            chamber,
            { material = Enum.Material.Neon, transparency = 0.55, canCollide = false, castShadow = false }
        )
        pool.CanQuery = false
        light(pool, Palette.CoreTeal, spec.size * 2, 2)
        -- Standing in it heals quickly (CombatService). The scanner explains it.
        pool:SetAttribute("Radius", spec.size / 2)
        CollectionService:AddTag(pool, "HealPool")
        CollectionService:AddTag(pool, "HeartPulse")
        pool:SetAttribute("ScanTitle", "Luminous Pool")
        pool:SetAttribute("ScanDetail", "Crystal-charged water. Stand in it to heal quickly, even mid-fight.")
        CollectionService:AddTag(pool, "ScanLandmark")
        local sparkles = Instance.new("ParticleEmitter")
        sparkles.Color = ColorSequence.new(Palette.CoreTeal)
        sparkles.LightEmission = 1
        sparkles.Rate = spec.size / 2
        sparkles.Lifetime = NumberRange.new(1.5, 3)
        sparkles.Speed = NumberRange.new(1, 3)
        sparkles.SpreadAngle = Vector2.new(10, 10)
        sparkles.Size = NumberSequence.new(0.25, 0)
        sparkles.EmissionDirection = Enum.NormalId.Right
        sparkles.Parent = pool
        -- A ring of low rocks around the water.
        local stones = math.floor(spec.size * 0.9)
        for k = 1, stones do
            local angle = (k / stones) * math.pi * 2 + i
            local radius = spec.size / 2 + 0.4
            local size = rng:NextNumber(1.2, 2.2)
            Build.part(
                "VV_Cave_PoolRim",
                Vector3.new(size * 1.4, size * 0.6, size),
                CFrame.new(centre + Vector3.new(math.cos(angle) * radius, size * 0.25, math.sin(angle) * radius))
                    * CFrame.Angles(0, -angle, rng:NextNumber(-0.2, 0.2)),
                Palette.StoneShadow,
                chamber,
                { material = Enum.Material.Slate }
            )
        end
    end
    -- Crystal clumps on the walls and floor.
    for i, offset in
        {
            Vector2.new(134, -60),
            Vector2.new(134, 30),
            Vector2.new(180, -67),
            Vector2.new(246, -10),
            Vector2.new(246, 44),
            Vector2.new(205, 47),
            Vector2.new(160, 47),
            Vector2.new(190, -15),
        }
    do
        crystalClump(
            `VV_Cave_Crystals_{i}`,
            quarry + Vector3.new(offset.X, FLOOR_Y, offset.Y),
            rng:NextNumber(0.9, 1.5),
            rng,
            chamber
        )
    end
    -- An old miners' lantern on a post by the tunnel mouth, the last warm light.
    local postBase = quarry + Vector3.new(min.X + 4, FLOOR_Y, z0 - 3)
    Build.part(
        "VV_Cave_LanternPost",
        Vector3.new(0.6, 7, 0.6),
        CFrame.new(postBase + Vector3.new(0, 3.5, 0)),
        Palette.Timber,
        chamber,
        {
            material = Enum.Material.Wood,
        }
    )
    Build.part(
        "VV_Cave_LanternArm",
        Vector3.new(0.4, 0.4, 2),
        CFrame.new(postBase + Vector3.new(0, 6.8, 0.8)),
        Palette.Timber,
        chamber,
        {
            material = Enum.Material.Wood,
        }
    )
    Build.part(
        "VV_Cave_LanternCap",
        Vector3.new(1, 0.3, 1),
        CFrame.new(postBase + Vector3.new(0, 6.4, 1.6)),
        Palette.BrassShadow,
        chamber,
        {
            material = Enum.Material.Metal,
            canCollide = false,
        }
    )
    local glass = Build.part(
        "VV_Cave_LanternGlass",
        Vector3.new(0.7, 0.9, 0.7),
        CFrame.new(postBase + Vector3.new(0, 5.8, 1.6)),
        Color3.fromHex("#FFC27A"),
        chamber,
        { material = Enum.Material.Neon, canCollide = false, castShadow = false }
    )
    light(glass, Color3.fromHex("#FFC27A"), 20, 1.5)

    -- Deposits: energy crystals are the Caverns' speciality, with copper; richer seams from level 4.
    local nodes = Build.folder("ResourceNodes", chamber)
    local function at(offset: Vector2): Vector3
        return quarry + Vector3.new(offset.X, FLOOR_Y, offset.Y)
    end
    for i, offset in
        {
            Vector2.new(145, -20),
            Vector2.new(170, 0),
            Vector2.new(205, -10),
            Vector2.new(230, 10),
            Vector2.new(185, 40),
        }
    do
        hooks.node(
            `VV_Cave_CrystalDeposit_{i}`,
            "CrystalDeposit",
            Vector3.new(5, 5, 5),
            at(offset),
            Palette.CoreTeal,
            nodes
        )
    end
    for i, offset in { Vector2.new(160, 25), Vector2.new(215, -45), Vector2.new(240, 40) } do
        hooks.node(`VV_Cave_CopperVein_{i}`, "CopperVein", Vector3.new(5, 4, 5), at(offset), Palette.Copper, nodes)
    end
    for i, offset in { Vector2.new(150, -60), Vector2.new(240, -55) } do
        hooks.node(
            `VV_Cave_RichCrystalDeposit_{i}`,
            "RichCrystalDeposit",
            Vector3.new(8, 7, 8),
            at(offset),
            Palette.CoreTeal,
            nodes
        )
    end
    for _, node in nodes:GetChildren() do
        local nodeType = node:GetAttribute("NodeType")
        if node:IsA("BasePart") and (nodeType == "CrystalDeposit" or nodeType == "RichCrystalDeposit") then
            light(node, Palette.CoreTeal, 14, 1.2)
            CollectionService:AddTag(node, "HeartPulse")
        end
    end
    hooks.node(
        "VV_Cave_RichCopperVein_1",
        "RichCopperVein",
        Vector3.new(8, 6, 8),
        at(Vector2.new(200, -62)),
        Palette.Copper,
        nodes
    )

    -- Scavengers nest down here too.
    for i, offset in { Vector2.new(165, -25), Vector2.new(210, 0), Vector2.new(190, 25), Vector2.new(225, -48) } do
        hooks.enemySpawn(`VV_EnemySpawn_CaveScavenger_{i}`, "Scavenger", at(offset), chamber)
    end
end

-- A small, low chamber behind the north wall, lit by one great crystal: the place of a later discovery.
local function buildHiddenChamber(quarry: Vector3, parent: Instance)
    local hidden = Build.folder("HiddenChamber", parent)
    local min, max = HIDDEN_MIN, HIDDEN_MAX
    local dark = Palette.CaveDark
    box(
        "VV_Cave_Hidden_Floor",
        quarry,
        Vector3.new(min.X, FLOOR_Y - 2, min.Y),
        Vector3.new(max.X, FLOOR_Y, max.Y),
        dark,
        hidden
    )
    box(
        "VV_Cave_Hidden_Ceiling",
        quarry,
        Vector3.new(min.X - 2, HIDDEN_CEILING_Y, min.Y - 2),
        Vector3.new(max.X + 2, HIDDEN_CEILING_Y + 2, max.Y),
        dark,
        hidden
    )
    box(
        "VV_Cave_Hidden_Wall_W",
        quarry,
        Vector3.new(min.X - 2, FLOOR_Y - 2, min.Y - 2),
        Vector3.new(min.X, HIDDEN_CEILING_Y, max.Y),
        dark,
        hidden
    )
    box(
        "VV_Cave_Hidden_Wall_E",
        quarry,
        Vector3.new(max.X, FLOOR_Y - 2, min.Y - 2),
        Vector3.new(max.X + 2, HIDDEN_CEILING_Y, max.Y),
        dark,
        hidden
    )
    box(
        "VV_Cave_Hidden_Wall_N",
        quarry,
        Vector3.new(min.X, FLOOR_Y - 2, min.Y - 2),
        Vector3.new(max.X, HIDDEN_CEILING_Y, min.Y),
        dark,
        hidden
    )
    local top = Caverns.hiddenChamberCentre(quarry)
    local plinth = Build.part(
        "VV_Cave_Hidden_Plinth",
        Vector3.new(6, 2, 6),
        CFrame.new(top - Vector3.new(0, 1, 0)),
        Palette.StoneMid,
        hidden,
        { material = Enum.Material.Slate }
    )
    light(plinth, Palette.CoreTeal, 26, 2.5)
    CollectionService:AddTag(plinth, "HeartPulse")
end

-- The floor centre of the hidden chamber, on top of its plinth.
function Caverns.hiddenChamberCentre(quarry: Vector3): Vector3
    return quarry + Vector3.new((HIDDEN_MIN.X + HIDDEN_MAX.X) / 2, FLOOR_Y + 2, (HIDDEN_MIN.Y + HIDDEN_MAX.Y) / 2 - 3)
end

-- Builds the shaft, the descent, the chamber and the hidden chamber under `world`.
function Caverns.build(quarry: Vector3, world: Instance, hooks: Hooks): Folder
    local folder = Build.folder("LuminousCaverns", world)
    buildShaftTop(quarry, folder)
    buildDescent(quarry, folder)
    buildChamber(quarry, folder, hooks)
    buildHiddenChamber(quarry, folder)
    return folder
end

return Caverns
