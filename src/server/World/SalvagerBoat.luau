--!strict

--[[
    The Salvager and the upturned river boat he lives under (kit "Salvager", Kevin's pick of
    27 Dec 2026). He hands out the expeditions.

    All meshes of the kit share one point: the ground in the middle of the boat. Without the
    kit, blocks stand in.

    For the rest of the game:
    - "ExpeditionGiver": an unseen block in him, where jobs are taken and paid (server
      ExpeditionService, client ExpeditionController).
    - "DialogueNpc" and "Salvager": his body. Beside it in the folder are his "Head", his "Arm"
      and the "Bell", which the client moves (SalvagerController) round the points in the body's
      attributes Neck, Elbow and Hook. Its attribute "Facing" is the way he looks. "Paper1" and
      so on hang on the board behind him, one for each job of the day that isn't paid yet.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local KIT = "Salvager"
local BOAT, BOAT_GLOW, BELL = "VV_SV_Boat", "VV_SV_Boat_Glow", "VV_SV_Bell"
local BODY, HEAD, ARM = "VV_SV_Body", "VV_SV_Head", "VV_SV_Arm"

-- From the kit's point, in studs: +Z is out to the square, and +X to the right as you stand there.
local WIDE = 25.16
local STANDS = Vector3.new(0.09, 0.3, 1.52)
local NECK, ELBOW = Vector3.new(0.09, 3.82, 1.58), Vector3.new(1.59, 2.74, 1.68)
local HOOK = Vector3.new(-6.06, 9.11, 5.43)
local LAMPS = { Vector3.new(-3.46, 7.81, 3.87), Vector3.new(2.84, 7.81, 3.87) }
-- The pins in the board behind him, and the papers that hang on them.
local PINS = { Vector3.new(-5.31, 6.15, -4.17), Vector3.new(-4.16, 6.15, -4.17), Vector3.new(-3.01, 6.15, -4.17) }
local PAPER = Vector3.new(0.86, 1.15, 0.04)
-- How the papers hang (degrees), so that they don't look printed on.
local PAPER_TILTS = { 4, -3, 6 }

type Block = { size: Vector3, at: Vector3 }
-- What you can walk into, in plain blocks: the boat's own shape is too fine for that, and
-- anything simpler made of it would close the front.
local COUNTER_BLOCK: Block = { size = Vector3.new(6.3, 2, 1.6), at = Vector3.new(-0.18, 1, 3) }
local BLOCKS: { Block } = {
    -- The floor, the back wall, and what is stacked on both sides.
    { size = Vector3.new(13.2, 0.3, 8.6), at = Vector3.new(-0.6, 0.15, -0.15) },
    { size = Vector3.new(21, 9.4, 0.8), at = Vector3.new(0, 4.7, -4.7) },
    { size = Vector3.new(3.4, 9.4, 8.6), at = Vector3.new(-8.7, 4.7, -0.15) },
    { size = Vector3.new(4.6, 9.4, 8.6), at = Vector3.new(8.05, 4.7, -0.15) },
    COUNTER_BLOCK,
    -- The hull, and the anchor in front of it.
    { size = Vector3.new(23, 8, 10), at = Vector3.new(0, 13.4, 0) },
    { size = Vector3.new(1.4, 5, 1), at = Vector3.new(10.6, 2.5, 4.8) },
}

local LAMP = Color3.fromHex("#FFC46B")
local SKIN = Color3.fromHex("#C98F6B")
local HULL = Color3.fromHex("#2C4A57")
local SHEET = Color3.fromHex("#D9C9A3")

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
    block("CounterTop", COUNTER_BLOCK.size, COUNTER_BLOCK.at, Palette.Brass)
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
    for _, piece in { boat, glow, bell, head, arm } do
        piece.CanCollide = false
    end
    boat.CanQuery = false
    for _, block in BLOCKS do
        Build.part("Solid", block.size, ground * CFrame.new(block.at), HULL, parent, {
            transparency = 1,
            castShadow = false,
        })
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

    -- Right in the middle of him, where the Talk prompt is, so the two always stand one above
    -- the other.
    CollectionService:AddTag(unseen("Jobs", ground:PointToObjectSpace(body.Position)), "ExpeditionGiver")

    for index, pin in PINS do
        local hangs = CFrame.new(pin) * CFrame.Angles(0, 0, math.rad(PAPER_TILTS[index]))
        local sheet = hangs * CFrame.new(0, 0.12 - PAPER.Y / 2, 0)
        Build.part(`Paper{index}`, PAPER, ground * sheet, SHEET, folder, { canCollide = false, castShadow = false })
    end

    pieces.boat:SetAttribute("ScanTitle", "The Salvager's Boat")
    pieces.boat:SetAttribute("ScanDetail", "It lies where the river left it, the night the water stopped.")
    CollectionService:AddTag(pieces.boat, "ScanLandmark")
end

return SalvagerBoat
