--!strict

--[[
    The Undercroft (M4): the Gate Lion's arena under the Temple of the Restorers,
    assembled from ServerStorage.Art.UndercroftKit2. Kevin chose an arena of its own,
    away from the hall you walk in through (21 Dec 2026), then asked for it twice as big
    with a much higher ceiling (23 Dec).

    The kit is built in the temple's frame (the stylobate's ground centre, front -Z), so
    every placement here is relative to the temple's origin. The descent itself is part
    of TempleKit2 (World/TempleBuild); it ends at this kit's portcullis. The room is
    114 x 99 studs (X -57..57, Z 12..111), floor at Y -50, rib undersides at Y -8,
    under the temple's back half and the ground behind it, with four piers, the Core's
    altar at the far end and the Gate Lion kneeling before it.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local KIT = "UndercroftKit2"
local PREFIX = "VV_Undercroft_"

local FLAME = Color3.fromHex("#FF9A3C")

type Placement = { name: string, piece: string, at: Vector3, yaw: number, glow: boolean }

local function e(name: string, piece: string, x: number, y: number, z: number, yaw: number, glow: boolean): Placement
    return { name = "Undercroft_" .. name, piece = PREFIX .. piece, at = Vector3.new(x, y, z), yaw = yaw, glow = glow }
end

-- Blender's placement list (studs, Roblox axes, temple frame); `glow` also places the
-- piece's _Glow twin at the same spot.
local LAYOUT: { Placement } = {
    e("Floor", "Floor", 0, 0, 0, 0, false),
    e("Walls", "Walls", 0, 0, 0, 0, true),
    e("WindowBars", "WindowBars", 0, 0, 0, 0, false),
    e("Roof", "Roof", 0, 0, 0, 0, false),
    e("Gate", "Gate", 0, -50, 10.5, 0, true),
    e("Pier_1", "Pier", 24, -50, 43, 90, false),
    e("Pier_2", "Pier", -24, -50, 43, 180, false),
    e("Pier_3", "Pier", 24, -50, 80, 270, false),
    e("Pier_4", "Pier", -24, -50, 80, 0, false),
    e("Dais", "Dais", 0, -50, 111, 0, true),
    e("ReliefGreat", "ReliefGreat", 0, -48, 123, 0, true),
    e("Relief_1", "Relief", 57, -50, 34, 90, true),
    e("Relief_2", "ReliefBroken", 57, -50, 50, 90, true),
    e("Relief_3", "Relief", 57, -50, 66, 90, true),
    e("Relief_4", "Relief", 57, -50, 82, 90, true),
    e("Relief_5", "ReliefBroken", -57, -50, 34, 270, true),
    e("Relief_6", "Relief", -57, -50, 50, 270, true),
    e("Relief_7", "ReliefBroken", -57, -50, 66, 270, true),
    e("Relief_8", "Relief", -57, -50, 82, 270, true),
    e("WallBrazier_01", "WallBrazier", 55.8, -45, 26, 90, true),
    e("WallBrazier_02", "WallBrazier", 55.8, -45, 42, 90, true),
    e("WallBrazier_03", "WallBrazier", 55.8, -45, 58, 90, true),
    e("WallBrazier_04", "WallBrazier", 55.8, -45, 74, 90, true),
    e("WallBrazier_05", "WallBrazier", 55.8, -45, 90, 90, true),
    e("WallBrazier_06", "WallBrazier", -55.8, -45, 26, 270, true),
    e("WallBrazier_07", "WallBrazier", -55.8, -45, 42, 270, true),
    e("WallBrazier_08", "WallBrazier", -55.8, -45, 58, 270, true),
    e("WallBrazier_09", "WallBrazier", -55.8, -45, 74, 270, true),
    e("WallBrazier_10", "WallBrazier", -55.8, -45, 90, 270, true),
    e("WallBrazier_11", "WallBrazier", 12, -50, 12, 180, true),
    e("WallBrazier_12", "WallBrazier", -12, -50, 12, 180, true),
    e("WallBrazier_13", "WallBrazier", 20, -50, 111, 0, true),
    e("WallBrazier_14", "WallBrazier", -20, -50, 111, 0, true),
    e("WallBrazier_15", "WallBrazier", 36, -50, 111, 0, true),
    e("WallBrazier_16", "WallBrazier", -36, -50, 111, 0, true),
    e("WallBrazier_17", "WallBrazier", 32, -50, 12, 180, true),
    e("WallBrazier_18", "WallBrazier", -32, -50, 12, 180, true),
    e("WallChains_1", "WallChains", 24, -50, 12, 180, false),
    e("WallChains_2", "WallChains", -22, -50, 12, 180, false),
    e("WallChains_3", "WallChains", 28, -50, 111, 0, false),
    e("WallChains_4", "WallChains", -28, -50, 111, 0, false),
}

-- Only looked at: no collision, no raycast hits.
local NO_COLLIDE: { [string]: boolean } = {
    VV_Undercroft_WallBrazier = true,
    VV_Undercroft_WallChains = true,
}

-- Where a wall brazier's flame burns, from its origin.
local BRAZIER_FLAME = Vector3.new(0, 12.25, -1.9)

local UndercroftBuild = {}

UndercroftBuild.KitName = KIT
UndercroftBuild.FloorY = -50
-- Beside where the Lion kneels, at the foot of the west wall and looking into the hall: the door
-- down to the dungeon (World/DungeonBuild).
UndercroftBuild.DoorDown = CFrame.lookAt(Vector3.new(-57, -50, 100), Vector3.new(0, -50, 100))

-- The arena's floor space (temple frame): inside the walls (X -57..57) and from just
-- past the portcullis (Z 10.5) to the dais (Z 111), up to the ribs.
local ARENA = { X = 110, Z = 96, centreZ = 62, height = 42 }
-- How far the portcullis lifts into the wall above it to open.
UndercroftBuild.GateLift = 14

function UndercroftBuild.available(): boolean
    return Kit.has(KIT, "VV_Undercroft_Floor") and Kit.has(KIT, "VV_Undercroft_Walls")
end

local function addLight(parent: Instance, color: Color3, range: number, brightness: number)
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = range
    lamp.Brightness = brightness
    lamp.Shadows = false
    lamp.Parent = parent
end

local function quiet(part: BasePart)
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
end

local function dressGlow(glow: BasePart, piece: string, ground: CFrame)
    quiet(glow)
    glow.CastShadow = false
    glow.Material = Enum.Material.Neon
    if piece == "VV_Undercroft_Walls" or piece == "VV_Undercroft_Gate" then
        -- The Warden's dark in the walls and on the gate.
        glow.Color = Palette.CorruptMagenta
        CollectionService:AddTag(glow, "CorruptGlow")
    elseif piece == "VV_Undercroft_WallBrazier" then
        glow.Color = FLAME
        local attachment = Instance.new("Attachment")
        attachment.Name = "Flame"
        attachment.Parent = glow
        attachment.WorldCFrame = ground * CFrame.new(BRAZIER_FLAME)
        addLight(attachment, FLAME, 32, 1.5)
    else
        -- The Restorers' light: the reliefs, and the altar's socket and flames.
        glow.Color = Palette.CoreTeal
        if piece == "VV_Undercroft_Dais" then
            addLight(glow, Palette.CoreTeal, 30, 1.4)
        end
    end
end

local function place(item: Placement, origin: CFrame, folder: Instance)
    local ground = origin * CFrame.new(item.at) * CFrame.Angles(0, math.rad(item.yaw), 0)
    local isGate = item.piece == "VV_Undercroft_Gate"
    if isGate then
        -- Open (lifted into the wall) until a fight closes it behind the players.
        ground += Vector3.new(0, UndercroftBuild.GateLift, 0)
    end
    local part = Kit.place(KIT, item.piece, item.name, ground, nil, folder)
    if part ~= nil then
        if NO_COLLIDE[item.piece] then
            quiet(part)
        end
        if isGate then
            CollectionService:AddTag(part, "UndercroftGate")
            part:SetAttribute("Lift", UndercroftBuild.GateLift)
        end
        if item.piece == "VV_Undercroft_Pier" then
            -- The Gate Lion steers round these, and its charge stops at them.
            CollectionService:AddTag(part, "BossObstacle")
        end
    end
    if item.glow then
        local glow = Kit.place(KIT, item.piece .. "_Glow", item.name .. "_Glow", ground, nil, folder)
        if glow ~= nil then
            dressGlow(glow, item.piece, ground)
            if isGate then
                CollectionService:AddTag(glow, "UndercroftGate")
                glow:SetAttribute("Lift", UndercroftBuild.GateLift)
            end
        end
    end
end

-- Invisible marks for the fight: where the Gate Lion kneels (facing the gate, -Z) and
-- where the Guardian Core rests on the altar.
local function placeMarks(origin: CFrame, folder: Instance)
    local kneel = Build.part(
        "GateLionSpot",
        Vector3.new(2, 1, 2),
        origin * CFrame.new(0, -49.5, 101),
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
        origin * CFrame.new(0, -42.5, 120),
        Palette.CoreTeal,
        folder,
        { canCollide = false, castShadow = false }
    )
    socket.Transparency = 1
    socket.CanQuery = false
    CollectionService:AddTag(socket, "GuardianCoreSocket")

    -- The fight's floor space, inside the walls and past the portcullis: a player in it
    -- is in the fight, and can't leave it until the fight ends (BossService).
    local arena = Build.part(
        "GateLionArena",
        Vector3.new(ARENA.X, ARENA.height, ARENA.Z),
        origin * CFrame.new(0, UndercroftBuild.FloorY + ARENA.height / 2, ARENA.centreZ),
        Palette.StoneMid,
        folder,
        { canCollide = false, castShadow = false }
    )
    arena.Transparency = 1
    arena.CanQuery = false
    arena:SetAttribute("Boss", "GateLion")
    CollectionService:AddTag(arena, "BossArena")
    -- Where a player who slips out is put back: just inside the portcullis, facing in.
    local entry = Build.part(
        "GateLionEntry",
        Vector3.new(1, 1, 1),
        origin * CFrame.new(0, UndercroftBuild.FloorY + 3, 18) * CFrame.Angles(0, math.pi, 0),
        Palette.StoneMid,
        folder,
        { canCollide = false, castShadow = false }
    )
    entry.Transparency = 1
    entry.CanQuery = false
    entry:SetAttribute("Boss", "GateLion")
    CollectionService:AddTag(entry, "BossEntry")
end

-- One piece of the kit, with its light, in another place (the dungeon's walls): `at` is its
-- origin. For a wall piece that is the foot of the wall, looking into the room.
function UndercroftBuild.dress(piece: string, at: CFrame, parent: Instance)
    place({ name = piece, piece = PREFIX .. piece, at = Vector3.zero, yaw = 0, glow = true }, at, parent)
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
