--!strict

--[[
    Dresses Ironwood Quarry with the Quarry art kit (ServerStorage.Art.QuarryKit), when the
    place has it: rock cliffs along every terrace, boulders, ironwood trees on the rim, the
    mine workings (rails and a cart, scaffolds, a winch crane, a tool shed, crates and ore)
    and loose pebbles and dry grass on the pit floor.

    Kit props are found by name prefix (VV_Quarry_Cliff_16x8_ finds the _A and _B variants),
    so a missing prop is simply skipped and the greybox stays as it is. A fixed seed keeps
    the layout the same on every server. Positions are offsets from the Quarry centre.
]]

local Kit = require(script.Parent.Kit)

local QuarryKit = {}

QuarryKit.Name = "QuarryKit"
-- The Grove kit's pines, broadleaf trees and bushes are mixed in with the ironwoods.
local GROVE_KIT = "GroveKit"

-- The pit floor is a 200-stud square with its top 0.35 studs up; outside it is valley grass.
local FLOOR_HALF = 100
local FLOOR_TOP = 0.35
-- Rail tops, where the cart's wheels sit.
local RAIL_TOP = 0.4

-- Resource node prop prefixes. Rich veins use the large veins.
local NODE_PREFIXES: { [string]: string } = {
    IronVein = "VV_Quarry_IronVein_M_",
    CopperVein = "VV_Quarry_CopperVein_M_",
    ScrapPile = "VV_Quarry_ScrapPile_M_",
    RichIronVein = "VV_Quarry_IronVein_L_",
    RichCopperVein = "VV_Quarry_CopperVein_L_",
}

-- The kit prop for a Quarry resource node, or nil to use the Grove props or the greybox.
function QuarryKit.nodeProp(nodeType: string): string?
    local prefix = NODE_PREFIXES[nodeType]
    return if prefix ~= nil then Kit.first(QuarryKit.Name, prefix) else nil
end

-- True if the place has the kit (its cliffs are the part that matters most).
function QuarryKit.isImported(): boolean
    return Kit.first(QuarryKit.Name, "VV_Quarry_Cliff_") ~= nil
end

local function groundY(offset: Vector3): number
    return if math.abs(offset.X) <= FLOOR_HALF and math.abs(offset.Z) <= FLOOR_HALF then FLOOR_TOP else 0
end

local function anyOf(names: { string }, rng: Random): string?
    return if #names > 0 then names[rng:NextInteger(1, #names)] else nil
end

--[[
    Places a prop with its front (+Z) turned to `facing` (a flat direction), or with a
    random turn when `facing` is nil. Returns the part, or nil if the kit has no such prop.
]]
local function put(
    propName: string?,
    centre: Vector3,
    offset: Vector3,
    facing: Vector3?,
    scale: Vector3?,
    parent: Instance,
    rng: Random
): BasePart?
    if propName == nil then
        return nil
    end
    local position = centre + Vector3.new(offset.X, offset.Y + groundY(offset), offset.Z)
    local ground: CFrame
    if facing ~= nil then
        -- lookAt aims -Z, so aim it away from `facing` to turn the prop's +Z towards it.
        ground = CFrame.lookAt(position, position - facing)
    else
        ground = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
    end
    return Kit.place(QuarryKit.Name, propName, propName, ground, scale, parent)
end

-- Loose props you walk through: no collisions, and strikes and the camera ignore them.
local function looseProp(part: BasePart?)
    if part ~= nil then
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
    end
end

--[[
    One row of cliffs along a terrace face, from `from` to `to`, fronts facing `inward`.
    Each cliff is sunk about 40% of its depth into the terrace so the rock face stands just
    proud of it. Variants, a slight turn and a little extra height break up the repeats.
]]
local function cliffRow(
    prefix: string,
    scale: number,
    from: Vector3,
    to: Vector3,
    inward: Vector3,
    centre: Vector3,
    parent: Instance,
    rng: Random
)
    local names = Kit.findAll(QuarryKit.Name, prefix)
    if #names == 0 then
        return
    end
    local size = (Kit.size(QuarryKit.Name, names[1]) :: Vector3) * scale
    local span = to - from
    local count = math.max(1, math.ceil(span.Magnitude / (size.X * 0.95)))
    local stretch = span.Magnitude / count / size.X
    for i = 0, count - 1 do
        local point = from + span * ((i + 0.5) / count) + inward * (size.Z * 0.1)
        local position = centre + point
        local ground = CFrame.lookAt(position, position - inward) * CFrame.Angles(0, rng:NextNumber(-0.05, 0.05), 0)
        local partScale = Vector3.new(math.max(stretch, 1) * 1.04, rng:NextNumber(1, 1.12), 1) * scale
        local name = names[rng:NextInteger(1, #names)]
        Kit.place(QuarryKit.Name, name, name, ground, partScale, parent)
    end
end

--[[
    Rock faces for the stepped terraces the greybox builds: three steps, 8, 16 and 24
    studs high, on the north, east and south sides. Step s of a side has its inner face
    110 x (1 + 0.11 s) - (24 + 12 s) / 2 studs from the centre (98, 104.1 and 110.2).
]]
local function buildCliffs(centre: Vector3, parent: Instance, rng: Random)
    local cliffs = Instance.new("Folder")
    cliffs.Name = "Cliffs"
    cliffs.Parent = parent
    -- The 16-stud-tall cliff, scaled up to stand 24 studs for the top step.
    local rows: { { prefix: string, scale: number } } = {
        { prefix = "VV_Quarry_Cliff_16x8_", scale = 1 },
        { prefix = "VV_Quarry_Cliff_16x16_", scale = 1 },
        { prefix = "VV_Quarry_Cliff_16x16_", scale = 1.45 },
    }
    for step = 0, 2 do
        local face = 110 * (1 + 0.11 * step) - (24 + 12 * step) / 2
        local row = rows[step + 1]
        -- North: the whole width up to the east terrace.
        cliffRow(
            row.prefix,
            row.scale,
            Vector3.new(-110, 0, -face),
            Vector3.new(face, 0, -face),
            Vector3.zAxis,
            centre,
            cliffs,
            rng
        )
        -- East: from the north terrace to the terrace's south end.
        cliffRow(
            row.prefix,
            row.scale,
            Vector3.new(face, 0, -face),
            Vector3.new(face, 0, 110),
            -Vector3.xAxis,
            centre,
            cliffs,
            rng
        )
        -- South: the short terrace, 120 studs wide.
        cliffRow(
            row.prefix,
            row.scale,
            Vector3.new(-60, 0, face),
            Vector3.new(60, 0, face),
            -Vector3.zAxis,
            centre,
            cliffs,
            rng
        )
    end
end

local function buildBoulders(centre: Vector3, parent: Instance, rng: Random)
    local folder = Instance.new("Folder")
    folder.Name = "Boulders"
    folder.Parent = parent
    local large = Kit.findAll(QuarryKit.Name, "VV_Quarry_Boulder_L_")
    local medium = Kit.findAll(QuarryKit.Name, "VV_Quarry_Boulder_M_")
    local small = Kit.findAll(QuarryKit.Name, "VV_Quarry_Boulder_S_")
    -- Big ones capping the raw ends of the terraces.
    for _, offset in { Vector3.new(-113, 0, -101), Vector3.new(-64, 0, 104), Vector3.new(64, 0, 104) } do
        put(anyOf(large, rng), centre, offset, nil, Vector3.one * rng:NextNumber(1.2, 1.4), folder, rng)
    end
    -- A few on the pit floor, clear of the deposits and spawns.
    for _, offset in
        { Vector3.new(35, 0, -5), Vector3.new(-15, 0, -30), Vector3.new(-20, 0, 20), Vector3.new(30, 0, 55) }
    do
        put(anyOf(large, rng), centre, offset, nil, Vector3.one * rng:NextNumber(0.7, 0.9), folder, rng)
    end
    -- Rockfall at the foot of the cliffs.
    for _, offset in
        {
            Vector3.new(-18, 0, -90),
            Vector3.new(25, 0, -90),
            Vector3.new(89, 0, -62),
            Vector3.new(89, 0, 38),
            Vector3.new(88, 0, 80),
            Vector3.new(-25, 0, 90),
            Vector3.new(30, 0, 90),
        }
    do
        put(anyOf(medium, rng), centre, offset, nil, Vector3.one * rng:NextNumber(0.9, 1.2), folder, rng)
        local nudge = Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))
        put(anyOf(small, rng), centre, offset * 0.94 + nudge, nil, Vector3.one * rng:NextNumber(0.8, 1.3), folder, rng)
    end
end

-- The ground height at a point (the terrace tops, the grassy slopes outside, the valley),
-- found by a ray from above, ignoring the trees already placed.
local function groundAt(position: Vector3, ignore: Instance): Vector3
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { ignore }
    local hit = workspace:Raycast(Vector3.new(position.X, 80, position.Z), Vector3.new(0, -120, 0), params)
    return if hit ~= nil then hit.Position else position
end

--[[
    Trees on the Quarry rim and the slopes outside it, in loose clumps with gaps rather
    than an even row: mostly ironwoods, mixed with pines, broadleaf and the odd dead tree
    from the Grove kit, each a different size with a slight lean, and bushes at their feet.
]]
local function buildTrees(centre: Vector3, parent: Instance)
    local ironwoods = Kit.findAll(QuarryKit.Name, "VV_Quarry_Ironwood_")
    if #ironwoods == 0 then
        return
    end
    local rng = Random.new(2207)
    local folder = Instance.new("Folder")
    folder.Name = "Trees"
    folder.Parent = parent
    type Species = { kit: string, name: string, weight: number, min: number, max: number }
    local species: { Species } = {}
    for _, name in ironwoods do
        table.insert(species, { kit = QuarryKit.Name, name = name, weight = 6 / #ironwoods, min = 0.75, max = 1.3 })
    end
    -- The dead ironwood snag, if the kit has it (QuarryVariety art).
    for _, name in Kit.findAll(QuarryKit.Name, "VV_Quarry_IronwoodDead_") do
        table.insert(species, { kit = QuarryKit.Name, name = name, weight = 1, min = 0.8, max = 1.2 })
    end
    for _, extra in
        {
            { name = "VV_Prop_Tree_Pine", weight = 1.6, min = 0.7, max = 1.1 },
            { name = "VV_Prop_Tree_A", weight = 0.8, min = 0.6, max = 0.9 },
            { name = "VV_Prop_Tree_C", weight = 0.8, min = 0.6, max = 0.9 },
            { name = "VV_Prop_Tree_Dead", weight = 0.5, min = 0.7, max = 1 },
        }
    do
        if Kit.has(GROVE_KIT, extra.name) then
            table.insert(
                species,
                { kit = GROVE_KIT, name = extra.name, weight = extra.weight, min = extra.min, max = extra.max }
            )
        end
    end
    local totalWeight = 0
    for _, kind in species do
        totalWeight += kind.weight
    end
    local function pickSpecies(): Species
        local roll = rng:NextNumber(0, totalWeight)
        for _, kind in species do
            roll -= kind.weight
            if roll <= 0 then
                return kind
            end
        end
        return species[1]
    end
    local bush = if Kit.has(GROVE_KIT, "VV_Prop_Bush_A") then "VV_Prop_Bush_A" else nil
    -- Saplings and stumps go between the clumps.
    local fillers: { string } = Kit.findAll(QuarryKit.Name, "VV_Quarry_IronwoodSapling_")
    for _, name in Kit.findAll(QuarryKit.Name, "VV_Quarry_IronwoodStump_") do
        table.insert(fillers, name)
    end

    local function plant(offset: Vector3)
        local kind = pickSpecies()
        local ground = groundAt(centre + offset, folder)
        local yaw = rng:NextNumber(0, math.pi * 2)
        -- The leaning ironwood (it leans towards its +Z) leans out over the pit.
        if string.find(kind.name, "_G", 1, true) ~= nil then
            yaw = math.atan2(-offset.X, -offset.Z)
        end
        local lean = CFrame.Angles(0, yaw, 0)
            * CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08))
        local size = rng:NextNumber(kind.min, kind.max)
        Kit.place(
            kind.kit,
            kind.name,
            kind.name,
            CFrame.new(ground - Vector3.new(0, 0.4, 0)) * lean,
            Vector3.one * size,
            folder
        )
        if bush ~= nil and rng:NextNumber() < 0.45 then
            local angle = rng:NextNumber(0, math.pi * 2)
            local beside = centre + offset + Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(3, 6)
            local bushGround = CFrame.new(groundAt(beside, folder)) * CFrame.Angles(0, angle, 0)
            Kit.place(GROVE_KIT, bush, bush, bushGround, Vector3.one * rng:NextNumber(0.7, 1.2), folder)
        end
    end

    -- Clumps along each rim: a centre point and how many trees around it. The gaps
    -- between clumps are left bare on purpose.
    type Clump = { at: Vector3, count: number, spread: number }
    local clumps: { Clump } = {
        -- North rim, then down its outer slope.
        { at = Vector3.new(-92, 0, -132), count = 2, spread = 7 },
        { at = Vector3.new(-48, 0, -138), count = 3, spread = 9 },
        { at = Vector3.new(6, 0, -128), count = 1, spread = 0 },
        { at = Vector3.new(44, 0, -140), count = 4, spread = 11 },
        { at = Vector3.new(96, 0, -130), count = 2, spread = 6 },
        { at = Vector3.new(-30, 0, -176), count = 2, spread = 10 },
        { at = Vector3.new(70, 0, -182), count = 3, spread = 12 },
        -- The strip of east terrace before the Caverns rock.
        { at = Vector3.new(124, 0, -70), count = 2, spread = 6 },
        { at = Vector3.new(121, 0, 52), count = 1, spread = 0 },
        -- South rim and its outer slope.
        { at = Vector3.new(-38, 0, 132), count = 2, spread = 7 },
        { at = Vector3.new(30, 0, 128), count = 3, spread = 9 },
        { at = Vector3.new(0, 0, 178), count = 2, spread = 12 },
        -- At the Quarry mouth by the road in from the Camp.
        { at = Vector3.new(-104, 0, -66), count = 1, spread = 0 },
        { at = Vector3.new(-98, 0, 70), count = 2, spread = 8 },
    }
    for index, clump in clumps do
        for i = 1, clump.count do
            local angle = rng:NextNumber(0, math.pi * 2)
            local distance = if i == 1 then rng:NextNumber(0, 2) else rng:NextNumber(clump.spread * 0.5, clump.spread)
            plant(clump.at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance)
        end
        -- A sapling or stump partway to the next clump.
        local nextClump = clumps[index + 1]
        if #fillers > 0 and nextClump ~= nil and (nextClump.at - clump.at).Magnitude < 70 then
            local spot = clump.at:Lerp(nextClump.at, rng:NextNumber(0.35, 0.65))
            local name = fillers[rng:NextInteger(1, #fillers)]
            local ground = CFrame.new(groundAt(centre + spot, folder) - Vector3.new(0, 0.2, 0))
                * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
            Kit.place(QuarryKit.Name, name, name, ground, Vector3.one * rng:NextNumber(0.8, 1.2), folder)
        end
    end
end

-- Set pieces of the old mine, placed by hand clear of the deposits, spawns and the shaft.
local function buildWorkings(centre: Vector3, parent: Instance, rng: Random)
    local folder = Instance.new("Folder")
    folder.Name = "MineWorkings"
    folder.Parent = parent
    local kit = QuarryKit.Name

    -- A rail line along the north cliff from the road, ending in crates and an ore pile.
    local rail = Kit.first(kit, "VV_Quarry_Rail_Straight_")
    if rail ~= nil then
        for i = 0, 7 do
            -- Rails run along X; facing +Z keeps them that way.
            looseProp(put(rail, centre, Vector3.new(-92 + i * 8, 0, -82), Vector3.zAxis, nil, folder, rng))
        end
        -- The cart rolls along its long side (Z), so turn it a quarter to sit on the rails.
        put(
            Kit.first(kit, "VV_Quarry_MineCart_"),
            centre,
            Vector3.new(-60, RAIL_TOP, -82),
            Vector3.xAxis,
            nil,
            folder,
            rng
        )
    end
    local crate = Kit.first(kit, "VV_Quarry_Crate_")
    local orePile = Kit.first(kit, "VV_Quarry_OrePile_")
    put(crate, centre, Vector3.new(-31, 0, -82), Vector3.new(1, 0, 0.2).Unit, nil, folder, rng)
    put(crate, centre, Vector3.new(-31, 2.8, -82.4), Vector3.new(1, 0, -0.3).Unit, nil, folder, rng)
    put(orePile, centre, Vector3.new(-44, 0, -88), Vector3.zAxis, nil, folder, rng)

    -- A scaffold and ladder against the north cliff, with crates at its foot.
    put(Kit.first(kit, "VV_Quarry_Scaffold_"), centre, Vector3.new(5, 0, -91), Vector3.zAxis, nil, folder, rng)
    put(Kit.first(kit, "VV_Quarry_Ladder_"), centre, Vector3.new(7.5, 0, -88.4), Vector3.zAxis, nil, folder, rng)
    put(crate, centre, Vector3.new(-3, 0, -87.5), Vector3.new(0.3, 0, 1).Unit, nil, folder, rng)
    put(crate, centre, Vector3.new(-6.5, 0, -86), Vector3.new(-0.4, 0, 1).Unit, nil, folder, rng)

    -- The winch crane, hook out over an ore pile.
    put(Kit.first(kit, "VV_Quarry_WinchCrane_"), centre, Vector3.new(50, 0, -87), Vector3.zAxis, nil, folder, rng)
    put(orePile, centre, Vector3.new(51, 0, -77.5), Vector3.new(0.2, 0, 1).Unit, nil, folder, rng)

    -- A second scaffold on the east cliff.
    put(Kit.first(kit, "VV_Quarry_Scaffold_"), centre, Vector3.new(91.3, 0, -15), -Vector3.xAxis, nil, folder, rng)

    -- The tool shed by the road in, facing the pit, with crates beside it.
    put(
        Kit.first(kit, "VV_Quarry_ToolShed_"),
        centre,
        Vector3.new(-82, 0, 72),
        Vector3.new(1, 0, -0.6).Unit,
        nil,
        folder,
        rng
    )
    put(crate, centre, Vector3.new(-74, 0, 80), Vector3.new(0.8, 0, -0.2).Unit, nil, folder, rng)
    put(crate, centre, Vector3.new(-75, 0, 63), Vector3.new(1, 0, 0.4).Unit, nil, folder, rng)
end

-- Spots the loose scatter keeps clear of (offset, radius).
local KEEP_CLEAR: { { offset: Vector3, radius: number } } = {
    { offset = Vector3.new(5, 0, -89), radius = 9 }, -- north scaffold
    { offset = Vector3.new(50, 0, -84), radius = 10 }, -- crane
    { offset = Vector3.new(-82, 0, 72), radius = 11 }, -- tool shed
    { offset = Vector3.new(91, 0, -15), radius = 7 }, -- east scaffold
    { offset = Vector3.new(-68, 0, 74), radius = 5 }, -- the Mining Insignia discovery
}

local function isClear(offset: Vector3, deposits: { Vector3 }): boolean
    -- The rail line, and the Caverns shaft with its frame and curbs.
    if offset.Z > -88 and offset.Z < -76 and offset.X > -100 and offset.X < -26 then
        return false
    end
    if offset.Z > -54 and offset.Z < -26 and offset.X > 20 and offset.X < 70 then
        return false
    end
    for _, keep in KEEP_CLEAR do
        if (offset - keep.offset).Magnitude < keep.radius then
            return false
        end
    end
    for _, spot in deposits do
        if (offset - spot).Magnitude < 8 then
            return false
        end
    end
    return true
end

local function buildScatter(centre: Vector3, deposits: { Vector3 }, parent: Instance, rng: Random)
    local folder = Instance.new("Folder")
    folder.Name = "Scatter"
    folder.Parent = parent
    for _, kind in
        {
            { prefix = "VV_Quarry_Pebbles_", count = 26, min = 0.8, max = 1.5 },
            { prefix = "VV_Quarry_DryGrass_", count = 40, min = 0.8, max = 1.6 },
        }
    do
        local names = Kit.findAll(QuarryKit.Name, kind.prefix)
        if #names == 0 then
            continue
        end
        local placed, tries = 0, 0
        while placed < kind.count and tries < kind.count * 6 do
            tries += 1
            local angle = rng:NextNumber(0, math.pi * 2)
            local radius = rng:NextNumber(15, 92)
            local offset = Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
            if isClear(offset, deposits) then
                local scale = Vector3.one * rng:NextNumber(kind.min, kind.max)
                looseProp(put(anyOf(names, rng), centre, offset, nil, scale, folder, rng))
                placed += 1
            end
        end
    end
end

--[[
    Dresses the Quarry centred at `centre` (ground level). `deposits` are the resource
    node offsets, kept clear of scatter. Does nothing if the kit isn't imported.
]]
function QuarryKit.dress(centre: Vector3, deposits: { Vector3 }, parent: Instance)
    if not QuarryKit.isImported() then
        return
    end
    local folder = Instance.new("Folder")
    folder.Name = "QuarryArt"
    folder.Parent = parent
    local rng = Random.new(2203)
    buildCliffs(centre, folder, rng)
    buildBoulders(centre, folder, rng)
    buildTrees(centre, folder)
    buildWorkings(centre, folder, rng)
    buildScatter(centre, deposits, folder, rng)
end

return QuarryKit
