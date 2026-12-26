--!strict

--[[
    The Salvager and the upturned river boat he lives under (kit "Salvager", Kevin's pick of
    27 Dec 2026). He hands out the expeditions.

    All meshes of the kit share one point: the ground in the middle of the boat. Without the
    kit, blocks stand in.

    For the rest of the game:
    - "ExpeditionGiver": an unseen block over his counter, where jobs are taken and paid
      (server ExpeditionService, client ExpeditionController).
    - "DialogueNpc" and "Salvager": his body. Beside it in the folder are his "Head", his "Arm"
      and the "Bell", which the client moves (SalvagerController) round the points in the body's
      attributes Neck, Elbow and Hook. Its attribute "Facing" is the way he looks.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local KIT = "Salvager"
local BOAT, BOAT_GLOW, BELL = "VV_SV_Boat", "VV_SV_Boat_Glow", "VV_SV_Bell"
local BODY, HEAD, ARM = "VV_SV_Body", "VV_SV_Head", "VV_SV_Arm"

-- From the kit's point, in studs: +Z is out to the square, +X to the boat's left.
local WIDE = 26
local STANDS = Vector3.new(1.5, 0.4, 2)
local NECK, ELBOW = Vector3.new(1.5, 4.1, 2), Vector3.new(3, 3, 2.2)
local HOOK = Vector3.new(-7.5, 9.2, 5)
local COUNTER = Vector3.new(-1, 3, 4.6)
local LAMPS = { Vector3.new(-8.5, 7.6, 5), Vector3.new(1, 8, 4) }

local LAMP = Color3.fromHex("#FFC46B")
local SKIN = Color3.fromHex("#C98F6B")
local HULL = Color3.fromHex("#2C4A57")

local SalvagerBoat = {}

type Pieces = { body: BasePart, head: BasePart, arm: BasePart, bell: BasePart, boat: BasePart, glow: BasePart }

-- Until the kit is there: a hull on crates, a counter, and a man of blocks.
local function plain(ground: CFrame, parent: Instance): Pieces
    local wood = { material = Enum.Material.Wood }
    local function block(name: string, size: Vector3, at: Vector3, color: Color3, options: Build.PartOptions?): BasePart
        return Build.part(name, size, ground * CFrame.new(at), color, parent, options)
    end
    local boat = block("Boat", Vector3.new(WIDE, 5, 11), Vector3.new(0, 11.5, 0), HULL, wood)
    block("Keel", Vector3.new(WIDE - 6, 2, 5), Vector3.new(0, 15, 0), HULL, wood)
    block("Back", Vector3.new(WIDE - 4, 9, 0.6), Vector3.new(0, 4.5, -4.6), Palette.Timber, wood)
    for _, side in { -1, 1 } do
        block("Crate", Vector3.new(3, 9, 8), Vector3.new(side * 10.5, 4.5, 0), Palette.Timber, wood)
    end
    block(
        "CounterTop",
        Vector3.new(7, 2.6, 1.6),
        COUNTER * Vector3.new(1, 0, 1) + Vector3.new(0, 1.3, 0),
        Palette.Brass
    )
    local glow = block("Glow", Vector3.new(0.9, 1.2, 0.9), LAMPS[1], LAMP, { canCollide = false, castShadow = false })
    local bell = block("Bell", Vector3.new(1.2, 1.4, 1.2), HOOK - Vector3.new(0, 1, 0), Palette.Brass, {
        material = Enum.Material.Metal,
        canCollide = false,
    })
    local body = block("Body", Vector3.new(2.6, 3.7, 1.5), STANDS + Vector3.new(0, 1.85, 0), HULL)
    local head = block("Head", Vector3.new(1.4, 1.5, 1.4), NECK + Vector3.new(0, 0.65, 0), SKIN, { canCollide = false })
    local arm = block("Arm", Vector3.new(0.6, 1.8, 0.6), ELBOW + Vector3.new(0, 0.9, 0), Palette.Brass, {
        material = Enum.Material.Metal,
        canCollide = false,
    })
    return { body = body, head = head, arm = arm, bell = bell, boat = boat, glow = glow }
end

local function fromKit(ground: CFrame, parent: Instance): Pieces?
    local size = Kit.size(KIT, BOAT)
    if size == nil then
        return nil
    end
    local scale = Vector3.one * (WIDE / size.X)
    local place = ground
    -- He stands towards the square, so his head's middle lies towards +Z, unless the importer
    -- has turned the kit half round.
    local middle = Kit.middle(KIT, HEAD)
    if middle ~= nil and middle.Z < 0 then
        place *= CFrame.Angles(0, math.pi, 0)
    end
    local function put(prop: string, name: string): BasePart?
        return Kit.place(KIT, prop, name, place, scale, parent)
    end
    local boat, glow, bell = put(BOAT, "Boat"), put(BOAT_GLOW, "Glow"), put(BELL, "Bell")
    local body, head, arm = put(BODY, "Body"), put(HEAD, "Head"), put(ARM, "Arm")
    if boat == nil or glow == nil or bell == nil or body == nil or head == nil or arm == nil then
        parent:ClearAllChildren()
        return nil
    end
    glow.CastShadow = false
    for _, piece in { glow, bell, head, arm } do
        piece.CanCollide = false
    end
    return { body = body, head = head, arm = arm, bell = bell, boat = boat, glow = glow }
end

local function lamp(parent: BasePart, brightness: number, range: number)
    local light = Instance.new("PointLight")
    light.Color = LAMP
    light.Brightness = brightness
    light.Range = range
    light.Shadows = false
    light.Parent = parent
end

-- `ground` is the middle of the boat; its +Z looks out to the square.
function SalvagerBoat.build(ground: CFrame, parent: Instance)
    local folder = Build.folder("SalvagersBoat", parent)
    local pieces: Pieces = fromKit(ground, folder) or plain(ground, folder)

    local function unseen(name: string, at: Vector3): BasePart
        local part = Build.part(name, Vector3.one, ground * CFrame.new(at), Palette.Brass, folder, {
            transparency = 1,
            canCollide = false,
            castShadow = false,
        })
        part.CanQuery = false
        part.CanTouch = false
        return part
    end

    -- The lamps' glass is dark by day (client WeatherController); a little of their light always
    -- falls on him, because he stands in the shade.
    lamp(pieces.glow, 0.6, 14)
    CollectionService:AddTag(pieces.glow, "NightLamp")
    for _, at in LAMPS do
        lamp(unseen("LampLight", at), 0.9, 16)
    end

    local body = pieces.body
    body:SetAttribute("Neck", (ground * CFrame.new(NECK)).Position)
    body:SetAttribute("Elbow", (ground * CFrame.new(ELBOW)).Position)
    body:SetAttribute("Hook", (ground * CFrame.new(HOOK)).Position)
    body:SetAttribute("Facing", ground.Rotation.ZVector)
    body:SetAttribute("DialogueId", "Salvager")
    local face = Instance.new("ObjectValue")
    face.Name = "Face"
    face.Value = pieces.head
    face.Parent = body
    CollectionService:AddTag(body, "DialogueNpc")
    CollectionService:AddTag(body, "Salvager")

    CollectionService:AddTag(unseen("Jobs", COUNTER), "ExpeditionGiver")

    pieces.boat:SetAttribute("ScanTitle", "The Salvager's Boat")
    pieces.boat:SetAttribute("ScanDetail", "It lies where the river left it, the night the water stopped.")
    CollectionService:AddTag(pieces.boat, "ScanLandmark")
end

return SalvagerBoat
