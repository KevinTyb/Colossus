--!strict

--[[
    Small finds in the open meadows between the places, so a walk off the trail always
    turns something up: a half-buried colossus hand, a ring of standing stones, a line
    of broken conduit pylons (the old energy network, running out past the Quarry),
    fallen columns, boulder clusters and wildflower patches.

    With the second Valley art kit (ServerStorage.Art.ValleyKit2) they use its meshes;
    teal "_Glow" pieces become dim Neon (dormant ancient energy). Without the kit, plain
    parts stand in for the big pieces and the small dressing is left out. A fixed seed
    keeps the layout the same on every server.
]]

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local MeadowFinds = {}

MeadowFinds.KitName = "ValleyKit2"
-- Angular rocks and the Grove crystal shrine (ServerStorage.Art.StoneKit).
MeadowFinds.StoneKitName = "StoneKit"

-- A circle the scattered flowers and boulders stay out of (places, trails' ends).
export type Area = { centre: Vector3, radius: number }

local function ground(position: Vector3, turn: number): CFrame
    return CFrame.new(position.X, 0, position.Z) * CFrame.Angles(0, turn, 0)
end

-- Places a kit prop and its glow piece; returns false if the kit doesn't have it.
local function place(propName: string, frame: CFrame, scale: number, parent: Instance): boolean
    local solid = Kit.place(MeadowFinds.KitName, propName, propName, frame, Vector3.one * scale, parent)
    if solid == nil then
        return false
    end
    -- The glow shares the prop's origin; a hair bigger so its faces never lie in the
    -- solid's faces (that flickers).
    local glow =
        Kit.place(MeadowFinds.KitName, `{propName}_Glow`, `{propName}_Glow`, frame, Vector3.one * scale * 1.01, parent)
    if glow ~= nil then
        glow.Material = Enum.Material.Neon
        glow.Color = Palette.TealDeep
        glow.CastShadow = false
        glow.CanCollide = false
    end
    return true
end

-- An angular boulder cluster from the stone kit. The old round clusters are retired, so
-- without the kit there is nothing here.
local function boulders(frame: CFrame, scale: number, parent: Instance)
    local propName = if (math.floor(frame.X) + math.floor(frame.Z)) % 2 == 0
        then "VV_Valley_BoulderCluster_B"
        else "VV_Valley_BoulderCluster_C"
    Kit.place(MeadowFinds.StoneKitName, propName, propName, frame, Vector3.one * scale, parent)
end

local function stone(name: string, size: Vector3, frame: CFrame, parent: Instance): Part
    return Build.part(name, size, frame, Palette.StoneMid, parent, { material = Enum.Material.Slate })
end

-- A giant stone hand sunk in the turf, fingers curled, with boulders and flowers round it.
local function colossusHand(position: Vector3, turn: number, parent: Instance)
    local frame = ground(position, turn)
    if not place("VV_Valley_ColossusHand_A", frame, 1.6, parent) then
        stone("VV_Valley_HandPalm", Vector3.new(10, 4, 8), frame * CFrame.new(0, 1.5, 0), parent)
        for i = 0, 3 do
            stone(
                "VV_Valley_HandFinger",
                Vector3.new(2, 2.2, 7),
                frame * CFrame.new(-3.6 + i * 2.4, 3.2, 6) * CFrame.Angles(math.rad(-25), 0, 0),
                parent
            )
        end
    end
    boulders(frame * CFrame.new(11, 0, -6), 1, parent)
    place("VV_Valley_Wildflowers_A", frame * CFrame.new(-9, 0, 5), 1.2, parent)
end

-- A ring of standing stones with one fallen gap and flowers in the middle.
local function stoneRing(position: Vector3, radius: number, parent: Instance)
    local count = 7
    for i = 0, count - 1 do
        local angle = i / count * math.pi * 2
        local spot = position + Vector3.new(math.sin(angle), 0, math.cos(angle)) * radius
        -- Each stone's front faces the middle.
        local frame = CFrame.lookAt(
            Vector3.new(spot.X, 0, spot.Z),
            Vector3.new(2 * spot.X - position.X, 0, 2 * spot.Z - position.Z)
        )
        local propName = if i == 4 then "VV_Valley_StandingStone_B" else "VV_Valley_StandingStone_A"
        if not place(propName, frame, 1.3, parent) then
            local height = if i == 4 then 3 else 8 + (i % 3)
            stone(
                "VV_Valley_StandingStone",
                Vector3.new(2.4, height, 2.8),
                frame * CFrame.new(0, height / 2, 0),
                parent
            )
        end
    end
    place("VV_Valley_Wildflowers_A", ground(position, 0.7), 1.4, parent)
end

-- A broken conduit pylon (stone base, snapped iron frame, dormant teal core).
local function pylon(position: Vector3, turn: number, parent: Instance)
    local frame = ground(position, turn)
    if place("VV_Valley_ConduitPylon_A", frame, 1.3, parent) then
        return
    end
    stone("VV_Valley_PylonBase", Vector3.new(6, 2, 5), frame * CFrame.new(0, 1, 0), parent)
    Build.part(
        "VV_Valley_PylonFrame",
        Vector3.new(1, 7, 1),
        frame * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.rad(12)),
        Palette.Ink,
        parent,
        { material = Enum.Material.Metal }
    )
    Build.part(
        "VV_Valley_PylonCore",
        Vector3.new(1.2, 1.2, 1.2),
        frame * CFrame.new(0, 3, 0),
        Palette.TealDeep,
        parent,
        { material = Enum.Material.Neon, canCollide = false, shape = Enum.PartType.Ball }
    )
end

local function fallenColumn(position: Vector3, turn: number, parent: Instance)
    local frame = ground(position, turn)
    if place("VV_Valley_FallenColumn_A", frame, 1.2, parent) then
        return
    end
    for i = 0, 2 do
        Build.part(
            "VV_Valley_ColumnDrum",
            Vector3.new(6, 3.4, 3.4),
            frame * CFrame.new(-7 + i * 7, 1.5, 0),
            Palette.StoneLight,
            parent,
            { material = Enum.Material.Marble, shape = Enum.PartType.Cylinder }
        )
    end
end

local function inside(areas: { Area }, position: Vector3): boolean
    for _, area in areas do
        local flat = Vector3.new(position.X - area.centre.X, 0, position.Z - area.centre.Z)
        if flat.Magnitude < area.radius then
            return true
        end
    end
    return false
end

--[[
    Places the finds. `keepOut` are circles the scattered boulders and flowers avoid
    (each place's own ground, the trails' corridors).
]]
function MeadowFinds.build(keepOut: { Area }, parent: Instance)
    local folder = Build.folder("MeadowFinds", parent)
    local rng = Random.new(6131)

    -- West meadow, between the Grove and the Archive.
    colossusHand(Vector3.new(-282, 0, -40), math.rad(35), folder)
    pylon(Vector3.new(-300, 0, -185), math.rad(-20), folder)
    pylon(Vector3.new(-122, 0, -170), math.rad(70), folder)
    -- Between the Basin and the observatory bluff.
    fallenColumn(Vector3.new(-60, 0, -205), math.rad(25), folder)
    -- East, between the Basin road and the Ruins.
    stoneRing(Vector3.new(340, 0, -112), 13, folder)
    fallenColumn(Vector3.new(420, 0, -262), math.rad(-50), folder)
    -- Behind the Quarry: the conduit line running north-east from it.
    pylon(Vector3.new(330, 0, -30), math.rad(40), folder)
    pylon(Vector3.new(398, 0, -70), math.rad(40), folder)
    pylon(Vector3.new(462, 0, -112), math.rad(48), folder)
    fallenColumn(Vector3.new(452, 0, 352), math.rad(80), folder)
    -- South, behind the Camp and the Grove.
    fallenColumn(Vector3.new(-125, 0, 372), math.rad(-15), folder)
    colossusHand(Vector3.new(250, 0, 385), math.rad(190), folder)

    -- Boulder clusters and wildflower patches scattered over the open meadows.
    if not Kit.has(MeadowFinds.KitName, "VV_Valley_Wildflowers_A") then
        return
    end
    local scatter = Build.folder("Scatter", folder)
    local function spread(propName: string, count: number, minScale: number, maxScale: number, isBoulder: boolean?)
        local placed, tries = 0, 0
        while placed < count and tries < count * 12 do
            tries += 1
            local spot = Vector3.new(rng:NextNumber(-320, 480), 0, rng:NextNumber(-350, 390))
            if not inside(keepOut, spot) then
                local frame = ground(spot, rng:NextNumber(0, math.pi * 2))
                local scale = rng:NextNumber(minScale, maxScale)
                if isBoulder then
                    boulders(frame, scale, scatter)
                else
                    place(propName, frame, scale, scatter)
                end
                placed += 1
            end
        end
    end
    spread("VV_Valley_Wildflowers_A", 46, 0.9, 1.6)
    spread("BoulderCluster", 16, 0.8, 1.4, true)
end

return MeadowFinds
