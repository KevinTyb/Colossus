--!strict

--[[
    Dresses the Sentinel Ruins with the Ruins art kit (ServerStorage.Art.RuinsKit), when
    the place has it: a broken ring of stone walls with pillars and an arch, fallen
    columns, rubble and cracked floor, magenta corruption growing over it, fallen
    Sentinels to salvage, and a stone altar for the Guardian's Original Directive.

    Every kit prop's origin is its bottom centre with its front along +Z. Corruption
    pieces come with a "_Glow" piece around the same origin, which turns into magenta
    Neon tagged "CorruptGlow" (the clients make it flicker). A fixed seed keeps the
    layout the same on every server. Positions are offsets from the Ruins centre.
]]

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local RuinsKit = {}

RuinsKit.Name = "RuinsKit"

-- The ring of walls around the Ruins, and its gaps.
local RING_RADIUS = 60
local RING_SEGMENTS = 14

-- True if the place has the kit (its walls are the part that matters most).
function RuinsKit.isImported(): boolean
    return Kit.has(RuinsKit.Name, "VV_Ruins_Wall_16x16_A")
end

local function place(propName: string, ground: CFrame, scale: number?, parent: Instance): BasePart?
    return Kit.place(RuinsKit.Name, propName, propName, ground, Vector3.one * (scale or 1), parent)
end

-- A ground frame at `position` with its front (+Z) turned towards `target`.
local function facing(position: Vector3, target: Vector3): CFrame
    -- lookAt aims -Z, so aim away from the target to turn +Z towards it.
    local away = position + (position - Vector3.new(target.X, position.Y, target.Z))
    return CFrame.lookAt(position, away)
end

-- A corruption piece: dark crust, and its glow as flickering magenta Neon.
local function corruption(propName: string, ground: CFrame, scale: number, parent: Instance)
    local solid = place(propName, ground, scale, parent)
    if solid == nil then
        return
    end
    local glow = Kit.place(RuinsKit.Name, `{propName}_Glow`, `{propName}_Glow`, ground, Vector3.one * scale, parent)
    if glow ~= nil then
        glow.Material = Enum.Material.Neon
        glow.Color = Palette.CorruptMagenta
        -- Crystals are solid; the flat veins on the ground are not.
        glow.CanCollide = string.find(propName, "Crystals", 1, true) ~= nil
        glow.CastShadow = false
        local light = Instance.new("PointLight")
        light.Color = Palette.CorruptMagenta
        light.Range = 10 * scale
        light.Brightness = 0.8
        light.Shadows = false
        light.Parent = glow
        CollectionService:AddTag(glow, "CorruptGlow")
    end
end

local function buildRing(centre: Vector3, parent: Instance, rng: Random)
    local folder = Instance.new("Folder")
    folder.Name = "Walls"
    folder.Parent = parent
    -- What stands at each place round the ring: mostly broken walls, a few pillars, an
    -- arch facing the road in from the Basin, and gaps to walk through.
    local pattern = { "A", "B", "Gap", "C", "B", "Pillar", "A", "C", "Gap", "B", "Arch", "C", "A", "Pillar" }
    for i = 1, RING_SEGMENTS do
        local angle = (i / RING_SEGMENTS) * math.pi * 2
        local position = centre + Vector3.new(math.sin(angle), 0, math.cos(angle)) * RING_RADIUS
        local ground = facing(position, centre) * CFrame.Angles(0, rng:NextNumber(-0.06, 0.06), 0)
        local kind = pattern[i]
        if kind == "Gap" then
            place("VV_Ruins_Rubble_M_A", ground, rng:NextNumber(0.9, 1.3), folder)
        elseif kind == "Pillar" then
            place("VV_Ruins_Pillar_14_A", ground, rng:NextNumber(0.9, 1.1), folder)
            place("VV_Ruins_Rubble_S_A", ground * CFrame.new(3, 0, 3), 1, folder)
        elseif kind == "Arch" then
            place("VV_Ruins_Arch_12x14_A", ground, 1.2, folder)
        else
            place(`VV_Ruins_Wall_16x16_{kind}`, ground, rng:NextNumber(0.95, 1.05), folder)
        end
    end
    -- Two corner fragments where the ring is most complete.
    for _, angle in { 0.9, 4.1 } do
        local position = centre + Vector3.new(math.sin(angle), 0, math.cos(angle)) * (RING_RADIUS + 6)
        place("VV_Ruins_WallCorner_8x8_A", facing(position, centre), 1, folder)
    end
end

local function buildDressing(centre: Vector3, keepClear: { Vector3 }, parent: Instance, rng: Random)
    local folder = Instance.new("Folder")
    folder.Name = "Dressing"
    folder.Parent = parent
    local function clear(offset: Vector3, distance: number): boolean
        for _, spot in keepClear do
            if (spot - offset).Magnitude < distance then
                return false
            end
        end
        return true
    end
    local function scatter(propName: string, count: number, minRadius: number, maxRadius: number, scale: number)
        local placed, tries = 0, 0
        while placed < count and tries < count * 10 do
            tries += 1
            local angle = rng:NextNumber(0, math.pi * 2)
            local offset = Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(minRadius, maxRadius)
            if clear(offset, 9) then
                local ground = CFrame.new(centre + offset) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
                place(propName, ground, scale * rng:NextNumber(0.85, 1.2), folder)
                placed += 1
            end
        end
    end
    -- Standing and fallen columns inside the ring, like the remains of a hall.
    for _, offset in { Vector3.new(-28, 0, -20), Vector3.new(-28, 0, 14), Vector3.new(22, 0, -32) } do
        if clear(offset, 8) then
            local ground = CFrame.new(centre + offset) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
            place("VV_Ruins_Pillar_14_A", ground, rng:NextNumber(0.85, 1.15), folder)
        end
    end
    scatter("VV_Ruins_PillarFallen_12_A", 3, 15, 48, 1)
    scatter("VV_Ruins_FloorSlab_Cracked_8_A", 6, 8, 50, 1)
    scatter("VV_Ruins_TileScatter_A", 8, 5, 55, 1)
    scatter("VV_Ruins_Rubble_M_A", 6, 20, 56, 1)
    scatter("VV_Ruins_Rubble_S_A", 12, 5, 58, 1)

    -- Corruption: crystal growths spreading from the middle, thickest near the Sentinels,
    -- and veins creeping across the floor.
    local corrupt = Instance.new("Folder")
    corrupt.Name = "Corruption"
    corrupt.Parent = parent
    for _, spec in
        {
            { at = Vector3.new(-14, 0, -24), size = "L" },
            { at = Vector3.new(30, 0, 30), size = "L" },
            { at = Vector3.new(-40, 0, 8), size = "M" },
            { at = Vector3.new(14, 0, 8), size = "M" },
            { at = Vector3.new(-6, 0, 42), size = "M" },
            { at = Vector3.new(44, 0, -22), size = "M" },
            { at = Vector3.new(-48, 0, -34), size = "L" },
        }
    do
        local ground = CFrame.new(centre + spec.at) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
        corruption(`VV_Ruins_CorruptCrystals_{spec.size}_A`, ground, rng:NextNumber(0.9, 1.3), corrupt)
    end
    for _ = 1, 9 do
        local angle = rng:NextNumber(0, math.pi * 2)
        local offset = Vector3.new(math.sin(angle), 0, math.cos(angle)) * rng:NextNumber(10, 52)
        local ground = CFrame.new(centre + offset + Vector3.new(0, 0.3, 0))
            * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
        corruption("VV_Ruins_CorruptVein_8_A", ground, rng:NextNumber(0.9, 1.5), corrupt)
    end
end

--[[
    Dresses the Ruins centred at `centre` (ground level, the floor's top at +0.35).
    `keepClear` are offsets kept free of scatter (salvage, spawns, the altar). Returns
    false, doing nothing, if the kit isn't imported.
]]
function RuinsKit.dress(centre: Vector3, keepClear: { Vector3 }, parent: Instance): boolean
    if not RuinsKit.isImported() then
        return false
    end
    local folder = Instance.new("Folder")
    folder.Name = "RuinsArt"
    folder.Parent = parent
    local rng = Random.new(4409)
    local floor = centre + Vector3.new(0, 0.35, 0)
    buildRing(floor, folder, rng)
    buildDressing(floor, keepClear, folder, rng)
    return true
end

--[[
    A salvage node from the kit: a fallen Sentinel hulk or a pile of machine parts
    (`hulk` picks which). Returns nil if the kit has no such prop.
]]
function RuinsKit.salvage(name: string, position: Vector3, turn: number, hulk: boolean, parent: Instance): BasePart?
    local propName = if hulk then "VV_Ruins_SentinelHulk_A" else "VV_Ruins_SalvagePile_A"
    local ground = CFrame.new(position + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, turn, 0)
    return Kit.place(RuinsKit.Name, propName, name, ground, Vector3.one * (if hulk then 1 else 1.3), parent)
end

-- The altar the Directive tablet stands on. Returns how high its top is, or nil if the
-- kit has no altar (the tablet then stands on the floor).
function RuinsKit.altar(ground: CFrame, parent: Instance): number?
    local altar = Kit.place(RuinsKit.Name, "VV_Ruins_Plinth_A", "VV_Ruins_Plinth_A", ground, nil, parent)
    if altar == nil then
        return nil
    end
    return 4
end

return RuinsKit
