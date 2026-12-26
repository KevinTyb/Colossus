--!strict

--[[
    The Warden's field (M4, docs 15-Warden.md): an open plane of black stone far from
    the valley and high above it, with nothing over it but sky. The Vault door stands
    alone at one end. Round the field, hidden until the storm's lightning finds them,
    stand a dead Colossus on its knees, a drowned colonnade, two broken statues of the
    Restorers and a ring of shapes like towers, which are the fingers of the hand the
    field is the palm of (Kevin's pick, 25 Dec 2026). It is no human hand: there are too
    many fingers, with too many joints, some bent the wrong way, some split in two, and
    great chains hang between them.

    The art is ServerStorage.Art.WardenArena, every piece built where it stands in the
    arena's own frame (see ART). Without it, all of it is stand-in blocks. The tags and
    the attributes are the same for both:
    - "WardenArena": the invisible box of the field's floor space. Its Phase attribute (1
      or 2) says which night it is (WardenService sets it).
    - "WardenEntry": where a player comes in, facing the field.
    - "WardenExit": the Vault door's prompt, on the way out.
    - "WardenSpot": where the Warden lands, facing the door.
    - "WardenHead": where his head lies once he is beaten (WardenHeadService).
    - "SanctuaryDoor": the gate at the top of the stairs of light (SanctuaryService).
    - "WardenScenery": what the lightning shows, with a Side (WardenArena.Sides) and
      FromStrike, the first strike that may show it. Only looked at: no collision.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WardenScenes = require(ReplicatedStorage.Shared.Config.WardenScenes)
local HeavenStairs = require(ReplicatedStorage.Shared.World.HeavenStairs)
local WardenArena = require(ReplicatedStorage.Shared.World.WardenArena)

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local KIT = "WardenArena"
local PREFIX = "VV_Warden_"

local STONE = Color3.fromHex("#1C1A21")
local STONE_WORN = Color3.fromHex("#26232C")
local RUIN = Color3.fromHex("#4A4650")
local GIANT = Color3.fromHex("#3A3A42")
-- Rotten dark flesh and bone, and nails like old horn.
local FLESH = Color3.fromHex("#1E161C")
local CLAW = Color3.fromHex("#0F0B0E")

local CHAIN = Color3.fromHex("#2B2626")

-- The ground runs on past the unseen walls before it breaks off into the smoke.
local GROUND_HALF = 236
local WALL_HEIGHT = 220
-- The ruins and the giant are laid out at this scale: everything round the field is
-- vast. Their numbers below are before it.
local RUIN_SCALE = 2.2
-- Everything round the field stands on something far down in the smoke.
local DEEP = -60
-- The same for the hand, whose numbers are in studs.
local HAND_DEEP = -140

local WardenArenaBuild = {}

local origin = CFrame.new(WardenArena.X, WardenArena.Y, WardenArena.Z)

local function invisible(name: string, size: Vector3, at: CFrame, folder: Instance, solid: boolean): Part
    local part = Build.part(name, size, at, STONE, folder, { canCollide = solid, castShadow = false })
    part.Transparency = 1
    part.CanQuery = solid
    part.CanTouch = false
    return part
end

-- Hidden until the lightning shows it (see the header).
local function markScenery(part: BasePart, side: number, fromStrike: number)
    part:SetAttribute("Side", side)
    part:SetAttribute("FromStrike", fromStrike)
    CollectionService:AddTag(part, "WardenScenery")
end

-- A stand-in block the lightning shows.
local function scenery(
    name: string,
    size: Vector3,
    at: CFrame,
    color: Color3,
    folder: Instance,
    side: number,
    fromStrike: number,
    scale: number?
): Part
    local s = scale or 1
    local part = Build.part(name, size * s, origin * (CFrame.new(at.Position * s) * at.Rotation), color, folder, {
        material = Enum.Material.Slate,
        canCollide = false,
        castShadow = false,
    })
    part.CanQuery = false
    part.CanTouch = false
    markScenery(part, side, fromStrike)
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
        for i = 0, 11 do
            local x = -GROUND_HALF + 20 + i * 39.3 + rng:NextNumber(-9, 9)
            local out = rng:NextNumber(3, 30)
            local size = Vector3.new(rng:NextNumber(28, 50), 34, rng:NextNumber(26, 52))
            local drop = 1.6 + out * 0.35 + rng:NextNumber(0, 2.5)
            Build.part(
                "VV_Warden_FieldEdge",
                size,
                origin
                    * along
                    * CFrame.new(x, -17 - drop, GROUND_HALF + out)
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
    end
end

-- The unseen walls at the edges of the fight. The fog thickens beyond them (client).
local function buildWalls(folder: Instance)
    for side = 0, 3 do
        invisible(
            "WardenWall",
            Vector3.new(WardenArena.HalfSize * 2 + 8, WALL_HEIGHT, 4),
            origin * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(0, WALL_HEIGHT / 2, WardenArena.HalfSize + 2),
            folder,
            true
        )
    end
end

-- What you bump into at the art's door (measured): its posts, the shut leaves between them,
-- the lintel over them and the low step they stand on.
type Block = { size: Vector3, at: Vector3 }
local DOOR_BLOCKS: { Block } = {
    { size = Vector3.new(6, 24, 4.6), at = Vector3.new(-7.9, 11, 0) },
    { size = Vector3.new(6, 24, 4.6), at = Vector3.new(7.9, 11, 0) },
    { size = Vector3.new(10.6, 21.6, 2.1), at = Vector3.new(0, 11.2, 0) },
    { size = Vector3.new(21.2, 7.8, 5.6), at = Vector3.new(0, 25.9, 0) },
    { size = Vector3.new(16.4, 1.2, 6.6), at = Vector3.new(0, 0.07, 0) },
}

-- The Vault door, standing alone out in the field, with ground on every side of it.
-- With the art in, only blocks to bump into and the light in its seam.
local function buildDoor(folder: Instance, hidden: boolean)
    local at = origin * CFrame.new(0, 0, WardenArena.DoorZ)
    local function lit(parent: Instance)
        local light = Instance.new("PointLight")
        light.Color = Palette.CoreTeal
        light.Range = 22
        light.Brightness = 0.8
        light.Parent = parent
    end
    local prompt = invisible("WardenExit", Vector3.new(6, 6, 1), at * CFrame.new(0, 4, -1.6), folder, false)
    CollectionService:AddTag(prompt, "WardenExit")
    if hidden then
        for _, block in DOOR_BLOCKS do
            invisible("WardenDoorBlock", block.size, at * CFrame.new(block.at), folder, true)
        end
        lit(invisible("WardenDoorLight", Vector3.one, at * CFrame.new(0, 11, -2.4), folder, false))
        return
    end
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
    lit(seam)
end

-- A finger's joint: how long it is, and how far it bends from the last one: `tilt` over
-- the field (negative bends back, the wrong way), `lean` sideways.
type Joint = { length: number, tilt: number, lean: number }

type Finger = {
    -- Round the compass from the far side (-Z), towards +X, in degrees.
    angle: number,
    -- How far from the middle of the field it stands.
    distance: number,
    width: number,
    joints: { Joint },
    -- The joint after which it splits into two thinner fingers, if it does.
    splitsAfter: number?,
    side: number,
}

local function j(length: number, tilt: number, lean: number?): Joint
    return { length = length, tilt = tilt, lean = lean or 0 }
end

local HAND, THUMB, DOOR = WardenArena.Sides.Hand, WardenArena.Sides.Thumb, WardenArena.Sides.Door

-- Too many, unevenly set, no two alike.
local FINGERS: { [string]: Finger } = {
    A = {
        angle = -58,
        distance = 335,
        width = 44,
        joints = { j(200, 3, 2), j(110, 16, -8), j(60, -20, 12), j(120, 44, -6), j(90, 34, 6), j(60, 40) },
        side = HAND,
    },
    B = {
        angle = -33,
        distance = 345,
        width = 38,
        joints = { j(270, -3, 3), j(170, 14, -5), j(50, -26, 9), j(150, 44, -3), j(120, 32, 5), j(80, 42) },
        side = HAND,
    },
    -- Set far too close to B, and thin.
    C = {
        angle = -21,
        distance = 330,
        width = 27,
        joints = { j(190, 7, -4), j(90, -14, 8), j(90, 30, -10), j(90, 18, 6), j(90, 32, 4), j(90, 30) },
        side = HAND,
    },
    -- The longest: its nail hangs over the middle of the field.
    D = {
        angle = 3,
        distance = 350,
        width = 54,
        joints = { j(300, 2, -2), j(190, 10, 4), j(70, -20, -6), j(170, 40, 4), j(120, 38, 0), j(90, 42) },
        splitsAfter = 4,
        side = HAND,
    },
    E = {
        angle = 18,
        distance = 330,
        width = 33,
        joints = { j(240, -4, -5), j(60, 24, 9), j(160, -20, -7), j(60, 48, 4), j(130, 24, -5), j(70, 50) },
        side = HAND,
    },
    F = {
        angle = 44,
        distance = 345,
        width = 46,
        joints = { j(230, 4, -3), j(140, 18, 7), j(60, -26, -10), j(140, 50, 5), j(100, 30, 0), j(60, 42) },
        side = HAND,
    },
    -- The thumb, and across from it a second one that shouldn't be there.
    T = {
        angle = 108,
        distance = 345,
        width = 58,
        joints = { j(190, 6, 0), j(130, 28, 8), j(60, -22, -8), j(130, 52, 0) },
        splitsAfter = 3,
        side = THUMB,
    },
    U = {
        angle = -130,
        distance = 340,
        width = 40,
        joints = { j(170, 2, 4), j(150, 24, -8), j(50, -30, 10), j(130, 54, 0), j(70, 40) },
        side = DOOR,
    },
}

-- The first joints alone look like towers; everything past them waits for the strike
-- that shows the whole hand.
local TOWER_JOINTS = 2
local WHOLE_HAND = 5

--[[
    Grows a finger from joint `index` on, at `at` (up along the finger, +Z over the
    field), and notes where each of its knuckles is. The tower joints are solid; past
    them it is two thin bones side by side with nothing between them. Each knuckle is
    swollen, with a spur on its back, and the last joint ends in a long needle of a nail.
]]
local function growFinger(
    finger: Finger,
    at: CFrame,
    width: number,
    index: number,
    folder: Instance,
    knuckles: { CFrame }
)
    local joint = finger.joints[index]
    local tower = index <= TOWER_JOINTS
    local from = if tower then 1 else WHOLE_HAND
    local base = at * CFrame.Angles(math.rad(joint.tilt), 0, math.rad(joint.lean))
    local middle = base * CFrame.new(0, joint.length / 2, 0)
    if tower then
        local size = Vector3.new(width * 0.92, joint.length, width * 0.8)
        scenery("VV_Warden_Finger", size, middle, FLESH, folder, finger.side, from)
    else
        for _, x in { -0.27, 0.27 } do
            scenery(
                "VV_Warden_FingerBone",
                Vector3.new(width * 0.3, joint.length, width * 0.42),
                middle * CFrame.new(x * width, 0, x * width * 0.4) * CFrame.Angles(0, 0, math.rad(x * -9)),
                FLESH,
                folder,
                finger.side,
                from
            )
        end
    end
    local top = base * CFrame.new(0, joint.length, 0)
    -- Of a split finger, the first branch grown.
    if #knuckles < index then
        knuckles[index] = top
    end
    if index == #finger.joints then
        -- The nail: longer than the joint that carries it, hooked at the end.
        local nail = top * CFrame.Angles(math.rad(12), 0, 0)
        scenery(
            "VV_Warden_Nail",
            Vector3.new(width * 0.42, width * 2.4, width * 0.3),
            nail * CFrame.new(0, width * 1.1, 0),
            CLAW,
            folder,
            finger.side,
            from
        )
        scenery(
            "VV_Warden_Nail",
            Vector3.new(width * 0.2, width * 2.2, width * 0.16),
            nail * CFrame.new(0, width * 2.2, 0) * CFrame.Angles(math.rad(16), 0, 0) * CFrame.new(0, width, 0),
            CLAW,
            folder,
            finger.side,
            from
        )
        return
    end
    scenery(
        "VV_Warden_Knuckle",
        Vector3.new(width * 1.05, width * 0.9, width * 1.05),
        top * CFrame.Angles(math.rad(10), math.rad(45), 0),
        FLESH,
        folder,
        finger.side,
        if index < TOWER_JOINTS then 1 else WHOLE_HAND
    )
    scenery(
        "VV_Warden_Spur",
        Vector3.new(width * 0.24, width * 1.5, width * 0.28),
        top * CFrame.new(0, width * 0.3, -width * 0.75) * CFrame.Angles(math.rad(-50), 0, 0),
        CLAW,
        folder,
        finger.side,
        WHOLE_HAND
    )
    if finger.splitsAfter == index then
        for _, lean in { -19, 15 } do
            growFinger(finger, top * CFrame.Angles(0, 0, math.rad(lean)), width * 0.6, index + 1, folder, knuckles)
        end
    else
        growFinger(finger, top, width * 0.9, index + 1, folder, knuckles)
    end
end

-- A great chain from one point to another (arena frame), hanging `sag` studs at its
-- lowest; each link is turned a quarter from the last.
local LINK = 23

local function hangChain(a: Vector3, b: Vector3, sag: number, folder: Instance, side: number, from: number)
    local function along(k: number): Vector3
        return a:Lerp(b, k) - Vector3.new(0, sag * 4 * k * (1 - k), 0)
    end
    -- Longer than the straight line by about 8/3 sag^2 / span.
    local span = math.max((b - a).Magnitude, 1)
    local count = math.max(2, math.round((span + 8 / 3 * sag * sag / span) / LINK))
    for i = 1, count do
        local p, q = along((i - 1) / count), along(i / count)
        local up = if math.abs((q - p).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
        scenery(
            "VV_Warden_ChainLink",
            Vector3.new(12, 4.2, (q - p).Magnitude + 6),
            CFrame.lookAt((p + q) / 2, q, up) * CFrame.Angles(0, 0, if i % 2 == 0 then math.pi / 2 else 0),
            CHAIN,
            folder,
            side,
            from
        )
    end
end

local function buildHand(folder: Instance)
    local knuckles: { [string]: { CFrame } } = {}
    for name, finger in FINGERS do
        local angle = math.rad(finger.angle)
        local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
        local foot = out * finger.distance + Vector3.new(0, HAND_DEEP, 0)
        local found: { CFrame } = {}
        -- Its +Z over the field.
        growFinger(finger, CFrame.lookAt(foot, foot + out), finger.width, 1, folder, found)
        knuckles[name] = found
    end
    local function knuckle(name: string, index: number): Vector3
        return knuckles[name][index].Position
    end
    -- Between the towers: these show with them.
    hangChain(knuckle("A", 2), knuckle("B", 1), 46, folder, HAND, 1)
    hangChain(knuckle("B", 1), knuckle("D", 1), 60, folder, HAND, 1)
    hangChain(knuckle("D", 1), knuckle("E", 1), 34, folder, HAND, 1)
    hangChain(knuckle("E", 1), knuckle("F", 2), 52, folder, HAND, 1)
    hangChain(knuckle("F", 1), knuckle("T", 1), 60, folder, THUMB, 1)
    -- Higher up, and right across the field from one side of the hand to the other.
    hangChain(knuckle("A", 4), knuckle("D", 4), 90, folder, HAND, WHOLE_HAND)
    hangChain(knuckle("B", 3), knuckle("C", 5), 40, folder, HAND, WHOLE_HAND)
    hangChain(knuckle("D", 3), knuckle("F", 4), 80, folder, HAND, WHOLE_HAND)
    hangChain(knuckle("E", 4), knuckle("T", 3), 95, folder, HAND, WHOLE_HAND)
    hangChain(knuckle("U", 3), knuckle("A", 3), 80, folder, HAND, WHOLE_HAND)
    hangChain(knuckle("U", 3), knuckle("T", 2), 70, folder, HAND, WHOLE_HAND)
    -- Down to the field's far corners, bolted into the stone.
    for _, anchor in { { x = -218, name = "B" }, { x = 218, name = "E" } } do
        local bolt = Vector3.new(anchor.x, 4, -218)
        hangChain(knuckle(anchor.name, 1), bolt, 26, folder, HAND, 1)
        Build.part(
            "VV_Warden_ChainBolt",
            Vector3.new(20, 14, 20),
            origin * CFrame.new(bolt) * CFrame.Angles(0, math.rad(45), 0),
            CHAIN,
            folder,
            { material = Enum.Material.Slate, canCollide = false }
        )
    end
    -- Broken ones, hanging straight down.
    for _, loose in
        {
            { "A", 5, 150 },
            { "C", 4, 110 },
            { "D", 5, 210 },
            { "F", 5, 130 },
            { "T", 3, 90 },
            { "U", 4, 120 },
        } :: { { any } }
    do
        local top = knuckle(loose[1], loose[2])
        hangChain(top, top - Vector3.new(0, loose[3], 0), 0, folder, HAND, WHOLE_HAND)
    end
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
            1,
            RUIN_SCALE
        )
        if top == 34 then
            scenery(
                "VV_Warden_Capital",
                Vector3.new(13, 4, 13),
                CFrame.new(x, top + 2, z),
                RUIN,
                folder,
                side,
                1,
                RUIN_SCALE
            )
            if tops[i + 1] == 34 then
                scenery(
                    "VV_Warden_Beam",
                    Vector3.new(11, 8, 22),
                    CFrame.new(x, top + 8, z + 11),
                    RUIN,
                    folder,
                    side,
                    1,
                    RUIN_SCALE
                )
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
            scenery(name, size, at * offset, RUIN, folder, side, 1, RUIN_SCALE)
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
        scenery(name, size, at * offset, GIANT, folder, side, 1, RUIN_SCALE)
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
    local facing = origin * CFrame.new(0, 0, WardenArena.WardenZ) * CFrame.Angles(0, math.pi, 0)
    local spot = invisible("WardenSpot", Vector3.new(1, 1, 1), facing, folder, false)
    CollectionService:AddTag(spot, "WardenSpot")
    -- Where his head lies once he is beaten: whoever has beaten him can take it.
    local lies = WardenScenes.places.head
    local head = invisible("WardenHead", Vector3.new(4, 3, 4), facing * CFrame.new(lies.x, 2, lies.z), folder, false)
    CollectionService:AddTag(head, "WardenHead")
    -- The gate at the top of the stairs of light, which each player's own screen draws
    -- (client StairsOfLight): whoever has beaten him is asked there (SanctuaryService).
    local _, gate = HeavenStairs.landing()
    local way = invisible(
        "SanctuaryDoor",
        Vector3.new(8, 8, 2),
        origin * CFrame.new(gate.x, gate.y + 4, gate.z) * CFrame.Angles(0, gate.yaw, 0),
        folder,
        false
    )
    CollectionService:AddTag(way, "SanctuaryDoor")
end

-- Each piece of the art, and for what only the lightning shows, its side and the first
-- strike that may show it. A piece's pivot is the middle of the field on the ground.
type ArtPiece = { name: string, side: number?, from: number? }

local GIANT_SIDE = WardenArena.Sides.Giant
local ART: { ArtPiece } = {
    { name = "Field_1" },
    { name = "Field_2" },
    { name = "Field_3" },
    { name = "Field_4" },
    { name = "Edges" },
    { name = "Door" },
    { name = "ChainBolts" },
    -- The two lowest joints of each finger alone look like towers.
    { name = "Finger_A_Tower", side = HAND, from = 1 },
    { name = "Finger_B_Tower", side = HAND, from = 1 },
    { name = "Finger_C_Tower", side = HAND, from = 1 },
    { name = "Finger_D_Tower", side = HAND, from = 1 },
    { name = "Finger_E_Tower", side = HAND, from = 1 },
    { name = "Finger_F_Tower", side = HAND, from = 1 },
    { name = "Finger_T_Tower", side = THUMB, from = 1 },
    { name = "Finger_U_Tower", side = DOOR, from = 1 },
    { name = "Finger_A_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Finger_B_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Finger_C_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Finger_D_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Finger_E_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Finger_F_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Finger_T_Rest", side = THUMB, from = WHOLE_HAND },
    { name = "Finger_U_Rest", side = DOOR, from = WHOLE_HAND },
    { name = "Chains_Hand", side = HAND, from = 1 },
    { name = "Chains_Thumb", side = THUMB, from = 1 },
    { name = "Chains_Rest", side = HAND, from = WHOLE_HAND },
    { name = "Colonnade", side = THUMB, from = 1 },
    { name = "Statue_A", side = DOOR, from = 1 },
    { name = "Statue_B", side = DOOR, from = 1 },
    { name = "Giant", side = GIANT_SIDE, from = 1 },
}

-- The art is only looked at: the ground is one flat unseen slab under your feet, so
-- nobody catches a foot on a crack in the stone.
local function placeArt(folder: Instance)
    -- The importer can turn the whole kit half round. Its door says so: it belongs at +Z.
    local door = Kit.middle(KIT, PREFIX .. "Door")
    local at = if door ~= nil and door.Z < 0 then origin * CFrame.Angles(0, math.pi, 0) else origin
    invisible(
        "WardenGround",
        Vector3.new(GROUND_HALF * 2, 24, GROUND_HALF * 2),
        origin * CFrame.new(0, -12, 0),
        folder,
        true
    )
    for _, piece in ART do
        local name = PREFIX .. piece.name
        local part = Kit.place(KIT, name, name, at, nil, folder)
        if part == nil then
            warn(`The {KIT} kit has no {name}: import it again.`)
            continue
        end
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = piece.side == nil
        if piece.side ~= nil then
            markScenery(part, piece.side, piece.from or 1)
        end
    end
    local glow = Kit.place(KIT, PREFIX .. "Door_Glow", PREFIX .. "Door_Glow", at, nil, folder)
    if glow ~= nil then
        glow.CanCollide = false
        glow.CanQuery = false
        glow.CanTouch = false
        glow.CastShadow = false
        glow.Material = Enum.Material.Neon
        glow.Color = Palette.TealDeep
    end
end

function WardenArenaBuild.build(parent: Instance): Model
    local folder = Instance.new("Model")
    folder.Name = "WardenField"
    -- Some of it stands very far off, so with streaming on it is sent whole to whoever is
    -- on the field (WardenService), and to nobody else.
    folder.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
    folder:AddTag("WardenField")
    folder.Parent = parent
    local hasArt = Kit.has(KIT, PREFIX .. "Field_1")
    if hasArt then
        placeArt(folder)
    else
        buildGround(folder)
        buildHand(folder)
        buildColonnade(folder)
        buildStatues(folder)
        buildGiant(folder)
    end
    buildDoor(folder, hasArt)
    buildWalls(folder)
    buildMarks(folder)
    return folder
end

return WardenArenaBuild
