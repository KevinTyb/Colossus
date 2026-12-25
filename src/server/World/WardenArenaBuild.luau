--!strict

--[[
    The Warden's field (M4, docs 15-Warden.md): an open plane of black stone far from
    the valley and high above it, with nothing over it but sky. The Vault door stands
    alone at one end. Round the field, hidden until the storm's lightning finds them,
    stand a dead Colossus on its knees, a drowned colonnade, two broken statues of the
    Restorers and five shapes like towers, which are the fingers of the hand the field
    is the palm of (Kevin's pick, 25 Dec 2026).

    All of it is stand-in blocks until the art is modelled. The frame, the tags and the
    attributes stay the same for the art:
    - "WardenArena": the invisible box of the field's floor space. StormAt (server time)
      is set while the storm of phase 2 is on.
    - "WardenEntry": where a player comes in, facing the field.
    - "WardenExit": the Vault door's prompt, on the way out.
    - "WardenSpot": where the Warden lands, facing the door.
    - "WardenScenery": what the lightning shows, with a Side (WardenArena.Sides) and
      FromStrike, the first strike that may show it. Only looked at: no collision.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WardenArena = require(ReplicatedStorage.Shared.World.WardenArena)

local Build = require(script.Parent.Build)
local Palette = require(script.Parent.Palette)

local STONE = Color3.fromHex("#1C1A21")
local STONE_WORN = Color3.fromHex("#26232C")
local RUIN = Color3.fromHex("#4A4650")
local GIANT = Color3.fromHex("#3A3A42")
local FLESH = Color3.fromHex("#1E161C")
local CLAW = Color3.fromHex("#0F0B0E")

-- The ground runs on past the unseen walls before it breaks off into the smoke.
local GROUND_HALF = 124
local WALL_HEIGHT = 160
-- Everything round the field stands on something far down in the smoke.
local DEEP = -60

local WardenArenaBuild = {}

local origin = CFrame.new(WardenArena.X, WardenArena.Y, WardenArena.Z)

local function invisible(name: string, size: Vector3, at: CFrame, folder: Instance, solid: boolean): Part
    local part = Build.part(name, size, at, STONE, folder, { canCollide = solid, castShadow = false })
    part.Transparency = 1
    part.CanQuery = solid
    part.CanTouch = false
    return part
end

-- A piece the lightning shows (see the header).
local function scenery(
    name: string,
    size: Vector3,
    at: CFrame,
    color: Color3,
    folder: Instance,
    side: number,
    fromStrike: number
): Part
    local part = Build.part(name, size, origin * at, color, folder, {
        material = Enum.Material.Slate,
        canCollide = false,
        castShadow = false,
    })
    part.CanQuery = false
    part.CanTouch = false
    part:SetAttribute("Side", side)
    part:SetAttribute("FromStrike", fromStrike)
    CollectionService:AddTag(part, "WardenScenery")
    return part
end

local function buildGround(folder: Instance)
    Build.part(
        "VV_Warden_Field",
        Vector3.new(GROUND_HALF * 2, 24, GROUND_HALF * 2),
        origin * CFrame.new(0, -12, 0),
        STONE,
        folder,
        { material = Enum.Material.Slate }
    )
    -- Its edge is broken: slabs that have slipped, each lower the further out it lies.
    local rng = Random.new(1225)
    for side = 0, 3 do
        local along = CFrame.Angles(0, side * math.pi / 2, 0)
        for i = 0, 8 do
            local x = -GROUND_HALF + 14 + i * 27.5 + rng:NextNumber(-6, 6)
            local out = rng:NextNumber(2, 16)
            local size = Vector3.new(rng:NextNumber(18, 34), 20, rng:NextNumber(16, 30))
            local drop = 1.2 + out * 0.35 + rng:NextNumber(0, 1.5)
            Build.part(
                "VV_Warden_FieldEdge",
                size,
                origin
                    * along
                    * CFrame.new(x, -10 - drop, GROUND_HALF + out)
                    * CFrame.Angles(
                        math.rad(rng:NextNumber(3, 11)),
                        math.rad(rng:NextNumber(-24, 24)),
                        math.rad(rng:NextNumber(-5, 5))
                    ),
                if rng:NextNumber() < 0.5 then STONE else STONE_WORN,
                folder,
                { material = Enum.Material.Slate, canCollide = false }
            )
        end
        -- The unseen wall. The smoke thickens beyond it (client).
        invisible(
            "WardenWall",
            Vector3.new(WardenArena.HalfSize * 2 + 8, WALL_HEIGHT, 4),
            origin * along * CFrame.new(0, WALL_HEIGHT / 2, WardenArena.HalfSize + 2),
            folder,
            true
        )
    end
end

-- The Vault door, standing alone in the field at the +Z end.
local function buildDoor(folder: Instance)
    local at = origin * CFrame.new(0, 0, WardenArena.HalfSize - 3)
    for _, x in { -7.5, 7.5 } do
        Build.part(
            "VV_Warden_DoorPost",
            Vector3.new(4, 22, 4),
            at * CFrame.new(x, 11, 0),
            Palette.StoneShadow,
            folder,
            { material = Enum.Material.Slate }
        )
    end
    Build.part(
        "VV_Warden_DoorLintel",
        Vector3.new(21, 4, 4.6),
        at * CFrame.new(0, 24, 0),
        Palette.StoneShadow,
        folder,
        { material = Enum.Material.Slate }
    )
    Build.part(
        "VV_Warden_Door",
        Vector3.new(11, 22, 1.6),
        at * CFrame.new(0, 11, 0),
        Palette.BrassShadow,
        folder,
        { material = Enum.Material.Metal }
    )
    local seam = Build.part(
        "VV_Warden_DoorSeam",
        Vector3.new(0.3, 20, 0.2),
        at * CFrame.new(0, 11, -0.9),
        Palette.TealDeep,
        folder,
        { material = Enum.Material.Neon, canCollide = false, castShadow = false }
    )
    local light = Instance.new("PointLight")
    light.Color = Palette.CoreTeal
    light.Range = 22
    light.Brightness = 0.8
    light.Parent = seam
    local prompt = invisible("WardenExit", Vector3.new(6, 6, 1), at * CFrame.new(0, 4, -1.6), folder, false)
    CollectionService:AddTag(prompt, "WardenExit")
end

type Joint = { length: number, tilt: number }

-- A finger: `joints` one on top of the other, each tilted a little further over the
-- field than the last, and a claw. The first joint alone looks like a tower.
local function buildFinger(base: CFrame, width: number, joints: { Joint }, folder: Instance, side: number)
    local at = base
    local full = 5
    for i, joint in joints do
        at *= CFrame.Angles(math.rad(joint.tilt), 0, 0)
        local w = width * (1 - (i - 1) * 0.16)
        local from = if i == 1 then 1 else full
        scenery(
            "VV_Warden_Finger",
            Vector3.new(w, joint.length, w * 0.86),
            at * CFrame.new(0, joint.length / 2, 0),
            FLESH,
            folder,
            side,
            from
        )
        at *= CFrame.new(0, joint.length, 0)
        -- The knuckle.
        scenery(
            "VV_Warden_Knuckle",
            Vector3.new(w * 1.14, w * 0.8, w * 1.04),
            at * CFrame.Angles(math.rad(14), 0, 0),
            FLESH,
            folder,
            side,
            full
        )
    end
    scenery(
        "VV_Warden_Claw",
        Vector3.new(width * 0.42, width * 1.5, width * 0.4),
        at * CFrame.Angles(math.rad(26), 0, 0) * CFrame.new(0, width * 0.85, 0),
        CLAW,
        folder,
        side,
        full
    )
end

local function buildHand(folder: Instance)
    local sides = WardenArena.Sides
    local fingers = {
        { x = -100, width = 27, scale = 0.8, lean = 5 },
        { x = -36, width = 32, scale = 0.96, lean = 1 },
        { x = 32, width = 33, scale = 1.05, lean = -2 },
        { x = 98, width = 30, scale = 0.92, lean = -6 },
    }
    for _, finger in fingers do
        local s = finger.scale
        buildFinger(CFrame.new(finger.x, DEEP, -168) * CFrame.Angles(0, 0, math.rad(finger.lean)), finger.width, {
            { length = 150 * s, tilt = 5 },
            { length = 100 * s, tilt = 32 },
            { length = 72 * s, tilt = 36 },
        }, folder, sides.Hand)
    end
    -- The thumb, from the +X side, leaning in over the field.
    buildFinger(
        CFrame.new(176, DEEP, 62) * CFrame.Angles(0, math.rad(-90), 0),
        36,
        { { length = 140, tilt = 8 }, { length = 92, tilt = 38 } },
        folder,
        sides.Thumb
    )
end

-- A row of columns still holding up some of their beam, sunk in the smoke.
local function buildColonnade(folder: Instance)
    local side = WardenArena.Sides.Thumb
    local x = 158
    local tops = { 34, 34, 34, 8, 34, 34, 19 }
    for i, top in tops do
        local z = -112 + (i - 1) * 22
        local height = top - DEEP
        scenery(
            "VV_Warden_Column",
            Vector3.new(9, height, 9),
            CFrame.new(x, DEEP + height / 2, z) * CFrame.Angles(0, math.rad(45), 0),
            RUIN,
            folder,
            side,
            1
        )
        if top == 34 then
            scenery("VV_Warden_Capital", Vector3.new(13, 4, 13), CFrame.new(x, top + 2, z), RUIN, folder, side, 1)
            if tops[i + 1] == 34 then
                scenery("VV_Warden_Beam", Vector3.new(11, 8, 22), CFrame.new(x, top + 8, z + 11), RUIN, folder, side, 1)
            end
        end
    end
end

-- Two Restorers in robes, hands on their swords, either side of the door. One has lost
-- its head and a shoulder.
local function buildStatues(folder: Instance)
    local side = WardenArena.Sides.Door
    for _, x in { -62, 62 } do
        local at = CFrame.new(x, DEEP, 172) * CFrame.Angles(0, math.rad(x * 0.18), 0)
        local broken = x > 0
        local function piece(name: string, size: Vector3, offset: CFrame)
            scenery(name, size, at * offset, RUIN, folder, side, 1)
        end
        piece("VV_Warden_StatueBase", Vector3.new(44, 52, 40), CFrame.new(0, 26, 0))
        piece("VV_Warden_StatueRobe", Vector3.new(31, 58, 25), CFrame.new(0, 80, 0))
        piece("VV_Warden_StatueChest", Vector3.new(27, 28, 21), CFrame.new(0, 121, 0))
        piece("VV_Warden_StatueSword", Vector3.new(5, 74, 3), CFrame.new(0, 88, -17))
        piece("VV_Warden_StatueHands", Vector3.new(13, 9, 9), CFrame.new(0, 122, -15))
        piece("VV_Warden_StatueArm", Vector3.new(9, 32, 11), CFrame.new(-17, 120, -5) * CFrame.Angles(0.5, 0, 0.2))
        if not broken then
            piece("VV_Warden_StatueArm", Vector3.new(9, 32, 11), CFrame.new(17, 120, -5) * CFrame.Angles(0.5, 0, -0.2))
            piece("VV_Warden_StatueHood", Vector3.new(17, 20, 18), CFrame.new(0, 144, -2) * CFrame.Angles(-0.3, 0, 0))
        end
    end
end

-- A dead Colossus on its knees on the -X side, its head hanging over the field.
local function buildGiant(folder: Instance)
    local side = WardenArena.Sides.Giant
    -- Its front (-Z) turned to the field.
    local at = CFrame.new(-184, DEEP, -18) * CFrame.Angles(0, math.rad(-90), 0)
    local function piece(name: string, size: Vector3, offset: CFrame)
        scenery(name, size, at * offset, GIANT, folder, side, 1)
    end
    for _, x in { -22, 22 } do
        piece("VV_Warden_GiantShin", Vector3.new(22, 24, 66), CFrame.new(x, 32, 18))
        piece("VV_Warden_GiantThigh", Vector3.new(24, 62, 26), CFrame.new(x, 68, -4) * CFrame.Angles(0.28, 0, 0))
    end
    piece("VV_Warden_GiantGround", Vector3.new(90, 22, 100), CFrame.new(0, 11, 10))
    piece("VV_Warden_GiantHips", Vector3.new(62, 26, 38), CFrame.new(0, 100, 4))
    piece("VV_Warden_GiantTorso", Vector3.new(70, 74, 44), CFrame.new(0, 142, -8) * CFrame.Angles(-0.42, 0, 0))
    piece("VV_Warden_GiantShoulders", Vector3.new(100, 24, 40), CFrame.new(0, 172, -24) * CFrame.Angles(-0.42, 0, 0))
    piece("VV_Warden_GiantHead", Vector3.new(26, 32, 28), CFrame.new(3, 164, -54) * CFrame.Angles(-1.05, 0, 0.12))
    piece("VV_Warden_GiantArm", Vector3.new(20, 78, 22), CFrame.new(-50, 134, -32) * CFrame.Angles(0.06, 0, 0.05))
    piece("VV_Warden_GiantForearm", Vector3.new(18, 80, 20), CFrame.new(-52, 60, -34))
    -- The other arm is gone at the elbow.
    piece("VV_Warden_GiantStump", Vector3.new(20, 40, 22), CFrame.new(50, 152, -28) * CFrame.Angles(0.1, 0, -0.08))
end

local function buildMarks(folder: Instance)
    local half = WardenArena.HalfSize
    local box = invisible(
        "WardenArena",
        Vector3.new(half * 2, WALL_HEIGHT, half * 2),
        origin * CFrame.new(0, WALL_HEIGHT / 2, 0),
        folder,
        false
    )
    CollectionService:AddTag(box, "WardenArena")
    -- Facing the field (-Z).
    local entry =
        invisible("WardenEntry", Vector3.new(1, 1, 1), origin * CFrame.new(0, 3, WardenArena.EntryZ), folder, false)
    CollectionService:AddTag(entry, "WardenEntry")
    -- Facing the door (+Z).
    local spot = invisible(
        "WardenSpot",
        Vector3.new(1, 1, 1),
        origin * CFrame.new(0, 0, WardenArena.WardenZ) * CFrame.Angles(0, math.pi, 0),
        folder,
        false
    )
    CollectionService:AddTag(spot, "WardenSpot")
end

function WardenArenaBuild.build(parent: Instance): Folder
    local folder = Build.folder("WardenField", parent)
    buildGround(folder)
    buildDoor(folder)
    buildHand(folder)
    buildColonnade(folder)
    buildStatues(folder)
    buildGiant(folder)
    buildMarks(folder)
    return folder
end

return WardenArenaBuild
