--!strict

--[[
    The Temple of the Restorers (M4), assembled from ServerStorage.Art.TempleKit. It
    replaces the Sealed Archive at the same place.

    The layout is Blender's placement list (studs, Roblox axes, relative to the
    stylobate's ground centre, front -Z). Every piece rests on a floor or the ground.
    Inside, front to back: the porch and its bronze doors (open at level 7, per
    player), the front hall with the three power nodes and the study, the great hall,
    and the seated Restorer giant whose throne holds the Warden's Vault door (open at
    level 8, per player). The Gate Lion's arena is the Undercroft below
    (World/UndercroftBuild), reached by a stair house in the great hall's east aisle.

    Pieces players walk on or inside need CollisionFidelity PreciseConvexDecomposition
    on the template in ServerStorage (the playtest doc has a command-bar line for it).
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local DiscoveryProps = require(script.Parent.DiscoveryProps)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local UndercroftBuild = require(script.Parent.UndercroftBuild)

local KIT = "TempleKit"

type Placement = { name: string, piece: string, at: Vector3, yaw: number, glow: boolean }

-- Each line: the copy's name, the kit piece, its ground point and turn; `glow` places
-- the piece's _Glow twin at the same spot.
local LAYOUT: { Placement } = {
    { name = "Stylobate", piece = "VV_Temple_Stylobate", at = Vector3.new(0, 0, 0), yaw = 0, glow = false },
    { name = "Column_01", piece = "VV_Temple_ColumnMossy", at = Vector3.new(33, 4.5, -71), yaw = 90, glow = false },
    { name = "Column_02", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, 71), yaw = 0, glow = false },
    { name = "Column_03", piece = "VV_Temple_Column", at = Vector3.new(19.8, 4.5, -71), yaw = 0, glow = false },
    { name = "Column_04", piece = "VV_Temple_Column", at = Vector3.new(19.8, 4.5, 71), yaw = 0, glow = false },
    { name = "Column_05", piece = "VV_Temple_Column", at = Vector3.new(6.6, 4.5, -71), yaw = 0, glow = false },
    { name = "Column_06", piece = "VV_Temple_Column", at = Vector3.new(6.6, 4.5, 71), yaw = 0, glow = false },
    { name = "Column_07", piece = "VV_Temple_Column", at = Vector3.new(-6.6, 4.5, -71), yaw = 0, glow = false },
    { name = "Column_08", piece = "VV_Temple_Column", at = Vector3.new(-6.6, 4.5, 71), yaw = 0, glow = false },
    { name = "Column_09", piece = "VV_Temple_Column", at = Vector3.new(-19.8, 4.5, -71), yaw = 0, glow = false },
    { name = "Column_10", piece = "VV_Temple_ColumnMossy", at = Vector3.new(-19.8, 4.5, 71), yaw = 180, glow = false },
    { name = "Column_11", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, -71), yaw = 0, glow = false },
    { name = "Column_12", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, 71), yaw = 0, glow = false },
    { name = "Column_13", piece = "VV_Temple_ColumnMossy", at = Vector3.new(33, 4.5, -59.167), yaw = 90, glow = false },
    { name = "Column_14", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, -59.167), yaw = 0, glow = false },
    { name = "Column_15", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, -47.333), yaw = 0, glow = false },
    { name = "Column_16", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, -47.333), yaw = 0, glow = false },
    { name = "Column_17", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, -35.5), yaw = 0, glow = false },
    { name = "Column_18", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, -35.5), yaw = 0, glow = false },
    { name = "Column_19", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, -23.667), yaw = 0, glow = false },
    { name = "Column_20", piece = "VV_Temple_ColumnMossy", at = Vector3.new(-33, 4.5, -23.667), yaw = 0, glow = false },
    { name = "Column_21", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, -11.833), yaw = 0, glow = false },
    { name = "Column_22", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, -11.833), yaw = 0, glow = false },
    { name = "Column_23", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, 0), yaw = 0, glow = false },
    { name = "Column_24", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, 0), yaw = 0, glow = false },
    { name = "Column_25", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, 11.833), yaw = 0, glow = false },
    { name = "Column_26", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, 11.833), yaw = 0, glow = false },
    { name = "Column_27", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, 23.667), yaw = 0, glow = false },
    { name = "Column_28", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, 23.667), yaw = 0, glow = false },
    { name = "Column_29", piece = "VV_Temple_ColumnMossy", at = Vector3.new(33, 4.5, 35.5), yaw = 90, glow = false },
    { name = "Column_30", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, 35.5), yaw = 0, glow = false },
    { name = "Column_31", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, 47.333), yaw = 0, glow = false },
    { name = "Column_32", piece = "VV_Temple_Column", at = Vector3.new(-33, 4.5, 47.333), yaw = 0, glow = false },
    { name = "Column_33", piece = "VV_Temple_Column", at = Vector3.new(33, 4.5, 59.167), yaw = 0, glow = false },
    {
        name = "Column_34",
        piece = "VV_Temple_ColumnBroken",
        at = Vector3.new(-33, 4.5, 59.167),
        yaw = 180,
        glow = false,
    },
    { name = "Drum_1", piece = "VV_Temple_ColumnDrum", at = Vector3.new(-44, 0, 58), yaw = 70, glow = false },
    { name = "Drum_2", piece = "VV_Temple_ColumnDrum", at = Vector3.new(-44.5, 0, 66.5), yaw = 15, glow = false },
    { name = "Drum_3", piece = "VV_Temple_ColumnDrum", at = Vector3.new(-30.5, 4.5, 66), yaw = 100, glow = false },
    {
        name = "Entablature_East",
        piece = "VV_Temple_EntablatureLong",
        at = Vector3.new(-33, 34.5, 0),
        yaw = 0,
        glow = true,
    },
    {
        name = "Entablature_West",
        piece = "VV_Temple_EntablatureLong",
        at = Vector3.new(33, 34.5, 0),
        yaw = 180,
        glow = true,
    },
    {
        name = "Entablature_Front",
        piece = "VV_Temple_EntablatureShort",
        at = Vector3.new(0, 34.5, -71),
        yaw = 0,
        glow = true,
    },
    {
        name = "Entablature_Back",
        piece = "VV_Temple_EntablatureShort",
        at = Vector3.new(0, 34.5, 71),
        yaw = 180,
        glow = true,
    },
    {
        name = "Pediment_Front",
        piece = "VV_Temple_Pediment_Front",
        at = Vector3.new(0, 41.5, -71),
        yaw = 0,
        glow = true,
    },
    {
        name = "Pediment_Back",
        piece = "VV_Temple_Pediment_Back",
        at = Vector3.new(0, 41.5, 71),
        yaw = 180,
        glow = true,
    },
    { name = "Roof", piece = "VV_Temple_Roof", at = Vector3.new(0, 41.5, 0), yaw = 0, glow = false },
    { name = "CellaWalls", piece = "VV_Temple_CellaWalls", at = Vector3.new(0, 4.5, 0), yaw = 0, glow = true },
    { name = "WingWalls", piece = "VV_Temple_WingWalls", at = Vector3.new(0, 4.5, -45), yaw = 0, glow = true },
    { name = "StudyWalls", piece = "VV_Temple_StudyWalls", at = Vector3.new(-16, 4.5, -53), yaw = 0, glow = false },
    { name = "InnerColonnade", piece = "VV_Temple_InnerColonnade", at = Vector3.new(0, 4.5, 0), yaw = 0, glow = true },
    { name = "BronzeDoor_L", piece = "VV_Temple_BronzeDoorL", at = Vector3.new(3.5, 4.5, -61), yaw = 0, glow = true },
    { name = "BronzeDoor_R", piece = "VV_Temple_BronzeDoorR", at = Vector3.new(-3.5, 4.5, -61), yaw = 0, glow = true },
    { name = "Pier_1", piece = "VV_Temple_Pier", at = Vector3.new(12, 4.5, -18), yaw = 0, glow = true },
    { name = "Pier_2", piece = "VV_Temple_Pier", at = Vector3.new(-12, 4.5, -18), yaw = 0, glow = true },
    { name = "Pier_3", piece = "VV_Temple_Pier", at = Vector3.new(12, 4.5, 12), yaw = 0, glow = true },
    { name = "Pier_4", piece = "VV_Temple_Pier", at = Vector3.new(-12, 4.5, 12), yaw = 0, glow = true },
    { name = "Statue", piece = "VV_Temple_Statue", at = Vector3.new(0, 4.5, 51), yaw = 0, glow = true },
    { name = "VaultDoor", piece = "VV_Temple_VaultDoor", at = Vector3.new(0, 4.5, 44.6), yaw = 0, glow = true },
    { name = "VaultChains", piece = "VV_Temple_VaultChains", at = Vector3.new(0, 4.5, 44.6), yaw = 0, glow = true },
    { name = "Brazier_1", piece = "VV_Temple_Brazier", at = Vector3.new(19, 4.5, -36), yaw = 0, glow = true },
    { name = "Brazier_2", piece = "VV_Temple_Brazier", at = Vector3.new(-19, 4.5, -36), yaw = 0, glow = true },
    { name = "Brazier_3", piece = "VV_Temple_Brazier", at = Vector3.new(19, 4.5, -4), yaw = 0, glow = true },
    { name = "Brazier_4", piece = "VV_Temple_Brazier", at = Vector3.new(-19, 4.5, -4), yaw = 0, glow = true },
    { name = "Brazier_5", piece = "VV_Temple_Brazier", at = Vector3.new(19, 4.5, 28), yaw = 0, glow = true },
    { name = "Brazier_6", piece = "VV_Temple_Brazier", at = Vector3.new(-19, 4.5, 28), yaw = 0, glow = true },
    { name = "NodePlinth_1", piece = "VV_Temple_NodePlinth", at = Vector3.new(18, 4.5, -53), yaw = 0, glow = true },
    { name = "NodePlinth_2", piece = "VV_Temple_NodePlinth", at = Vector3.new(11, 4.5, -53), yaw = 0, glow = true },
    { name = "NodePlinth_3", piece = "VV_Temple_NodePlinth", at = Vector3.new(4, 4.5, -53), yaw = 0, glow = true },
    { name = "Shelf_1", piece = "VV_Temple_Shelf", at = Vector3.new(23.2, 4.5, -56), yaw = 90, glow = false },
    { name = "Shelf_2", piece = "VV_Temple_Shelf", at = Vector3.new(23.2, 4.5, -49.5), yaw = 90, glow = false },
    { name = "Shelf_3", piece = "VV_Temple_Shelf", at = Vector3.new(17, 4.5, -59.3), yaw = 0, glow = false },
    { name = "Shelf_4", piece = "VV_Temple_Shelf", at = Vector3.new(17, 4.5, -46.7), yaw = 180, glow = false },
    { name = "HallFloor", piece = "VV_Temple_HallFloor", at = Vector3.new(0, 4.5, 8), yaw = 0, glow = false },
    { name = "Banner_E1", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, -35), yaw = 270, glow = false },
    { name = "Banner_W1", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, -35), yaw = 90, glow = false },
    { name = "Banner_E2", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, -25), yaw = 270, glow = false },
    { name = "Banner_W2", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, -25), yaw = 90, glow = false },
    { name = "Banner_E3", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, -15), yaw = 270, glow = false },
    { name = "Banner_W3", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, -15), yaw = 90, glow = false },
    { name = "Banner_E4", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, -5), yaw = 270, glow = false },
    { name = "Banner_W4", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, -5), yaw = 90, glow = false },
    { name = "Banner_E5", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, 5), yaw = 270, glow = false },
    { name = "Banner_W5", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, 5), yaw = 90, glow = false },
    { name = "Banner_E6", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, 15), yaw = 270, glow = false },
    { name = "Banner_W6", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, 15), yaw = 90, glow = false },
    { name = "Banner_E7", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, 25), yaw = 270, glow = false },
    { name = "Banner_W7", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, 25), yaw = 90, glow = false },
    { name = "Banner_E8", piece = "VV_Temple_Banner", at = Vector3.new(-24, 4.5, 35), yaw = 270, glow = false },
    { name = "Banner_W8", piece = "VV_Temple_Banner", at = Vector3.new(24, 4.5, 35), yaw = 90, glow = false },
    { name = "NicheStatue_1", piece = "VV_Temple_NicheStatue", at = Vector3.new(19, 4.56, 60), yaw = 0, glow = true },
    { name = "NicheStatue_2", piece = "VV_Temple_NicheStatue", at = Vector3.new(-19, 4.56, 60), yaw = 0, glow = true },
    {
        name = "NicheStatue_3",
        piece = "VV_Temple_NicheStatue",
        at = Vector3.new(16, 4.56, -44),
        yaw = 180,
        glow = true,
    },
    {
        name = "NicheStatue_4",
        piece = "VV_Temple_NicheStatue",
        at = Vector3.new(-16, 4.56, -44),
        yaw = 180,
        glow = true,
    },
    { name = "Lectern_1", piece = "VV_Temple_Lectern", at = Vector3.new(14, 4.5, -48.5), yaw = 200, glow = false },
    { name = "Lectern_2", piece = "VV_Temple_Lectern", at = Vector3.new(7, 4.5, -57.5), yaw = 160, glow = false },
}

local FLAME = Color3.fromHex("#FF9A3C")
local WARM = Color3.fromHex("#FFC27A")
local PAPER = Color3.fromHex("#E9DDC0")

-- Which node each plinth is (Shared/World/Archive).
local NODE_IDS: { [string]: string } = { NodePlinth_1 = "West", NodePlinth_2 = "North", NodePlinth_3 = "East" }

local TempleBuild = {}

TempleBuild.KitName = KIT
-- Where the front stair's foot is, along the temple's front (-Z), from its origin.
TempleBuild.StairFootZ = -84

function TempleBuild.available(): boolean
    return Kit.has(KIT, "VV_Temple_Stylobate") and Kit.has(KIT, "VV_Temple_CellaWalls")
end

local function addLight(part: BasePart, color: Color3, range: number, brightness: number, enabled: boolean?)
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = range
    lamp.Brightness = brightness
    lamp.Shadows = false
    lamp.Enabled = enabled ~= false
    lamp.Parent = part
end

-- The look and job of a glow twin, by the piece it belongs to.
local function dressGlow(glow: BasePart, entry: Placement)
    glow.CanCollide = false
    glow.CanQuery = false
    glow.CanTouch = false
    glow.CastShadow = false
    glow.Material = Enum.Material.Neon
    local piece = entry.piece
    if piece == "VV_Temple_VaultDoor" or piece == "VV_Temple_VaultChains" then
        glow.Color = Palette.CorruptMagenta
        CollectionService:AddTag(glow, "CorruptGlow")
        if piece == "VV_Temple_VaultDoor" then
            addLight(glow, Palette.CorruptMagenta, 22, 1.4)
        end
    elseif piece == "VV_Temple_Brazier" then
        glow.Color = FLAME
        addLight(glow, FLAME, 28, 1.6)
    elseif piece == "VV_Temple_NodePlinth" then
        -- A dead socket until this player feeds it a conduit (ArchiveController).
        glow.Color = Palette.CaveMid
        glow.Material = Enum.Material.Glass
        glow.CanQuery = true
        glow:SetAttribute("NodeId", NODE_IDS[entry.name])
        addLight(glow, Palette.CoreTeal, 16, 1.6, false)
        CollectionService:AddTag(glow, "ArchiveNode")
    else
        glow.Color = Palette.CoreTeal
        if piece == "VV_Temple_Statue" then
            addLight(glow, Palette.CoreTeal, 30, 1.2)
        elseif piece == "VV_Temple_InnerColonnade" then
            -- Soft fill for the great hall, from the colonnade's middle.
            addLight(glow, WARM, 60, 0.5)
        elseif piece == "VV_Temple_WingWalls" then
            addLight(glow, WARM, 34, 0.7)
        end
    end
end

-- Per-player doors: the client opens them by level (TempleController).
local function tagDoor(part: BasePart, entry: Placement, origin: CFrame)
    if entry.piece == "VV_Temple_BronzeDoorL" or entry.piece == "VV_Temple_BronzeDoorR" then
        local left = entry.piece == "VV_Temple_BronzeDoorL"
        -- Each leaf turns on its outer edge and swings inwards (+Z).
        part:SetAttribute("Hinge", (origin * CFrame.new(if left then 7 else -7, 0, -61)).Position)
        part:SetAttribute("Swing", if left then 1 else -1)
        CollectionService:AddTag(part, "TempleDoor")
    elseif entry.piece == "VV_Temple_VaultDoor" then
        CollectionService:AddTag(part, "TempleVaultDoor")
    elseif entry.piece == "VV_Temple_VaultChains" then
        CollectionService:AddTag(part, "TempleVaultChains")
    end
end

local function place(entry: Placement, origin: CFrame, folder: Instance)
    local ground = origin * CFrame.new(entry.at) * CFrame.Angles(0, math.rad(entry.yaw), 0)
    local part = Kit.place(KIT, entry.piece, entry.name, ground, nil, folder)
    if part ~= nil then
        if entry.piece == "VV_Temple_Banner" then
            part.CanCollide = false
            part.CanQuery = false
        end
        tagDoor(part, entry, origin)
    end
    if entry.glow then
        local glow = Kit.place(KIT, entry.piece .. "_Glow", entry.name .. "_Glow", ground, nil, folder)
        if glow ~= nil then
            dressGlow(glow, entry)
            tagDoor(glow, entry, origin)
        end
    end
end

-- The study's door (sinks once the three nodes are powered), and what the study keeps.
local function buildStudy(origin: CFrame, folder: Instance)
    local function at(x: number, z: number, yaw: number?): CFrame
        return origin * CFrame.new(x, 4.5, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
    end
    -- The doorway in the study wall: 4 wide by 8 tall, in the wall at X -9 to -8.
    local door = Build.part(
        "VV_Temple_StudyDoor",
        Vector3.new(0.7, 8, 4),
        at(-8.5, -52.5) * CFrame.new(0, 4, 0),
        Palette.StoneShadow,
        folder,
        { material = Enum.Material.Slate }
    )
    CollectionService:AddTag(door, "ArchiveStudyDoor")
    for i, height in { 2.6, 1.8, 2.6 } do
        local line = Build.part(
            "VV_Temple_StudyDoor_Script",
            Vector3.new(0.1, height, 0.3),
            door.CFrame * CFrame.new(0.4, 0, -1.4 + i * 0.7),
            Palette.TealDeep,
            folder,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        CollectionService:AddTag(line, "ArchiveStudyDoor")
    end

    -- The Control Blueprint on a stone lectern, the key on a brass pedestal.
    local lectern = at(-20, -55.5, 90)
    Build.part(
        "VV_Temple_Study_Lectern",
        Vector3.new(2, 3.6, 1.6),
        lectern * CFrame.new(0, 1.8, 0),
        Palette.StoneMid,
        folder,
        {
            material = Enum.Material.Slate,
        }
    )
    local blueprint = Build.part(
        "VV_Temple_ControlBlueprint",
        Vector3.new(2.4, 0.2, 1.8),
        lectern * CFrame.new(0, 3.75, 0) * CFrame.Angles(math.rad(-20), 0, 0),
        Palette.TealPale,
        folder,
        { material = Enum.Material.Neon, castShadow = false }
    )
    addLight(blueprint, Palette.CoreTeal, 8, 0.8)
    local pedestal = at(-20, -49.5)
    Build.part(
        "VV_Temple_Study_Pedestal",
        Vector3.new(1.8, 3.4, 1.8),
        pedestal * CFrame.new(0, 1.7, 0),
        Palette.BrassShadow,
        folder,
        {
            material = Enum.Material.Metal,
        }
    )
    local key = Build.part(
        "VV_Temple_AccessKey",
        Vector3.new(0.5, 1.8, 0.3),
        pedestal * CFrame.new(0, 4.3, 0) * CFrame.Angles(0, 0, math.rad(20)),
        Palette.Brass,
        folder,
        { material = Enum.Material.Metal }
    )
    addLight(key, WARM, 6, 0.6)
    for part, item in { [blueprint] = "ControlBlueprint", [key] = "AncientAccessKey" } do
        part:SetAttribute("QuestItemId", item)
        part:SetAttribute("NeedsArchiveStudy", true)
        CollectionService:AddTag(part, "QuestItemPickup")
    end
    DiscoveryProps.place("ArchiveMemoryCrystal", at(-14, -57.5, 30), folder)
    for i = 1, 3 do
        Build.part(
            "VV_Temple_Study_Paper",
            Vector3.new(1.4, 0.05, 1.8),
            at(-15 - i, -51 + i * 0.6, i * 41) * CFrame.new(0, 0.03, 0),
            PAPER,
            folder,
            { canCollide = false }
        )
    end
end

--[[
    Builds the temple into `parent`, its stylobate's ground centre at `origin` (front
    along -Z, towards the Basin). Returns its folder.
]]
function TempleBuild.build(origin: CFrame, parent: Instance): Folder
    local folder = Build.folder("TempleOfTheRestorers", parent)
    local undercroft = UndercroftBuild.available()
    for _, entry in LAYOUT do
        if not (undercroft and UndercroftBuild.Replaces[entry.name]) then
            place(entry, origin, folder)
        end
    end
    if undercroft then
        UndercroftBuild.build(origin, folder)
    end
    buildStudy(origin, folder)
    -- The Civilisation Mural on the back wall of the chamber behind the Vault door.
    DiscoveryProps.place("CivilisationMural", origin * CFrame.new(0, 4.5, 56.2) * CFrame.Angles(0, math.pi, 0), folder)
    return folder
end

return TempleBuild
