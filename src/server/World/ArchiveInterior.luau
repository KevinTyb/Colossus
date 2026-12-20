--!strict

--[[
    Inside the Sealed Archive (M4 step 4), built in code inside the ArchiveKit hall,
    and the descent to the Warden's Vault.

    Positions are in the Archive set's frame (`origin`, studs, front +Z towards the
    Basin), measured from the placed kit: the hall's walls span about X -23 to 44 and
    Z -30 to 21, its door is at X 11 in the plane Z 19 to 21, and the Vault hatch sits
    on the terrace at X -35, Z 3. The inner walls and floor are found with rays, so the
    rooms fit the real meshes.

    - The front door is open. Three dead power nodes (tag "ArchiveNode") stand in the
      main hall, among shelves and teal consoles.
    - A stone partition closes the back of the hall. Its door (tag "ArchiveStudyDoor")
      sinks for a player who powered all three nodes. The inner study holds the Control
      Blueprint and the Ancient Access Key (quest item pickups that wait for the study)
      and the Archive Memory Crystal discovery.
    - The Vault hatch and a magenta barrier across a stair at the terrace's west edge
      (tag "VaultSeal") break to an Empowered Blade strike. The stair runs down under
      the valley floor to a landing with the Civilisation Mural and the Vault's sealed
      gate (the arena comes with the Warden, step 5).
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local DiscoveryProps = require(script.Parent.DiscoveryProps)
local Palette = require(script.Parent.Palette)

local ArchiveInterior = {}

local DOOR_X = 11
-- Fallbacks if a ray finds nothing (the kit's bounding boxes, a stud inside).
local DEFAULT_FLOOR = 5.5
local DEFAULT_LEFT = -21
local DEFAULT_RIGHT = 42
local DEFAULT_BACK = -28
-- The inner study's depth from the back wall, and the partition's height.
local STUDY_DEPTH = 13
local PARTITION_HEIGHT = 16
local STUDY_DOOR_WIDTH = 9
local STUDY_DOOR_HEIGHT = 10

-- The stair to the Vault: from the terrace's west edge, down and away to the west.
local STAIR_TOP_X = -49
local STAIR_Z = 3
local STAIR_HALF_WIDTH = 5
local STEP_RUN = 1.6
local STEP_RISE = 1
local STAIR_BOTTOM_Y = -24.5
local LANDING_LENGTH = 22

local PAPER = Color3.fromHex("#E9DDC0")
local BOOKS = { Palette.RoofRed, Palette.LeafDeep, Palette.TealDeep, Palette.Timber, Palette.Copper }

type Probe = { floor: number, left: number, right: number, back: number }

local function rayIn(complex: Instance, from: Vector3, direction: Vector3): RaycastResult?
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { complex }
    return workspace:Raycast(from, direction, params)
end

-- Finds the hall's floor and inner walls from its middle.
local function probe(origin: CFrame, complex: Instance): Probe
    local result: Probe = { floor = DEFAULT_FLOOR, left = DEFAULT_LEFT, right = DEFAULT_RIGHT, back = DEFAULT_BACK }
    local down = rayIn(complex, origin * Vector3.new(DOOR_X, 12, 0), origin:VectorToWorldSpace(Vector3.new(0, -14, 0)))
    if down ~= nil then
        result.floor = origin:PointToObjectSpace(down.Position).Y
    end
    local eye = origin * Vector3.new(DOOR_X, result.floor + 4, -4)
    local function wall(direction: Vector3, fallback: number, axis: "X" | "Z"): number
        local hit = rayIn(complex, eye, origin:VectorToWorldSpace(direction))
        if hit == nil then
            return fallback
        end
        local point = origin:PointToObjectSpace(hit.Position)
        return if axis == "X" then point.X else point.Z
    end
    result.left = wall(Vector3.new(-60, 0, 0), DEFAULT_LEFT, "X")
    result.right = wall(Vector3.new(60, 0, 0), DEFAULT_RIGHT, "X")
    result.back = wall(Vector3.new(0, 0, -60), DEFAULT_BACK, "Z")
    return result
end

local function stone(name: string, size: Vector3, cframe: CFrame, parent: Instance, color: Color3?): Part
    return Build.part(name, size, cframe, color or Palette.StoneLight, parent, { material = Enum.Material.Slate })
end

local function neon(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
    local part = Build.part(name, size, cframe, color, parent, {
        material = Enum.Material.Neon,
        canCollide = false,
        castShadow = false,
    })
    part.CanQuery = false
    return part
end

local function light(part: BasePart, color: Color3, range: number, brightness: number)
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = range
    lamp.Brightness = brightness
    lamp.Shadows = false
    lamp.Parent = part
end

-- A tall shelf of books against a wall; `frame` stands on the floor, its front +Z.
local function shelf(frame: CFrame, width: number, seed: number, parent: Instance)
    local rng = Random.new(seed)
    local height, depth = 10, 2
    Build.part(
        "VV_Archive_Shelf_Back",
        Vector3.new(width, height, 0.4),
        frame * CFrame.new(0, height / 2, -depth / 2 + 0.2),
        Palette.Soil,
        parent,
        {
            material = Enum.Material.WoodPlanks,
        }
    )
    for _, side in { -1, 1 } do
        Build.part(
            "VV_Archive_Shelf_Side",
            Vector3.new(0.4, height, depth),
            frame * CFrame.new(side * (width / 2 - 0.2), height / 2, 0),
            Palette.Soil,
            parent,
            { material = Enum.Material.WoodPlanks }
        )
    end
    for level = 0, 3 do
        local y = 0.4 + level * 2.4
        Build.part(
            "VV_Archive_Shelf_Board",
            Vector3.new(width - 0.8, 0.3, depth),
            frame * CFrame.new(0, y, 0),
            Palette.Timber,
            parent,
            {
                material = Enum.Material.WoodPlanks,
            }
        )
        -- A row of books, a few gaps and a toppled one.
        local x = -width / 2 + 0.6
        while x < width / 2 - 1 do
            local w = rng:NextNumber(0.35, 0.7)
            if rng:NextNumber() > 0.12 then
                local h = rng:NextNumber(1.3, 2)
                Build.part(
                    "VV_Archive_Book",
                    Vector3.new(w, h, depth * 0.7),
                    frame
                        * CFrame.new(x + w / 2, y + 0.15 + h / 2, 0.1)
                        * CFrame.Angles(0, 0, rng:NextNumber(-0.06, 0.06)),
                    BOOKS[rng:NextInteger(1, #BOOKS)],
                    parent,
                    { material = Enum.Material.Fabric, canCollide = false }
                )
            end
            x += w + 0.05
        end
    end
end

-- A low console with a dim teal screen, facing +Z of `frame`.
local function console(frame: CFrame, parent: Instance)
    stone("VV_Archive_Console", Vector3.new(4, 3, 2), frame * CFrame.new(0, 1.5, 0), parent, Palette.StoneMid)
    local screen = neon(
        "VV_Archive_Console_Screen",
        Vector3.new(3, 1.4, 0.2),
        frame * CFrame.new(0, 3.1, 0.3) * CFrame.Angles(math.rad(-35), 0, 0),
        Palette.TealDeep,
        parent
    )
    light(screen, Palette.CoreTeal, 10, 0.6)
end

-- A dead power node: a stone plinth and a socket that lights for a player who fed it.
local function node(frame: CFrame, id: string, parent: Instance)
    stone("VV_Archive_Node_Plinth", Vector3.new(3.4, 3.2, 3.4), frame * CFrame.new(0, 1.6, 0), parent, Palette.StoneMid)
    for _, turn in { 0, 90 } do
        Build.part(
            "VV_Archive_Node_Band",
            Vector3.new(3.6, 0.4, 0.5),
            frame * CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(0, 2.8, 0),
            Palette.BrassShadow,
            parent,
            { material = Enum.Material.Metal }
        )
    end
    local socket = Build.part(
        "VV_Archive_Node_Socket",
        Vector3.new(1.6, 2.2, 1.6),
        frame * CFrame.new(0, 4.3, 0) * CFrame.Angles(0, math.rad(45), 0),
        Palette.CaveMid,
        parent,
        { material = Enum.Material.Glass }
    )
    socket:SetAttribute("NodeId", id)
    light(socket, Palette.CoreTeal, 16, 1.6)
    for _, lamp in socket:GetChildren() do
        if lamp:IsA("Light") then
            lamp.Enabled = false
        end
    end
    CollectionService:AddTag(socket, "ArchiveNode")
end

-- A quest item resting on a stand in the study; it waits for the study to open.
local function pickup(part: BasePart, questItemId: string)
    part:SetAttribute("QuestItemId", questItemId)
    part:SetAttribute("NeedsArchiveStudy", true)
    CollectionService:AddTag(part, "QuestItemPickup")
end

local function buildHall(origin: CFrame, hall: Probe, parent: Instance)
    local folder = Build.folder("ArchiveInterior", parent)
    local floorY = hall.floor
    local function at(x: number, z: number, turn: number?): CFrame
        return origin * CFrame.new(x, floorY, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
    end
    local partitionZ = hall.back + STUDY_DEPTH

    -- Shelves along both side walls of the main hall, and consoles between them.
    local mainLength = 17 - partitionZ
    local shelves = math.max(1, math.floor(mainLength / 10))
    for i = 0, shelves - 1 do
        local z = partitionZ + 3 + i * (mainLength - 4) / shelves + 4
        shelf(at(hall.left + 1.2, z, 90), 8, 40 + i, folder)
        shelf(at(hall.right - 1.2, z, -90), 8, 60 + i, folder)
    end
    console(at(hall.left + 4.5, partitionZ + 3, 45), folder)
    console(at(hall.right - 4.5, partitionZ + 3, -45), folder)

    -- The three nodes: by each side wall, and one in the middle on the way to the study.
    node(at(hall.left + 6, partitionZ + 11), "West", folder)
    node(at(hall.right - 6, partitionZ + 11), "East", folder)
    node(at(DOOR_X, partitionZ + 18), "North", folder)

    -- Warm hanging lamps, so the hall isn't black inside.
    for _, spot in { { DOOR_X - 14, partitionZ + 14 }, { DOOR_X + 14, partitionZ + 14 }, { DOOR_X, partitionZ + 4 } } do
        local lamp = Build.part(
            "VV_Archive_Lamp",
            Vector3.new(1.2, 1.6, 1.2),
            at(spot[1], spot[2]) * CFrame.new(0, 12, 0),
            Palette.Brass,
            folder,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        light(lamp, Color3.fromHex("#FFC27A"), 26, 1.1)
        Build.part(
            "VV_Archive_Lamp_Chain",
            Vector3.new(0.2, 8, 0.2),
            at(spot[1], spot[2]) * CFrame.new(0, 16.8, 0),
            Palette.Ink,
            folder,
            { material = Enum.Material.Metal, canCollide = false }
        )
    end

    -- The partition across the back, a stud into each side wall, with a doorway.
    local halfDoor = STUDY_DOOR_WIDTH / 2
    local leftWidth = DOOR_X - halfDoor - (hall.left - 1)
    local rightWidth = (hall.right + 1) - (DOOR_X + halfDoor)
    stone(
        "VV_Archive_Partition",
        Vector3.new(leftWidth, PARTITION_HEIGHT, 1.6),
        at(hall.left - 1 + leftWidth / 2, partitionZ) * CFrame.new(0, PARTITION_HEIGHT / 2, 0),
        folder
    )
    stone(
        "VV_Archive_Partition",
        Vector3.new(rightWidth, PARTITION_HEIGHT, 1.6),
        at(DOOR_X + halfDoor + rightWidth / 2, partitionZ) * CFrame.new(0, PARTITION_HEIGHT / 2, 0),
        folder
    )
    stone(
        "VV_Archive_Partition_Lintel",
        Vector3.new(STUDY_DOOR_WIDTH, PARTITION_HEIGHT - STUDY_DOOR_HEIGHT, 1.6),
        at(DOOR_X, partitionZ) * CFrame.new(0, STUDY_DOOR_HEIGHT + (PARTITION_HEIGHT - STUDY_DOOR_HEIGHT) / 2, 0),
        folder
    )
    -- A brass band along the top, a little proud of the stone so faces never meet.
    Build.part(
        "VV_Archive_Partition_Trim",
        Vector3.new(hall.right - hall.left, 0.6, 1.9),
        at((hall.left + hall.right) / 2, partitionZ) * CFrame.new(0, PARTITION_HEIGHT - 0.3, 0),
        Palette.BrassShadow,
        folder,
        { material = Enum.Material.Metal }
    )
    -- The study door: dark stone with teal script, sinking into the floor once open.
    local doorFrame = at(DOOR_X, partitionZ) * CFrame.new(0, STUDY_DOOR_HEIGHT / 2, 0)
    local door = stone(
        "VV_Archive_StudyDoor",
        Vector3.new(STUDY_DOOR_WIDTH, STUDY_DOOR_HEIGHT, 1),
        doorFrame,
        folder,
        Palette.StoneShadow
    )
    CollectionService:AddTag(door, "ArchiveStudyDoor")
    for i, width in { 6, 4.4, 6, 3.2 } do
        local line = neon(
            "VV_Archive_StudyDoor_Script",
            Vector3.new(width, 0.3, 0.1),
            doorFrame * CFrame.new(0, 3 - i * 1.4, 0.56),
            Palette.TealDeep,
            folder
        )
        CollectionService:AddTag(line, "ArchiveStudyDoor")
    end

    -- The inner study: shelves on the back wall, the blueprint on a lectern, the key on
    -- a brass pedestal, and the Memory Crystal in its cradle.
    local studyMid = hall.back + STUDY_DEPTH / 2
    local backWidth = hall.right - hall.left - 4
    local backShelves = math.max(1, math.floor(backWidth / 9))
    for i = 0, backShelves - 1 do
        local x = hall.left + 2 + (i + 0.5) * backWidth / backShelves
        shelf(at(x, hall.back + 1.2), backWidth / backShelves - 0.6, 80 + i, folder)
    end
    local lectern = at(DOOR_X - 5, studyMid, 15)
    stone(
        "VV_Archive_Study_Lectern",
        Vector3.new(2, 3.6, 1.6),
        lectern * CFrame.new(0, 1.8, 0),
        folder,
        Palette.StoneMid
    )
    local blueprint = Build.part(
        "VV_Archive_ControlBlueprint",
        Vector3.new(2.4, 0.2, 1.8),
        lectern * CFrame.new(0, 3.8, 0) * CFrame.Angles(math.rad(-20), 0, 0),
        Palette.TealPale,
        folder,
        { material = Enum.Material.Neon, castShadow = false }
    )
    light(blueprint, Palette.CoreTeal, 8, 0.8)
    pickup(blueprint, "ControlBlueprint")
    local pedestal = at(DOOR_X + 5, studyMid)
    Build.part(
        "VV_Archive_Study_Pedestal",
        Vector3.new(1.8, 3.4, 1.8),
        pedestal * CFrame.new(0, 1.7, 0),
        Palette.BrassShadow,
        folder,
        {
            material = Enum.Material.Metal,
        }
    )
    local key = Build.part(
        "VV_Archive_AccessKey",
        Vector3.new(0.5, 1.8, 0.3),
        pedestal * CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, math.rad(20)),
        Palette.Brass,
        folder,
        { material = Enum.Material.Metal }
    )
    light(key, Color3.fromHex("#FFD9A0"), 6, 0.6)
    pickup(key, "AncientAccessKey")
    DiscoveryProps.place("ArchiveMemoryCrystal", at(hall.left + 4, studyMid, 30), folder)
    -- A sheaf of plans scattered on the study floor.
    for i = 1, 4 do
        Build.part(
            "VV_Archive_Study_Paper",
            Vector3.new(1.4, 0.05, 1.8),
            at(DOOR_X - 1 + i * 0.9, studyMid + 2 - i * 0.4, i * 37) * CFrame.new(0, 0.05, 0),
            PAPER,
            folder,
            { canCollide = false }
        )
    end
end

-- The open front door: the kit's sealed door and its glow go, the frame stays.
local function openFrontDoor(complex: Instance)
    for _, name in { "VV_Valley_Archive_Door", "VV_Valley_Archive_Door_Glow" } do
        local part = complex:FindFirstChild(name)
        if part ~= nil then
            part:Destroy()
        end
    end
end

local function buildDescent(origin: CFrame, complex: Instance)
    local folder = Build.folder("VaultDescent", complex)
    local function at(x: number, y: number, z: number): CFrame
        return origin * CFrame.new(x, y, z)
    end
    -- The hatch on the terrace and its glow are part of the seal.
    for _, name in { "VV_Valley_Archive_VaultHatch", "VV_Valley_Archive_VaultHatch_Glow" } do
        local part = complex:FindFirstChild(name)
        if part ~= nil and part:IsA("BasePart") then
            CollectionService:AddTag(part, "VaultSeal")
        end
    end

    local steps = math.ceil((DEFAULT_FLOOR - STAIR_BOTTOM_Y) / STEP_RISE)
    local stairLength = steps * STEP_RUN
    local bottomX = STAIR_TOP_X - stairLength
    local landingEnd = bottomX - LANDING_LENGTH
    local base = STAIR_BOTTOM_Y - 2

    -- Clear the valley floor over the upper stair, where it is shallow.
    local carveStart, carveEnd = STAIR_TOP_X, STAIR_TOP_X - 26
    workspace.Terrain:FillBlock(
        at((carveStart + carveEnd) / 2, -3, STAIR_Z),
        Vector3.new(carveStart - carveEnd, 12, STAIR_HALF_WIDTH * 2 + 4),
        Enum.Material.Air
    )

    -- The steps, each a solid block down to the stair's base.
    for i = 0, steps - 1 do
        local top = DEFAULT_FLOOR - i * STEP_RISE
        local x = STAIR_TOP_X - (i + 0.5) * STEP_RUN
        stone(
            "VV_Vault_Step",
            Vector3.new(STEP_RUN, top - base, STAIR_HALF_WIDTH * 2),
            at(x, (top + base) / 2, STAIR_Z),
            folder,
            if i % 2 == 0 then Palette.StoneMid else Palette.StoneShadow
        )
    end
    -- The landing at the bottom.
    stone(
        "VV_Vault_Landing",
        Vector3.new(LANDING_LENGTH, 2, STAIR_HALF_WIDTH * 2 + 8),
        at(bottomX - LANDING_LENGTH / 2, STAIR_BOTTOM_Y - 1, STAIR_Z),
        folder,
        Palette.StoneShadow
    )
    -- Side walls from the base to just above the ground (a low parapet by the trench).
    for _, side in { -1, 1 } do
        local z = STAIR_Z + side * (STAIR_HALF_WIDTH + 1)
        stone(
            "VV_Vault_Wall",
            Vector3.new(stairLength, 2 - base, 2),
            at(STAIR_TOP_X - stairLength / 2, (2 + base) / 2, z),
            folder,
            Palette.StoneMid
        )
        -- The landing is wider: its walls stand 4 further out, up to the valley floor's underside.
        stone(
            "VV_Vault_Wall",
            Vector3.new(LANDING_LENGTH, -4 - base, 2),
            at(bottomX - LANDING_LENGTH / 2, (-4 + base) / 2, STAIR_Z + side * (STAIR_HALF_WIDTH + 5)),
            folder,
            Palette.StoneMid
        )
    end
    -- Where the narrow stair walls end, short returns close the landing's corners.
    for _, side in { -1, 1 } do
        stone(
            "VV_Vault_Wall_Return",
            Vector3.new(2, -4 - base, 4),
            at(bottomX + 1, (-4 + base) / 2, STAIR_Z + side * (STAIR_HALF_WIDTH + 3)),
            folder,
            Palette.StoneMid
        )
    end
    -- A ceiling over the landing, just under the valley floor.
    stone(
        "VV_Vault_Ceiling",
        Vector3.new(LANDING_LENGTH + 2, 1.5, STAIR_HALF_WIDTH * 2 + 12),
        at(bottomX - LANDING_LENGTH / 2, -5, STAIR_Z),
        folder,
        Palette.StoneShadow
    )

    -- The seal across the top of the stair: a magenta barrier with cracks of light.
    local seal = Build.part(
        "VV_Vault_Seal",
        Vector3.new(0.6, 9, STAIR_HALF_WIDTH * 2),
        at(STAIR_TOP_X - 0.5, DEFAULT_FLOOR + 4.5, STAIR_Z),
        Palette.CorruptMagenta,
        folder,
        { material = Enum.Material.ForceField, castShadow = false }
    )
    light(seal, Palette.CorruptMagenta, 14, 1.2)
    CollectionService:AddTag(seal, "VaultSeal")
    CollectionService:AddTag(seal, "CorruptGlow")

    -- Lamps down the stair: dim teal, failing to magenta near the bottom.
    for i = 1, 4 do
        local t = i / 5
        local x = STAIR_TOP_X - stairLength * t
        local y = DEFAULT_FLOOR - (DEFAULT_FLOOR - STAIR_BOTTOM_Y) * t + 4
        local colour = Palette.CoreTeal:Lerp(Palette.CorruptMagenta, t)
        local lamp = neon(
            "VV_Vault_Lamp",
            Vector3.new(0.8, 1.2, 0.4),
            at(x, y, STAIR_Z - STAIR_HALF_WIDTH + 0.3),
            colour,
            folder
        )
        light(lamp, colour, 14, 0.9)
    end

    -- The Civilisation Mural on the landing's south wall, facing the stair's foot.
    DiscoveryProps.place(
        "CivilisationMural",
        at(bottomX - 8, STAIR_BOTTOM_Y, STAIR_Z + STAIR_HALF_WIDTH + 3.8) * CFrame.Angles(0, math.rad(180), 0),
        folder
    )
    -- The Vault's gate at the landing's end: sealed until the Warden (step 5).
    local gate = stone(
        "VV_Vault_Gate",
        Vector3.new(2, 14, 12),
        at(landingEnd + 1, STAIR_BOTTOM_Y + 7, STAIR_Z),
        folder,
        Palette.CorruptDusk
    )
    gate.Material = Enum.Material.Basalt
    for _, z in { -3, 0, 3 } do
        local crack = neon(
            "VV_Vault_Gate_Crack",
            Vector3.new(0.2, 10, 0.3),
            at(landingEnd + 2.05, STAIR_BOTTOM_Y + 7, STAIR_Z + z) * CFrame.Angles(math.rad(z * 3), 0, 0),
            Palette.CorruptMagenta,
            folder
        )
        CollectionService:AddTag(crack, "CorruptGlow")
    end
    local gateLight = neon(
        "VV_Vault_Gate_Glow",
        Vector3.new(0.2, 1, 1),
        at(landingEnd + 2.1, STAIR_BOTTOM_Y + 12, STAIR_Z),
        Palette.CorruptMagenta,
        folder
    )
    light(gateLight, Palette.CorruptMagenta, 22, 1.2)
    Build.label(
        "The Warden's Vault",
        "Sealed from within",
        (at(landingEnd + 4, STAIR_BOTTOM_Y + 10, STAIR_Z)).Position,
        folder,
        40
    )
end

--[[
    Builds the Archive's interior and the Vault descent into `complex`, for the
    ArchiveKit set placed at `origin`. Call it once the kit's pieces are placed.
]]
function ArchiveInterior.build(origin: CFrame, complex: Instance)
    openFrontDoor(complex)
    buildHall(origin, probe(origin, complex), complex)
    buildDescent(origin, complex)
end

-- Where the Vault's landing is, in the set's frame (for areas and the Warden, step 5).
function ArchiveInterior.landing(origin: CFrame): Vector3
    local steps = math.ceil((DEFAULT_FLOOR - STAIR_BOTTOM_Y) / STEP_RISE)
    local bottomX = STAIR_TOP_X - steps * STEP_RUN
    return origin * Vector3.new(bottomX - LANDING_LENGTH / 2, STAIR_BOTTOM_Y, STAIR_Z)
end

return ArchiveInterior
