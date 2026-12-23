--!strict

--[[
    The Undercroft (M4): the Gate Lion's arena, a pillared hall under the Temple of the
    Restorers, assembled from ServerStorage.Art.UndercroftKit. Kevin chose it (21 Dec
    2026) so the fight is not in the hall you walk in through.

    The kit is built in TempleKit's frame (the stylobate's ground centre, front -Z), so
    every placement here is relative to the temple's origin. Way down: a roofed stair
    house in the great hall's east aisle, its bronze door (open per player once they
    have the Control Blueprint, TempleController), a stair with a landing halfway, and
    the arena gate (a portcullis) at the foot. The room is 72 x 62 studs, floor at
    Y -30, under the temple's front half (the statue end stays free for the Warden).

    The kit swaps two TempleKit pieces for its own (the stylobate and the hall floor,
    both cut for the stair shaft) and needs the east pier and three banners gone; see
    `Replaces`. Pieces players walk on or inside need CollisionFidelity
    PreciseConvexDecomposition on the template (command-bar line in docs/M4-Playtest.md).
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local KIT = "UndercroftKit"

local FLAME = Color3.fromHex("#FF9A3C")

type Placement = { name: string, piece: string, at: Vector3, yaw: number, glow: boolean }

local function entry(
    name: string,
    piece: string,
    x: number,
    y: number,
    z: number,
    yaw: number,
    glow: boolean
): Placement
    return { name = name, piece = "VV_Undercroft_" .. piece, at = Vector3.new(x, y, z), yaw = yaw, glow = glow }
end

-- Blender's placement list (studs, Roblox axes, temple frame); `glow` also places the
-- piece's _Glow twin at the same spot.
local LAYOUT: { Placement } = {
    entry("Stylobate", "Stylobate", 0, 0, 0, 0, false),
    entry("HallFloor", "HallFloor", 0, 4.5, 8, 0, false),
    entry("StairHouse", "StairHouse", 17.975, 4.5, 14.2, 0, true),
    entry("SideDoor", "SideDoor", 17.65, 4.5, 2.5, 0, true),
    entry("Stair", "Stair", 0, 0, 0, 0, true),
    entry("Room", "Room", 0, 0, 0, 0, true),
    entry("Vault", "Vault", 0, 0, 0, 0, true),
    entry("Gate", "Gate", 0, -30, -4.5, 0, false),
    entry("Pier_1", "Pier", 19, -30, -56, 0, true),
    entry("Pier_2", "Pier", -19, -30, -56, 0, true),
    entry("Pier_3", "Pier", 19, -30, -37, 0, true),
    entry("Pier_4", "PierBroken", -19, -30, -37, 0, true),
    entry("Pier_5", "PierBroken", 19, -30, -18, 90, true),
    entry("Pier_6", "Pier", -19, -30, -18, 0, true),
    entry("PierFallen_1", "PierFallen", -27.5, -30, -29.5, 62, true),
    entry("PierFallen_2", "PierFallen", 26.5, -30, -11.5, 170, true),
    entry("Dais", "Dais", 0, -30, -62.6, 0, true),
    entry("Chains", "Chains", 0, -30, -51.5, 0, false),
    entry("WallBrazier_1", "WallBrazier", 36, -30, -46.5, 90, true),
    entry("WallBrazier_2", "WallBrazier", 36, -30, -27.5, 90, true),
    entry("WallBrazier_3", "WallBrazier", -36, -30, -46.5, 270, true),
    entry("WallBrazier_4", "WallBrazier", -36, -30, -27.5, 270, true),
    entry("WallBrazier_5", "WallBrazier", 16, -30, -68, 180, true),
    entry("WallBrazier_6", "WallBrazier", -16, -30, -68, 180, true),
    entry("WallBrazier_7", "WallBrazier", 12, -30, -6, 0, true),
    entry("WallBrazier_8", "WallBrazier", -12, -30, -6, 0, true),
    entry("Relief_1", "Relief", 36, -30, -56, 90, true),
    entry("Relief_2", "Relief", 36, -30, -37, 90, true),
    entry("Relief_3", "Relief", 36, -30, -18, 90, true),
    entry("Relief_4", "Relief", -36, -30, -56, 270, true),
    entry("Relief_5", "Relief", -36, -30, -37, 270, true),
    entry("Relief_6", "Relief", -36, -30, -18, 270, true),
    entry("ReliefGreat", "ReliefGreat", 0, -30, -68, 180, true),
    entry("WeaponRack_1", "WeaponRack", 36, -30, -46.5, 90, false),
    entry("WeaponRack_2", "WeaponRack", -36, -30, -27.5, 270, false),
    entry("WeaponRack_3", "WeaponRack", 20, -30, -6, 0, false),
}

-- Pieces that lie on the floor and are only looked at.
local DECOR: { [string]: boolean } = { VV_Undercroft_Cracks = true, VV_Undercroft_Chains = true }

local UndercroftBuild = {}

UndercroftBuild.KitName = KIT

-- TempleKit placements (by name) the Undercroft takes the place of: its own stylobate
-- and hall floor are cut for the stair, the stair house stands where the east pier
-- was, and it covers the east wall's banners behind it.
UndercroftBuild.Replaces = table.freeze({
    Stylobate = true,
    HallFloor = true,
    Pier_3 = true,
    Banner_W5 = true,
    Banner_W6 = true,
    Banner_W7 = true,
})

-- The room's floor height and centre, and the stylobate's footprint (temple frame).
UndercroftBuild.FloorY = -30
UndercroftBuild.RoomCentre = Vector3.new(0, -30, -37)
UndercroftBuild.Footprint = { halfX = 39, minZ = -82, maxZ = 78 }
-- Where the ground layer (Y -4..0) must go, in the temple frame: over the room's
-- vaults and over the stair. Both stay well inside the stylobate, so no ground is
-- taken away round its edge (Kevin saw the void there on 23 Dec).
UndercroftBuild.TerrainClear = table.freeze({
    { minX = -33, maxX = 33, minZ = -66, maxZ = -8 },
    { minX = -7, maxX = 24, minZ = 3, maxZ = 34 },
})
-- How far the gate lifts into the wall above it to open.
UndercroftBuild.GateLift = 12

function UndercroftBuild.available(): boolean
    return Kit.has(KIT, "VV_Undercroft_Room") and Kit.has(KIT, "VV_Undercroft_Stylobate")
end

local function addLight(part: BasePart, color: Color3, range: number, brightness: number)
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = range
    lamp.Brightness = brightness
    lamp.Shadows = false
    lamp.Parent = part
end

local function dressGlow(glow: BasePart, piece: string)
    glow.CanCollide = false
    glow.CanQuery = false
    glow.CanTouch = false
    glow.CastShadow = false
    glow.Material = Enum.Material.Neon
    if piece == "VV_Undercroft_SideDoor" or piece == "VV_Undercroft_Cracks" then
        glow.Color = Palette.CorruptMagenta
        CollectionService:AddTag(glow, "CorruptGlow")
        addLight(glow, Palette.CorruptMagenta, if piece == "VV_Undercroft_Cracks" then 30 else 14, 1.2)
    elseif piece == "VV_Undercroft_WallBrazier" then
        glow.Color = FLAME
        addLight(glow, FLAME, 30, 1.6)
    else
        glow.Color = Palette.CoreTeal
        if piece == "VV_Undercroft_Dais" then
            addLight(glow, Palette.CoreTeal, 20, 1.4)
        elseif piece == "VV_Undercroft_Stair" then
            addLight(glow, Palette.CoreTeal, 24, 0.8)
        end
    end
end

local function tag(part: BasePart, piece: string)
    if piece == "VV_Undercroft_SideDoor" then
        CollectionService:AddTag(part, "UndercroftSideDoor")
    end
end

local function place(item: Placement, origin: CFrame, folder: Instance)
    local ground = origin * CFrame.new(item.at) * CFrame.Angles(0, math.rad(item.yaw), 0)
    if item.piece == "VV_Undercroft_Gate" then
        -- Open (lifted into the wall) until a fight closes it behind the players.
        ground += Vector3.new(0, UndercroftBuild.GateLift, 0)
    end
    local part = Kit.place(KIT, item.piece, item.name, ground, nil, folder)
    if part ~= nil then
        if DECOR[item.piece] then
            part.CanCollide = false
            part.CanQuery = false
        end
        if item.piece == "VV_Undercroft_Gate" then
            CollectionService:AddTag(part, "UndercroftGate")
            part:SetAttribute("Lift", UndercroftBuild.GateLift)
        end
        tag(part, item.piece)
    end
    if item.glow then
        local glow = Kit.place(KIT, item.piece .. "_Glow", item.name .. "_Glow", ground, nil, folder)
        if glow ~= nil then
            dressGlow(glow, item.piece)
            tag(glow, item.piece)
        end
    end
end

-- Invisible marks for the fight: where the Gate Lion kneels (facing the gate) and
-- where the Guardian Core rests on the altar.
local function placeMarks(origin: CFrame, folder: Instance)
    local kneel = Build.part(
        "GateLionSpot",
        Vector3.new(2, 1, 2),
        origin * CFrame.new(0, -29.5, -52),
        Palette.StoneMid,
        folder,
        { canCollide = false, castShadow = false }
    )
    kneel.Transparency = 1
    kneel.CanQuery = false
    CollectionService:AddTag(kneel, "GateLionSpot")
    local socket = Build.part(
        "GuardianCoreSocket",
        Vector3.new(1, 1, 1),
        origin * CFrame.new(0, -22.15, -65.3),
        Palette.CoreTeal,
        folder,
        { canCollide = false, castShadow = false }
    )
    socket.Transparency = 1
    socket.CanQuery = false
    CollectionService:AddTag(socket, "GuardianCoreSocket")
end

-- Builds the Undercroft into `parent`, in the temple's frame `origin`.
function UndercroftBuild.build(origin: CFrame, parent: Instance): Folder
    local folder = Build.folder("Undercroft", parent)
    for _, item in LAYOUT do
        place(item, origin, folder)
    end
    placeMarks(origin, folder)
    return folder
end

return UndercroftBuild
