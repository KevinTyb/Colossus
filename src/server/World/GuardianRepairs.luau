--!strict

--[[
    The Guardian's seven systems (M4 step 3): the repair walkway round his feet, a
    repair post for each system, and each system's patch of overgrowth.

    Each system is a Model tagged "ColossusComponent" (ColossusId "Guardian") inside
    the Guardian's model. Its pieces carry "Restored..." attributes, so for a player who
    repaired it the client peels that system's moss away and shows the brass mends
    beneath. The geometry (collision) stays the same for everyone.

    The moss is found by casting rays at the Guardian, so it sits on the real art and on
    the greybox alike. The final art pass (overgrowth split per system) can replace it.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local GuardianBowl = require(script.Parent.GuardianBowl)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local COLOSSUS_ID = "Guardian"
-- The bowl for his daily gift stands on the front deck before his toes (they reach z 18.2 in
-- the art), under his Core.
local BOWL_Z = 20.5

-- The walkway's top, two studs above the Basin's water (surface about y 2), so the
-- whole walkway stands clear of it (Kevin, 24 Dec 2026).
local DECK_TOP = 4
local DECK_THICK = 1
-- The Basin's floor under the water, where the pilings stand.
local FLOOR_Y = -4

-- A patch of moss: aim at `at` (Guardian space: origin between his feet, +Z = front)
-- from the side `normal` points to.
type Patch = { at: Vector3, normal: Vector3, size: number }

-- One system: its post on the walkway (x, z) and its patches.
type SystemSpec = {
    id: string,
    post: Vector3,
    patches: { Patch },
    -- Guardian parts that change look when this system is repaired.
    glows: { string }?,
}

local FRONT = Vector3.new(0, 0, 1)
local BACK = Vector3.new(0, 0, -1)
local LEFT = Vector3.new(-1, 0, 0)
local RIGHT = Vector3.new(1, 0, 0)
local UP = Vector3.new(0, 1, 0)

local function both(x: number, y: number, z: number, normal: Vector3, size: number): { Patch }
    return {
        { at = Vector3.new(-x, y, z), normal = if normal.X ~= 0 then LEFT else normal, size = size },
        { at = Vector3.new(x, y, z), normal = if normal.X ~= 0 then RIGHT else normal, size = size },
    }
end

local function join(...: { Patch }): { Patch }
    local all: { Patch } = {}
    for _, list in { ... } do
        for _, patch in list do
            table.insert(all, patch)
        end
    end
    return all
end

local SYSTEMS: { SystemSpec } = {
    {
        id = "Frame",
        post = Vector3.new(-14, 0, 16),
        patches = join(
            { { at = Vector3.new(0, 52, 0), normal = FRONT, size = 9 } },
            both(11, 72, 0, BACK, 9),
            { { at = Vector3.new(0, 54, 0), normal = BACK, size = 8 } }
        ),
    },
    {
        id = "LegActuators",
        post = Vector3.new(14, 0, 16),
        patches = join(both(11, 12, 0, FRONT, 6), both(11, 28, 0, FRONT, 7), both(11, 40, 0, FRONT, 6)),
    },
    {
        id = "ArmAssemblies",
        post = Vector3.new(-38, 0, 2),
        patches = join(both(28, 46, 0, FRONT, 6), both(28, 66, 0, FRONT, 6), both(26, 86, 0, UP, 7)),
    },
    {
        id = "OpticalSystem",
        post = Vector3.new(-26, 0, 24),
        patches = {
            { at = Vector3.new(0, 99, 0), normal = FRONT, size = 7 },
            { at = Vector3.new(0, 98, 0), normal = UP, size = 8 },
        },
        glows = { "GD_Eyes" },
    },
    {
        id = "EnergyConduits",
        post = Vector3.new(38, 0, 2),
        patches = join(both(10, 82, 0, FRONT, 6), both(9, 64, 0, FRONT, 6)),
        glows = { "GD_Conduits", "GD_ArmR_ForeConduit" },
    },
    {
        id = "ControlSystem",
        post = Vector3.new(26, 0, 24),
        patches = {
            { at = Vector3.new(0, 90, 0), normal = BACK, size = 8 },
            { at = Vector3.new(6, 92, 0), normal = UP, size = 6 },
        },
    },
    {
        id = "Core",
        post = Vector3.new(0, 0, 28),
        patches = { { at = Vector3.new(0, 76, 0), normal = FRONT, size = 6 } },
        glows = { "GD_Core_Heart", "GD_Core_Glass", "VV_Guardian_Core_Dormant" },
    },
}

local GuardianRepairs = {}

-- For props set on the walkway (the First Restorer's Emblem).
GuardianRepairs.DeckTop = DECK_TOP

local function plank(name: string, size: Vector3, cframe: CFrame, tone: number, parent: Instance)
    local colour = Palette.Timber:Lerp(Palette.Soil, tone)
    Build.part(name, size, cframe, colour, parent, { material = Enum.Material.WoodPlanks })
end

-- A deck of planks between two corners (Guardian space, x/z), on pilings.
local function deck(origin: CFrame, from: Vector2, to: Vector2, alongX: boolean, parent: Instance)
    local minX, maxX = math.min(from.X, to.X), math.max(from.X, to.X)
    local minZ, maxZ = math.min(from.Y, to.Y), math.max(from.Y, to.Y)
    local y = DECK_TOP - DECK_THICK / 2
    local width = 4
    local across = if alongX then maxZ - minZ else maxX - minX
    local count = math.max(1, math.floor(across / width + 0.5))
    local step = across / count
    for i = 0, count - 1 do
        local tone = if i % 2 == 0 then 0.08 else 0.22
        if alongX then
            local z = minZ + step * (i + 0.5)
            plank(
                "VV_Walkway_Plank",
                Vector3.new(maxX - minX, DECK_THICK, step - 0.15),
                origin * CFrame.new((minX + maxX) / 2, y, z),
                tone,
                parent
            )
        else
            local x = minX + step * (i + 0.5)
            plank(
                "VV_Walkway_Plank",
                Vector3.new(step - 0.15, DECK_THICK, maxZ - minZ),
                origin * CFrame.new(x, y, (minZ + maxZ) / 2),
                tone,
                parent
            )
        end
    end
    -- Pilings every 12 studs along both long edges, and a low edge beam.
    local length = if alongX then maxX - minX else maxZ - minZ
    local pilings = math.max(1, math.floor(length / 12))
    local pileHeight = DECK_TOP - DECK_THICK - FLOOR_Y
    for i = 0, pilings do
        local t = i / pilings
        for _, edge in { 0, 1 } do
            local x = if alongX then minX + (maxX - minX) * t else (if edge == 0 then minX else maxX)
            local z = if alongX then (if edge == 0 then minZ else maxZ) else minZ + (maxZ - minZ) * t
            Build.part(
                "VV_Walkway_Piling",
                Vector3.new(1.4, pileHeight, 1.4),
                origin * CFrame.new(x, FLOOR_Y + pileHeight / 2, z),
                Palette.Soil,
                parent,
                { material = Enum.Material.Wood }
            )
        end
    end
end

-- The walkway: a pier from the Basin's south rim to a deck in front of his feet,
-- and a side deck by each hand.
--[[
    The way out to him (Kevin, 24 Dec 2026: a small bridge, not a pier that ran into
    the rim): a timber footbridge that arches over the water and the Basin's stone rim
    (radius 100 to 112) and lands on the trail, with rails both sides.
]]
local BRIDGE_FROM = 32
local BRIDGE_TO = 124
local BRIDGE_LAND = 0.4
local BRIDGE_ARCH = 4
local BRIDGE_WIDTH = 8
local BRIDGE_STEP = 3

local function bridgeHeight(z: number): number
    local u = math.clamp((z - BRIDGE_FROM) / (BRIDGE_TO - BRIDGE_FROM), 0, 1)
    return DECK_TOP + (BRIDGE_LAND - DECK_TOP) * u + BRIDGE_ARCH * math.sin(math.pi * u)
end

local function buildBridge(origin: CFrame, parent: Instance)
    local count = math.ceil((BRIDGE_TO - BRIDGE_FROM) / BRIDGE_STEP)
    local step = (BRIDGE_TO - BRIDGE_FROM) / count
    for i = 0, count - 1 do
        local z0 = BRIDGE_FROM + step * i
        local z1 = z0 + step
        local a = Vector3.new(0, bridgeHeight(z0) - DECK_THICK / 2, z0)
        local b = Vector3.new(0, bridgeHeight(z1) - DECK_THICK / 2, z1)
        local length = (b - a).Magnitude
        local frame = origin * CFrame.lookAt((a + b) / 2, b)
        plank(
            "VV_Bridge_Plank",
            Vector3.new(BRIDGE_WIDTH, DECK_THICK, length + 0.1),
            frame,
            if i % 2 == 0 then 0.08 else 0.22,
            parent
        )
    end
    -- Rails: a post every few planks and a beam between post tops, both sides.
    local posts: { number } = {}
    for z = BRIDGE_FROM + 1, BRIDGE_TO - 1, 9 do
        table.insert(posts, z)
    end
    table.insert(posts, BRIDGE_TO - 1)
    for _, side in { -1, 1 } do
        local x = side * (BRIDGE_WIDTH / 2 - 0.3)
        for index, z in posts do
            local top = bridgeHeight(z)
            Build.part(
                "VV_Bridge_Post",
                Vector3.new(0.6, 3.2, 0.6),
                origin * CFrame.new(x, top + 1.6, z),
                Palette.Soil,
                parent,
                { material = Enum.Material.Wood }
            )
            local nextZ = posts[index + 1]
            if nextZ ~= nil then
                local a = Vector3.new(x, top + 3, z)
                local b = Vector3.new(x, bridgeHeight(nextZ) + 3, nextZ)
                Build.part(
                    "VV_Bridge_Rail",
                    Vector3.new(0.45, 0.45, (b - a).Magnitude),
                    origin * CFrame.lookAt((a + b) / 2, b),
                    Palette.BrassShadow,
                    parent,
                    { material = Enum.Material.Metal }
                )
            end
        end
    end
    -- Two stone feet where it meets the deck and the trail.
    for _, z in { BRIDGE_FROM + 1, BRIDGE_TO - 1.5 } do
        Build.part(
            "VV_Bridge_Foot",
            Vector3.new(BRIDGE_WIDTH + 1.2, 2, 3),
            origin * CFrame.new(0, bridgeHeight(z) - DECK_THICK - 1, z),
            Palette.StoneMid,
            parent,
            { material = Enum.Material.Slate }
        )
    end
end

local function buildWalkway(origin: CFrame, parent: Instance)
    local folder = Build.folder("RepairWalkway", parent)
    buildBridge(origin, folder)
    -- The front deck starts at z 12, clear of the shoulder's waterfall.
    deck(origin, Vector2.new(-44, 12), Vector2.new(44, 32), true, folder)
    deck(origin, Vector2.new(-46, -22), Vector2.new(-34, 12), false, folder)
    deck(origin, Vector2.new(34, -22), Vector2.new(46, 12), false, folder)
    -- A brass rail along the front edge, facing the Camp, with a gap for the pier.
    for _, side in { -1, 1 } do
        Build.part(
            "VV_Walkway_Rail",
            Vector3.new(38, 0.5, 0.5),
            origin * CFrame.new(side * 25, DECK_TOP + 3, 31.6),
            Palette.BrassShadow,
            folder,
            { material = Enum.Material.Metal }
        )
        for _, x in { 7, 19, 31, 43 } do
            Build.part(
                "VV_Walkway_RailPost",
                Vector3.new(0.6, 3, 0.6),
                origin * CFrame.new(side * x, DECK_TOP + 1.5, 31.6),
                Palette.Soil,
                folder,
                { material = Enum.Material.Wood }
            )
        end
    end
end

-- Where a patch meets the Guardian: a ray from outside along -normal.
local function surfaceAt(origin: CFrame, patch: Patch, guardian: Model): (Vector3, Vector3)
    local target = origin * patch.at
    local normal = origin:VectorToWorldSpace(patch.normal)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { guardian }
    local start = target + normal * 60
    local hit = workspace:Raycast(start, -normal * 120, params)
    if hit ~= nil then
        return hit.Position, hit.Normal
    end
    return target, normal
end

-- A chunky, angular moss clump with a few hanging vines (no round balls), and the
-- brass mend hidden beneath it until the system is repaired.
local function patchAt(position: Vector3, normal: Vector3, size: number, seed: number, into: Model)
    local rng = Random.new(seed)
    local up = if math.abs(normal.Y) > 0.9 then Vector3.new(0, 0, 1) else Vector3.new(0, 1, 0)
    local frame = CFrame.lookAt(position, position + normal, up)
    for i = 1, 3 do
        local s = size * rng:NextNumber(0.55, 1)
        local offset = CFrame.new(rng:NextNumber(-0.4, 0.4) * size, rng:NextNumber(-0.4, 0.4) * size, -s * 0.18)
        local turn = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, math.pi))
        local clump = Build.part(
            "VV_Guardian_Moss",
            Vector3.new(s, s * 0.8, s * 0.45),
            frame * offset * turn,
            if i == 2 then Palette.LeafDeep else Palette.Moss,
            into,
            { material = Enum.Material.LeafyGrass, canCollide = false, castShadow = false }
        )
        clump.CanQuery = false
        clump.CanTouch = false
        -- The repair scene (client RepairCinematic) throws it off this way.
        clump:SetAttribute("Normal", normal)
        Build.restoredLook(clump, clump.Color, nil, 1)
    end
    -- Vines hang straight down from the clump's lower edge (not from tops).
    for _ = 1, if math.abs(normal.Y) > 0.5 then 0 else 2 do
        local length = size * rng:NextNumber(0.8, 1.6)
        local top = (frame * CFrame.new(rng:NextNumber(-0.4, 0.4) * size, 0, 0)).Position
            - Vector3.new(0, size * 0.25, 0)
        local vine = Build.part(
            "VV_Guardian_Vine",
            Vector3.new(0.5, length, 0.5),
            CFrame.new(top - Vector3.new(0, length / 2, 0)) + normal * 0.3,
            Palette.LeafMid,
            into,
            { material = Enum.Material.Grass, canCollide = false, castShadow = false }
        )
        vine.CanQuery = false
        vine.CanTouch = false
        vine:SetAttribute("Normal", normal)
        Build.restoredLook(vine, vine.Color, nil, 1)
    end
    -- The mend: a riveted brass plate on the surface, shown once repaired.
    local plate = Build.part(
        "VV_Guardian_Mend",
        Vector3.new(size * 0.6, size * 0.45, 0.4),
        frame * CFrame.new(0, 0, -0.1),
        Palette.Brass,
        into,
        { material = Enum.Material.Metal, transparency = 1, canCollide = false, castShadow = false }
    )
    plate.CanQuery = false
    plate.CanTouch = false
    Build.restoredLook(plate, Palette.Brass, Enum.Material.Metal, 0)
end

-- The repair post: a stone foot, a brass column and an angled plate that lights teal
-- once its system is repaired. The plate is the component's PromptPoint.
-- The valve post (RepairPost kit, Kevin's pick on 24 Dec 2026): a stone block with a
-- brass hand wheel that spins as you repair (client RepairCinematic) and a small
-- diamond light above it, dark until repaired. Offsets from the Valve's origin.
local REPAIR_POST_KIT = "RepairPost"
local WHEEL_AT = CFrame.new(0, 1.8, 1.22)
local LIGHT_AT = CFrame.new(0, 3.68, 0.47)

local function valvePost(foot: CFrame, into: Model): BasePart?
    if Kit.place(REPAIR_POST_KIT, "VV_RepairPost_Valve", "VV_RepairPost_Valve", foot, nil, into) == nil then
        return nil
    end
    Kit.place(REPAIR_POST_KIT, "VV_RepairPost_Wheel", "VV_RepairPost_Wheel", foot * WHEEL_AT, nil, into)
    local light = Kit.place(REPAIR_POST_KIT, "VV_RepairPost_Light", "PromptPoint", foot * LIGHT_AT, nil, into)
    if light == nil then
        return nil
    end
    light.Color = Palette.CaveMid
    light.Material = Enum.Material.SmoothPlastic
    light.CanCollide = false
    Build.restoredLook(light, Palette.CoreTeal, Enum.Material.Neon)
    local glow = Instance.new("PointLight")
    glow.Color = Palette.CoreTeal
    glow.Range = 6
    glow.Brightness = 0.8
    glow.Enabled = false
    glow.Parent = light
    light:SetAttribute("LightWhenRestored", true)
    return light
end

local function post(origin: CFrame, at: Vector3, into: Model): BasePart
    local foot = origin * CFrame.new(at.X, DECK_TOP, at.Z)
    local valve = valvePost(foot, into)
    if valve ~= nil then
        return valve
    end
    -- Every post faces the Camp (south, +Z), like the walkway.
    Build.part("VV_RepairPost_Foot", Vector3.new(2.6, 0.8, 2.6), foot * CFrame.new(0, 0.4, 0), Palette.StoneMid, into, {
        material = Enum.Material.Slate,
    })
    Build.part(
        "VV_RepairPost_Column",
        Vector3.new(0.8, 3.4, 0.8),
        foot * CFrame.new(0, 2.5, 0),
        Palette.BrassShadow,
        into,
        {
            material = Enum.Material.Metal,
        }
    )
    local plate = Build.part(
        "PromptPoint",
        Vector3.new(2.2, 0.3, 1.6),
        foot * CFrame.new(0, 4.3, 0.2) * CFrame.Angles(math.rad(30), 0, 0),
        Palette.CaveMid,
        into,
        { material = Enum.Material.SmoothPlastic }
    )
    Build.restoredLook(plate, Palette.CoreTeal, Enum.Material.Neon)
    local light = Instance.new("PointLight")
    light.Color = Palette.CoreTeal
    light.Range = 8
    light.Brightness = 1.2
    light.Enabled = false
    light.Parent = plate
    plate:SetAttribute("LightWhenRestored", true)
    return plate
end

-- Moves the named Guardian parts into the system, with a dim teal look once repaired
-- (the full glow comes with the awakening).
local function adoptGlows(guardian: Model, names: { string }, into: Model)
    for _, name in names do
        local part = guardian:FindFirstChild(name)
        if part ~= nil and part:IsA("BasePart") then
            part.Parent = into
            Build.restoredLook(part, Palette.TealDeep, Enum.Material.SmoothPlastic)
        end
    end
end

-- The moss and mends on his head lift with it when he wakes: they take the head's
-- AwakenedTurnX and AwakenedPivot (set by GuardianMesh or the greybox).
local function turnWithHead(guardian: Model)
    local head: BasePart? = nil
    for _, descendant in guardian:GetDescendants() do
        if descendant:IsA("BasePart") and descendant:GetAttribute("AwakenedTurnX") ~= nil then
            head = descendant
            break
        end
    end
    if head == nil then
        return
    end
    local turn = head:GetAttribute("AwakenedTurnX")
    local pivot = head:GetAttribute("AwakenedPivot")
    if type(turn) ~= "number" or typeof(pivot) ~= "Vector3" then
        return
    end
    for _, descendant in guardian:GetDescendants() do
        if
            descendant:IsA("BasePart")
            and (descendant.Name == "VV_Guardian_Mend" or descendant.Name == "VV_Guardian_Moss")
            and descendant.Position.Y > pivot.Y + 3
        then
            descendant:SetAttribute("AwakenedTurnX", turn)
            descendant:SetAttribute("AwakenedPivot", pivot)
        end
    end
end

--[[
    Builds the walkway into `parent` and the seven systems into `guardian`, which
    stands at `origin` (feet centre, front along +Z). Call it once the Guardian's
    parts are in the workspace, so the moss can find his surface.
]]
function GuardianRepairs.build(guardian: Model, origin: CFrame, parent: Instance)
    guardian:SetAttribute("ColossusId", COLOSSUS_ID)
    buildWalkway(origin, parent)
    for index, system in SYSTEMS do
        local model = Build.model(system.id, guardian)
        model:SetAttribute("ColossusId", COLOSSUS_ID)
        model:SetAttribute("ComponentId", system.id)
        model:SetAttribute("OnePromptAtATime", true)
        for i, patch in system.patches do
            local position, normal = surfaceAt(origin, patch, guardian)
            patchAt(position, normal, patch.size, index * 100 + i, model)
        end
        if system.glows ~= nil then
            adoptGlows(guardian, system.glows, model)
        end
        local plate = post(origin, system.post, model)
        model.PrimaryPart = plate
        -- Tagged last, so the services see a complete system.
        CollectionService:AddTag(model, "ColossusComponent")
        if system.id == "Core" then
            -- Setting the Core wakes him at once. This Awaken prompt only shows for a save
            -- that has every system in but never woke (from before 24 Dec 2026).
            plate:SetAttribute("ColossusId", COLOSSUS_ID)
            CollectionService:AddTag(plate, "ColossusAwaken")
        end
    end
    turnWithHead(guardian)
    GuardianBowl.build(origin * CFrame.new(0, DECK_TOP, BOWL_Z), parent)
end

return GuardianRepairs
