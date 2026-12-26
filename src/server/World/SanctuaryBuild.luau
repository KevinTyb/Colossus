--!strict

--[[
    The sanctuary (M4, docs 18-Echo.md): the place at the top of the stairs of light, far from
    the valley. Pale stone and gold over a sea of clouds, in the morning sun, and nothing in it
    like anywhere else: Kevin's call (26 Dec 2026).

    Plain blocks for now, while its looks are being made in Blender: a walk between tall
    pillars, a court with the crystal's dais in the middle, a wall with the doorway in it, the
    small dusty room behind that, and two wings of stone folded round it all. Everything
    stands on something: the stone goes down into the clouds.

    What each player's own screen draws and moves (client SanctuaryController): the crystal,
    the stones of the wall, Echo, and the clouds. This leaves room for them, and marks where
    things are:
    - "SanctuaryFloor": the crystal's place on the floor, in the sanctuary's own frame
      (Shared/World/Sanctuary).
    - "SanctuaryEntry": where a player opens their eyes, facing the crystal.
    - "SanctuaryExit": the arch behind them, back down to the temple.
    - "SanctuaryEcho": the perch in the room behind the wall.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sanctuary = require(ReplicatedStorage.Shared.World.Sanctuary)

local Build = require(script.Parent.Build)

local hex = Color3.fromHex
local IVORY = hex("#F5EEE2")
local IVORY_SHADE = hex("#E4D6CB")
local ROSE = hex("#E9CFC6")
local GOLD = hex("#E3B75E")
local LIGHT = hex("#FFE7B0")
-- The room behind the wall: nobody has been in it for a hundred years.
local DUSTY = hex("#B9AC9E")

local MARBLE = Enum.Material.Marble
local FLOOR_THICK = 4
-- How deep the stone under it goes, into the clouds.
local DEEP = 90
-- The unseen walls that keep you on it.
local RAIL_HIGH = 40

local SanctuaryBuild = {}

local origin = CFrame.new(Sanctuary.X, Sanctuary.Y, Sanctuary.Z)

type Look = { material: Enum.Material?, solid: boolean?, shadow: boolean?, clear: number? }

local function block(name: string, size: Vector3, at: CFrame, color: Color3, folder: Instance, look: Look?): Part
    local how: Look = look or {}
    return Build.part(`VV_Sanctuary_{name}`, size, origin * at, color, folder, {
        material = how.material or MARBLE,
        canCollide = how.solid ~= false,
        castShadow = how.shadow ~= false,
        transparency = how.clear,
    })
end

-- A strip of light set into the stone.
local function line(size: Vector3, at: CFrame, folder: Instance)
    block("Line", size, at, LIGHT, folder, { material = Enum.Material.Neon, solid = false, shadow = false })
end

local function gold(name: string, size: Vector3, at: CFrame, folder: Instance, solid: boolean?)
    block(name, size, at, GOLD, folder, { material = Enum.Material.SmoothPlastic, solid = solid == true })
end

local function mark(name: string, size: Vector3, at: CFrame, folder: Instance): Part
    local part = block(name, size, at, IVORY, folder, { solid = false, shadow = false, clear = 1 })
    part.CanQuery = false
    part.CanTouch = false
    CollectionService:AddTag(part, name)
    return part
end

-- A floor with a golden edge, on stone that narrows as it goes down.
local function floor(half: Vector2, middleZ: number, folder: Instance)
    local wide, long = half.X * 2, half.Y * 2
    block("Floor", Vector3.new(wide, FLOOR_THICK, long), CFrame.new(0, -FLOOR_THICK / 2, middleZ), IVORY, folder)
    gold("Edge", Vector3.new(wide + 1.6, 1.2, long + 1.6), CFrame.new(0, -1.5, middleZ), folder)
    local from = -FLOOR_THICK
    for i, share in { 0.86, 0.66, 0.44 } do
        local deep = DEEP * ({ 0.16, 0.3, 0.54 })[i]
        block(
            "Under",
            Vector3.new(wide * share, deep, long * share),
            CFrame.new(0, from - deep / 2, middleZ),
            if i % 2 == 1 then IVORY_SHADE else ROSE,
            folder,
            { solid = false }
        )
        from -= deep
    end
end

local function buildFloors(folder: Instance)
    local walkFrom, walkTo = Sanctuary.CourtFront, Sanctuary.WalkZ
    floor(Vector2.new(Sanctuary.WalkHalf, (walkTo - walkFrom) / 2), (walkFrom + walkTo) / 2, folder)
    local courtBack = Sanctuary.WallZ - 4
    floor(
        Vector2.new(Sanctuary.CourtHalf, (Sanctuary.CourtFront - courtBack) / 2),
        (Sanctuary.CourtFront + courtBack) / 2,
        folder
    )
    -- Two lines of light lead you to the crystal, and round it.
    for _, side in { -1, 1 } do
        line(Vector3.new(0.4, 0.12, walkTo - 13), CFrame.new(side * 7, 0.02, (walkTo + 13) / 2), folder)
        line(Vector3.new(0.4, 0.12, 26), CFrame.new(side * 13, 0.02, 0), folder)
        line(Vector3.new(6.4, 0.12, 0.4), CFrame.new(side * 10, 0.02, 13), folder)
        line(Vector3.new(13.4, 0.12, 0.4), CFrame.new(side * 6.5, 0.02, -13), folder)
    end
    -- The crystal's dais.
    block("Dais", Vector3.new(17, 0.6, 13), CFrame.new(0, 0.3, 0), IVORY, folder)
    block("Dais", Vector3.new(14, 0.6, 9), CFrame.new(0, 0.9, 0), ROSE, folder)
    gold("DaisEdge", Vector3.new(14.6, 0.25, 9.6), CFrame.new(0, 0.7, 0), folder)
end

local function pillar(x: number, z: number, high: number, folder: Instance)
    block("Pillar", Vector3.new(3, high, 3), CFrame.new(x, high / 2, z), IVORY, folder)
    block("PillarFoot", Vector3.new(4.6, 1.6, 4.6), CFrame.new(x, 0.8, z), ROSE, folder)
    gold("PillarRing", Vector3.new(3.8, 0.6, 3.8), CFrame.new(x, 1.9, z), folder)
    gold("PillarRing", Vector3.new(3.8, 0.8, 3.8), CFrame.new(x, high - 2.4, z), folder)
    block("PillarCap", Vector3.new(5, 2, 5), CFrame.new(x, high - 1, z), IVORY, folder, { solid = false })
end

local function buildPillars(folder: Instance)
    local high = 30
    for _, side in { -1, 1 } do
        local x = side * (Sanctuary.WalkHalf - 2.6)
        for i = 0, 3 do
            pillar(x, 27 + i * 14, high, folder)
        end
        -- One long beam along the top of them.
        block("Beam", Vector3.new(4, 2.6, 48), CFrame.new(x, high + 1.3, 48), IVORY, folder, { solid = false })
        gold("BeamEdge", Vector3.new(4.5, 0.5, 48.5), CFrame.new(x, high + 0.4, 48), folder)
        -- And taller ones at the corners of the court.
        pillar(side * (Sanctuary.CourtHalf - 4), 14, 38, folder)
        pillar(side * (Sanctuary.CourtHalf - 4), -14, 44, folder)
    end
end

-- The wall itself, and the doorway's surround. The stones that shift fill the middle of it
-- (client): behind them there is light, but no way through except the doorway.
local function buildWall(folder: Instance)
    local z = Sanctuary.WallZ
    local wide, high = Sanctuary.wallWidth(), Sanctuary.wallHeight()
    local doorWide, doorHigh = Sanctuary.door()
    local pierWide = 9
    for _, side in { -1, 1 } do
        local x = side * (wide / 2 + pierWide / 2)
        block("Pier", Vector3.new(pierWide, high + 10, 8), CFrame.new(x, (high + 10) / 2, z - 2), IVORY, folder)
        gold("PierLine", Vector3.new(0.8, high, 0.8), CFrame.new(side * (wide / 2 + 0.4), high / 2, z + 1.9), folder)
        block("PierCap", Vector3.new(pierWide + 3, 3, 11), CFrame.new(x, high + 11.5, z - 2), ROSE, folder)
    end
    block("Lintel", Vector3.new(wide, 9, 7), CFrame.new(0, high + 4.5, z - 1.5), IVORY, folder)
    gold("LintelLine", Vector3.new(wide, 0.8, 0.8), CFrame.new(0, high + 0.4, z + 1.9), folder)
    -- What is behind the stones: a sheet of light, and solid stone behind that.
    local back = z - Sanctuary.StoneDepth - 0.4
    local beside = (wide - doorWide) / 2
    for _, side in { -1, 1 } do
        local x = side * (doorWide / 2 + beside / 2)
        line(Vector3.new(beside, high, 0.3), CFrame.new(x, high / 2, back), folder)
        block("Backing", Vector3.new(beside, high, 2), CFrame.new(x, high / 2, back - 1.2), IVORY_SHADE, folder)
    end
    line(Vector3.new(doorWide, high - doorHigh, 0.3), CFrame.new(0, (high + doorHigh) / 2, back), folder)
    block(
        "Backing",
        Vector3.new(doorWide, high - doorHigh, 2),
        CFrame.new(0, (high + doorHigh) / 2, back - 1.2),
        IVORY_SHADE,
        folder
    )
end

-- The small dusty room behind it.
local function buildRoom(folder: Instance)
    local doorWide, doorHigh = Sanctuary.door()
    local front, back = Sanctuary.WallZ - Sanctuary.StoneDepth - 2.6, Sanctuary.EchoZ - 9
    local long, middle = front - back, (front + back) / 2
    local half, high = doorWide / 2 + 2, doorHigh + 2
    local under = Sanctuary.WallZ - 4
    block(
        "RoomFloor",
        Vector3.new(half * 2 + 4, 30, under - back + 2),
        CFrame.new(0, -15, (under + back) / 2 - 1),
        DUSTY,
        folder
    )
    for _, side in { -1, 1 } do
        block("RoomSide", Vector3.new(2, high, long), CFrame.new(side * (half + 1), high / 2, middle), DUSTY, folder)
    end
    block("RoomBack", Vector3.new(half * 2 + 4, high, 2), CFrame.new(0, high / 2, back - 1), DUSTY, folder)
    block("RoomTop", Vector3.new(half * 2 + 4, 2, long + 2), CFrame.new(0, high + 1, middle - 1), DUSTY, folder)
    -- Light falls on the perch from a gap in the top.
    local glow = block("RoomLight", Vector3.new(4, 0.3, 4), CFrame.new(0, high - 0.1, Sanctuary.EchoZ), LIGHT, folder, {
        material = Enum.Material.Neon,
        solid = false,
        shadow = false,
    })
    local lamp = Instance.new("SpotLight")
    lamp.Face = Enum.NormalId.Bottom
    lamp.Angle = 70
    lamp.Range = 26
    lamp.Brightness = 3
    lamp.Color = LIGHT
    lamp.Parent = glow
end

-- Two great wings of stone, folded round the court: tall slabs, each leaning out further than
-- the last, that begin behind the wall.
local function buildWings(folder: Instance)
    local FEATHERS = 8
    for _, side in { -1, 1 } do
        for i = 1, FEATHERS do
            local k = (i - 1) / (FEATHERS - 1)
            local long = 118 - 46 * k
            local lean = math.rad(6 + 62 * k)
            local foot = Vector3.new(side * (12 + 20 * k), -14, Sanctuary.WallZ - 27 + 13 * k)
            local way = Vector3.new(side * math.sin(lean), math.cos(lean), 0.1 + 0.5 * k).Unit
            local at = CFrame.lookAt(foot + way * long / 2, foot + way * long, Vector3.zAxis)
            block("Feather", Vector3.new(9 - 2 * k, 2.2, long), at, IVORY:Lerp(ROSE, k), folder, { solid = false })
            gold("FeatherShaft", Vector3.new(0.7, 2.8, long * 0.94), at, folder)
        end
    end
end

local function buildArch(folder: Instance)
    local z = Sanctuary.ArchZ
    for _, side in { -1, 1 } do
        block("Arch", Vector3.new(2.6, 16, 3), CFrame.new(side * 6, 8, z), IVORY, folder)
        gold("ArchLine", Vector3.new(0.5, 14, 0.5), CFrame.new(side * 4.6, 7, z - 1.4), folder)
    end
    block("Arch", Vector3.new(17, 3, 3.6), CFrame.new(0, 17.5, z), IVORY, folder)
    gold("ArchLine", Vector3.new(17.6, 0.6, 4.2), CFrame.new(0, 15.8, z), folder)
    block("ArchVeil", Vector3.new(9.4, 15, 0.3), CFrame.new(0, 7.5, z), LIGHT, folder, {
        material = Enum.Material.Neon,
        solid = false,
        shadow = false,
        clear = 0.75,
    })
end

-- Unseen walls all the way round.
local function buildRails(folder: Instance)
    local function rail(x1: number, z1: number, x2: number, z2: number)
        local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
        local at = CFrame.lookAt(a:Lerp(b, 0.5), b) * CFrame.new(0, RAIL_HIGH / 2, 0)
        local part = block("Rail", Vector3.new(1, RAIL_HIGH, (b - a).Magnitude + 1), at, IVORY, folder, {
            shadow = false,
            clear = 1,
        })
        part.CanTouch = false
    end
    local walk, court = Sanctuary.WalkHalf, Sanctuary.CourtHalf
    local front, far, back = Sanctuary.CourtFront, Sanctuary.WalkZ, Sanctuary.WallZ - 4
    local pier = Sanctuary.wallWidth() / 2 + 8
    rail(-walk, far, walk, far)
    for _, side in { -1, 1 } do
        rail(side * walk, front, side * walk, far)
        rail(side * walk, front, side * court, front)
        rail(side * court, front, side * court, back)
        rail(side * court, back, side * pier, back)
    end
end

local function buildMarks(folder: Instance)
    mark("SanctuaryFloor", Vector3.new(1, 1, 1), CFrame.identity, folder)
    mark("SanctuaryEntry", Vector3.new(1, 1, 1), CFrame.new(0, 3, Sanctuary.ArriveZ), folder)
    mark("SanctuaryExit", Vector3.new(9, 12, 1.5), CFrame.new(0, 6, Sanctuary.ArchZ - 0.5), folder)
    mark("SanctuaryEcho", Vector3.new(3, 6, 3), CFrame.new(0, 3, Sanctuary.EchoZ), folder)
end

function SanctuaryBuild.build(parent: Instance): Model
    local folder = Instance.new("Model")
    folder.Name = "Sanctuary"
    -- With streaming on it is sent whole to whoever goes there (SanctuaryService), and to
    -- nobody else.
    folder.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
    folder:AddTag("SanctuaryField")
    folder.Parent = parent
    buildFloors(folder)
    buildPillars(folder)
    buildWall(folder)
    buildRoom(folder)
    buildWings(folder)
    buildArch(folder)
    buildRails(folder)
    buildMarks(folder)
    return folder
end

return SanctuaryBuild
