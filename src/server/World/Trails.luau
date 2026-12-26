--!strict

--[[
    The valley's trails: flagstone paths that curve through a few control points, with
    stones along their edges, signposts at the forks and a gateway or landing where they
    arrive. With the Valley art kit (ServerStorage.Art.ValleyKit) they use its path
    pieces, edge stones and waymarker; without it, plain cobbled parts stand in.

    Each trail is cut into equal pieces (TrailPath). Kit pieces overlap a little past
    each end to hide the seams on curves, so every other piece sits a hair higher: two
    surfaces at the same height flicker. A piece whose middle is inside a place's own
    ground (the Camp square, the Grove clearing and so on) is left out, since that
    ground covers it anyway; paths stay below 0.2 so they tuck under every disc.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local UiArt = require(ReplicatedStorage.Shared.Config.UiArt)
local TrailPath = require(ReplicatedStorage.Shared.World.TrailPath)

local Trails = {}

Trails.KitName = "ValleyKit"

-- A circle on the ground the trails leave alone (a place's own floor, a bridge).
export type Area = { centre: Vector3, radius: number }
export type Trail = {
    name: string,
    points: { Vector3 },
    -- Lay a fading end piece where the trail finishes out in the open.
    fadeEnd: boolean?,
    -- Lay a fading piece at the start too (a trail leaving a place's edge).
    fadeStart: boolean?,
    -- Lifts the whole trail a hair, so trails that cross or meet never share a plane.
    layer: number?,
    -- Places along the trail that want no lantern posts (e.g. in front of the temple).
    noLamps: { Area }?,
}
-- One board on a signpost: what it says and which way it points.
export type Sign = { text: string, toward: Vector3 }

local PIECE_LENGTH = 10
local KIT_WIDTH = 12
local FALLBACK_WIDTH = 10
local EDGE_SPACING = 9
-- A lantern post every so often along each trail, on alternate sides: dim by day,
-- lit at night (the client's WeatherController reads the NightLamp tag).
local LAMP_SPACING = 58
local LAMP_GLOW = Color3.fromHex("#FFC46B")

local function inside(areas: { Area }, position: Vector3, margin: number): boolean
    for _, area in areas do
        local flat = Vector3.new(position.X - area.centre.X, 0, position.Z - area.centre.Z)
        if flat.Magnitude < area.radius + margin then
            return true
        end
    end
    return false
end

-- The kit's path pieces for the middle of a trail (not the end or plaza pieces).
local function pathPieces(): { string }
    local names: { string } = {}
    for _, name in Kit.findAll(Trails.KitName, "VV_Valley_Path_") do
        if string.find(name, "End", 1, true) == nil and string.find(name, "Plaza", 1, true) == nil then
            table.insert(names, name)
        end
    end
    return names
end

-- A ground frame at `position` with a kit prop's front (+Z) pointing along `direction`.
local function along(position: Vector3, direction: Vector3): CFrame
    -- lookAt aims -Z, so aim backwards to turn +Z forwards.
    return CFrame.lookAt(position, position - direction)
end

local function edgeStone(position: Vector3, rng: Random, parent: Instance)
    local stones = Kit.findAll(Trails.KitName, "VV_Valley_EdgeStone_")
    local turn = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
    if #stones > 0 then
        local name = stones[rng:NextInteger(1, #stones)]
        -- Sunk a little so no two stones look set on the ground the same way.
        local ground = CFrame.new(position - Vector3.new(0, rng:NextNumber(0.1, 0.5), 0)) * turn
        Kit.place(Trails.KitName, name, name, ground, Vector3.one * rng:NextNumber(0.8, 1.25), parent)
        return
    end
    local size = Vector3.new(rng:NextNumber(1.4, 2.6), rng:NextNumber(0.8, 1.6), rng:NextNumber(1.4, 2.4))
    Build.part(
        "VV_Valley_EdgeStone",
        size,
        CFrame.new(position + Vector3.new(0, size.Y / 2 - 0.4, 0)) * turn,
        if rng:NextNumber() < 0.5 then Palette.StoneMid else Palette.StoneShadow,
        parent,
        { material = Enum.Material.Slate }
    )
end

--[[
    Lays one trail. `keepOut` are the places whose own ground covers the path, plus any
    bridge; `seed` keeps the edge stones the same on every server.
]]
function Trails.build(trail: Trail, keepOut: { Area }, seed: number, parent: Instance): Folder
    local folder = Build.folder(trail.name, parent)
    local rng = Random.new(seed)
    local points: { TrailPath.Point } = {}
    for _, point in trail.points do
        table.insert(points, { x = point.X, z = point.Z })
    end
    local segments = TrailPath.segments(points, PIECE_LENGTH)
    local pieces = pathPieces()
    local endPiece = Kit.first(Trails.KitName, "VV_Valley_Path_End")
    local sinceStone = 0
    local sinceLamp = LAMP_SPACING * 0.5
    local lampSide = if seed % 2 == 0 then 1 else -1
    for i, segment in segments do
        local middle = Vector3.new(segment.x, 0, segment.z)
        local direction = Vector3.new(segment.dx, 0, segment.dz)
        local covered = inside(keepOut, middle, 0)
        -- Alternate pieces sit a little higher so overlapping ends never share a plane.
        local lift = (if i % 2 == 0 then 0.04 else 0) + (trail.layer or 0) * 0.012
        if not covered then
            local isFirst = i == 1 and trail.fadeStart == true
            local isLast = (i == #segments and trail.fadeEnd == true) or isFirst
            if #pieces > 0 then
                local name = if isLast and endPiece ~= nil then endPiece else pieces[rng:NextInteger(1, #pieces)]
                -- Stretch the 10-stud piece to this trail's piece length; flip every
                -- other middle piece end for end so the pattern doesn't repeat.
                -- The end piece fades towards its +Z: forwards at the end, backwards at the start.
                local flip = if isFirst or (not isLast and rng:NextNumber() < 0.5)
                    then CFrame.Angles(0, math.pi, 0)
                    else CFrame.new()
                Kit.place(
                    Trails.KitName,
                    name,
                    name,
                    along(middle + Vector3.new(0, lift, 0), direction) * flip,
                    Vector3.new(1, 1, segment.length / PIECE_LENGTH),
                    folder
                )
            else
                local thickness = 0.12 + lift
                local width = if isLast then FALLBACK_WIDTH * 0.7 else FALLBACK_WIDTH
                local piece = Build.part(
                    "VV_Valley_Path",
                    Vector3.new(width, thickness, segment.length + 0.6),
                    along(middle + Vector3.new(0, thickness / 2, 0), direction),
                    Palette.StoneMid,
                    folder,
                    { material = Enum.Material.Cobblestone, castShadow = false }
                )
                piece.Locked = true
            end
        end
        -- A lantern post now and then, clear of the areas and the trail's own stones.
        sinceLamp += segment.length
        if
            sinceLamp >= LAMP_SPACING
            and not inside(keepOut, middle, 14)
            and not inside(trail.noLamps or {}, middle, 0)
        then
            sinceLamp = 0
            local right = Vector3.new(direction.Z, 0, -direction.X)
            local base = middle + right * lampSide * (KIT_WIDTH / 2 + 2.5)
            Trails.lampPost(base, -right * lampSide, folder)
            lampSide = -lampSide
        end
        -- Edge stones on either side now and then, with gaps.
        sinceStone += segment.length
        if not inside(keepOut, middle, 6) and sinceStone >= EDGE_SPACING then
            sinceStone = 0
            local right = Vector3.new(direction.Z, 0, -direction.X)
            for _, side in { -1, 1 } do
                if rng:NextNumber() < 0.55 then
                    local offset = right * side * (KIT_WIDTH / 2 + rng:NextNumber(0.3, 1.6))
                    edgeStone(middle + offset + direction * rng:NextNumber(-3, 3), rng, folder)
                end
            end
        end
    end
    return folder
end

-- A wayside lantern: a timber post with an arm and a hanging lantern, facing the path.
function Trails.lampPost(base: Vector3, towardPath: Vector3, parent: Instance): Model
    local model = Instance.new("Model")
    model.Name = "VV_Valley_LampPost"
    local facing = CFrame.lookAt(base, base + towardPath)
    Build.part("Post", Vector3.new(0.7, 9, 0.7), facing * CFrame.new(0, 4.5, 0), Palette.Timber, model, {
        material = Enum.Material.Wood,
    })
    Build.part("Arm", Vector3.new(0.45, 0.45, 2.6), facing * CFrame.new(0, 8.6, -1.1), Palette.Timber, model, {
        material = Enum.Material.Wood,
        canCollide = false,
    })
    Build.part("Cap", Vector3.new(1.2, 0.35, 1.2), facing * CFrame.new(0, 8.1, -2.1), Palette.BrassShadow, model, {
        material = Enum.Material.Metal,
        canCollide = false,
    })
    local glass =
        Build.part("Glass", Vector3.new(0.85, 1.1, 0.85), facing * CFrame.new(0, 7.35, -2.1), LAMP_GLOW, model, {
            material = Enum.Material.Neon,
            canCollide = false,
            castShadow = false,
        })
    Build.part("Base", Vector3.new(1.2, 0.35, 1.2), facing * CFrame.new(0, 6.65, -2.1), Palette.BrassShadow, model, {
        material = Enum.Material.Metal,
        canCollide = false,
    })
    local light = Instance.new("PointLight")
    light.Color = LAMP_GLOW
    light.Range = 26
    light.Brightness = 1.4
    light.Shadows = false
    light.Parent = glass
    CollectionService:AddTag(glass, "NightLamp")
    model.Parent = parent
    return model
end

-- Circles along a trail, for scatter that should stay off it.
function Trails.corridor(trail: Trail, radius: number): { Area }
    local points: { TrailPath.Point } = {}
    for _, point in trail.points do
        table.insert(points, { x = point.X, z = point.Z })
    end
    local areas: { Area } = {}
    for _, segment in TrailPath.segments(points, radius) do
        table.insert(areas, { centre = Vector3.new(segment.x, 0, segment.z), radius = radius })
    end
    return areas
end

local function signText(board: BasePart, text: string)
    for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
        local gui = Instance.new("SurfaceGui")
        gui.Face = face
        gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
        gui.PixelsPerStud = 40
        gui.LightInfluence = 1
        gui.MaxDistance = 90
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.Text = text
        label.TextScaled = true
        label.FontFace = Font.new(UiArt.TitleFont)
        label.TextColor3 = Palette.Plaster
        label.TextStrokeColor3 = Palette.Ink
        label.TextStrokeTransparency = 0.4
        label.Parent = gui
        gui.Parent = board
    end
end

--[[
    A signpost at `position` with up to three boards, each pointing towards a place.
    The kit's board pivots on the post's centre line and points along +Z.
]]
function Trails.waymarker(position: Vector3, signs: { Sign }, parent: Instance): Model
    local model = Build.model("VV_Valley_Waymarker", parent)
    local heights = { 6.8, 5.9, 5.0 }
    local kitPost = Kit.place(Trails.KitName, "VV_Valley_Waymarker", "Post", CFrame.new(position), nil, model)
    if kitPost == nil then
        Build.part(
            "Post",
            Vector3.new(0.8, 8, 0.8),
            CFrame.new(position + Vector3.new(0, 4, 0)),
            Palette.Timber,
            model,
            { material = Enum.Material.Wood }
        )
        Build.part(
            "Cap",
            Vector3.new(1.1, 0.4, 1.1),
            CFrame.new(position + Vector3.new(0, 8.2, 0)),
            Palette.Brass,
            model,
            { material = Enum.Material.Metal }
        )
    end
    for i, sign in signs do
        if i > #heights then
            break
        end
        local mount = position + Vector3.new(0, heights[i], 0)
        local direction = Vector3.new(sign.toward.X - position.X, 0, sign.toward.Z - position.Z).Unit
        local frame = along(mount, direction)
        local board = Kit.place(Trails.KitName, "VV_Valley_Waymarker_Board", "Board", frame, nil, model)
        if board == nil then
            -- A plank pointing along +Z, its middle 2.6 out from the post.
            board = Build.part(
                "Board",
                Vector3.new(0.3, 1.1, 4.6),
                frame * CFrame.new(0, 0, 2.6),
                Palette.Timber,
                model,
                { material = Enum.Material.WoodPlanks }
            )
        end
        if board ~= nil then
            signText(board, sign.text)
        end
    end
    CollectionService:AddTag(model, "Waymarker")
    return model
end

-- A paved landing where a trail arrives (the kit's plaza piece, or a cobbled disc).
function Trails.landing(position: Vector3, facing: Vector3, parent: Instance)
    local plaza = Kit.first(Trails.KitName, "VV_Valley_Path_Plaza")
    if plaza ~= nil then
        Kit.place(Trails.KitName, plaza, plaza, along(position + Vector3.new(0, 0.08, 0), facing), nil, parent)
        return
    end
    Build.disc(
        "VV_Valley_Landing",
        20,
        0.2,
        position + Vector3.new(0, 0.1, 0),
        Palette.StoneMid,
        parent,
        { material = Enum.Material.Cobblestone, castShadow = false }
    )
end

return Trails
