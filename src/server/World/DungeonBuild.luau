--!strict

--[[
    Builds the rooms of the Buried Foundry (server DungeonService), one at a time as a run goes
    on, and the door to it in the Gate Lion's hall.

    A room stands at its `entry`: the middle of its doorway on the floor, looking in (-Z). The
    walls are plain stone blocks for now, with braziers and reliefs from the Undercroft's kit and
    a channel of molten metal along both sides. The middle is always empty, because the machines
    walk straight at you.
]]

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local UndercroftBuild = require(script.Parent.UndercroftBuild)

local WALL = Palette.TerrainRock
local TRIM = Palette.TerrainSlate
local FLOOR = Palette.TerrainCobble
local MOLTEN = Color3.fromHex("#FF7A2E")

local THICK = 3
local DOOR_WIDE, DOOR_HIGH = 14, 16
-- The way between two rooms, and the longer one that goes down to the next floor.
local PASSAGE, STEEP_PASSAGE, STEEP_DOWN = 18, 44, 13
-- The metal runs this far from the side walls, this wide and this deep.
local CHANNEL_IN, CHANNEL_WIDE, CHANNEL_DEEP = 5, 2.6, 0.5
local GATE_SECONDS = 1.1
local GATE_PIECE = "VV_Undercroft_Gate"

-- `at` is its doorway.
type Gate = { at: CFrame, parts: { [BasePart]: CFrame }, isOpen: boolean }
export type Room = {
    folder: Folder,
    entry: CFrame,
    wide: number,
    deep: number,
    -- Behind you, and ahead.
    back: Gate,
    ahead: Gate,
    -- Where the next room begins.
    nextEntry: CFrame,
}

local DungeonBuild = {}

local function stone(name: string, size: Vector3, at: CFrame, color: Color3, parent: Instance): BasePart
    return Build.part(name, size, at, color, parent, { material = Enum.Material.Slate })
end

local function lamp(part: BasePart, range: number, brightness: number)
    local light = Instance.new("PointLight")
    light.Color = MOLTEN
    light.Range = range
    light.Brightness = brightness
    light.Shadows = false
    light.Parent = part
end

-- A wall as you see it from inside: `frame` is its middle on the floor, looking into the room.
local function wall(frame: CFrame, length: number, high: number, hasDoor: boolean, parent: Instance)
    local function piece(name: string, x: number, y: number, wide: number, tall: number)
        stone(name, Vector3.new(wide, tall, THICK), frame * CFrame.new(x, y + tall / 2, THICK / 2), WALL, parent)
    end
    local full = length + THICK * 2
    if hasDoor then
        local side = (full - DOOR_WIDE) / 2
        for _, sign in { -1, 1 } do
            piece("Wall", sign * (DOOR_WIDE + side) / 2, 0, side, high)
            stone(
                "Jamb",
                Vector3.new(2, DOOR_HIGH + 2, 1.6),
                frame * CFrame.new(sign * (DOOR_WIDE / 2 + 1), DOOR_HIGH / 2 + 1, -0.6),
                TRIM,
                parent
            )
        end
        piece("Lintel", 0, DOOR_HIGH, DOOR_WIDE, high - DOOR_HIGH)
        stone(
            "LintelTrim",
            Vector3.new(DOOR_WIDE + 6, 2.4, 2),
            frame * CFrame.new(0, DOOR_HIGH + 1.2, -0.7),
            TRIM,
            parent
        )
    else
        piece("Wall", 0, 0, full, high)
    end
    -- A foot and a cornice, and pillars that break the wall up, clear of the door.
    stone("Cornice", Vector3.new(full, 1.8, 2), frame * CFrame.new(0, high - 0.9, -1), TRIM, parent)
    local free = if hasDoor then DOOR_WIDE / 2 + 3 else -1
    for _, sign in { -1, 1 } do
        local from, to = math.max(free, 0), length / 2
        stone(
            "Foot",
            Vector3.new(to - from, 1.6, 1.2),
            frame * CFrame.new(sign * (from + to) / 2, 0.8, -0.6),
            TRIM,
            parent
        )
    end
    local count = math.floor(length / 16)
    for i = 0, count do
        local x = (i / count - 0.5) * (length - 3)
        if math.abs(x) > free + 1 then
            stone("Pillar", Vector3.new(3, high, 1.8), frame * CFrame.new(x, high / 2, -0.9), TRIM, parent)
        end
    end
end

-- Braziers and reliefs between the pillars of a wall without a door.
local function dress(frame: CFrame, length: number, parent: Instance)
    local count = math.floor(length / 16)
    for i = 1, count do
        local x = ((i - 0.5) / count - 0.5) * (length - 3)
        if i % 2 == 1 then
            UndercroftBuild.dress("WallBrazier", frame * CFrame.new(x, -3, -1.2), parent)
        else
            UndercroftBuild.dress("Relief", frame * CFrame.new(x, 0, 0), parent)
        end
    end
end

local function gate(doorway: CFrame, parent: Instance): Gate
    local parts: { [BasePart]: CFrame } = {}
    local size = Kit.size("UndercroftKit2", GATE_PIECE)
    local made = if size ~= nil
        then Kit.place(
            "UndercroftKit2",
            GATE_PIECE,
            "Gate",
            doorway,
            Vector3.new(DOOR_WIDE / size.X, DOOR_HIGH / size.Y, 1),
            parent
        )
        else nil
    if made ~= nil then
        parts[made] = made.CFrame
    else
        for i = -3, 3 do
            local bar = Build.part(
                "GateBar",
                Vector3.new(0.7, DOOR_HIGH, 0.7),
                doorway * CFrame.new(i * 2, DOOR_HIGH / 2, 0),
                Palette.BrassShadow,
                parent,
                { material = Enum.Material.Metal }
            )
            parts[bar] = bar.CFrame
        end
    end
    -- Nobody slips through the bars.
    local pane = Build.part(
        "GatePane",
        Vector3.new(DOOR_WIDE, DOOR_HIGH, 1),
        doorway * CFrame.new(0, DOOR_HIGH / 2, 0),
        Palette.Ink,
        parent,
        { transparency = 1, castShadow = false }
    )
    parts[pane] = pane.CFrame
    return { at = doorway, parts = parts, isOpen = false }
end

-- Lifts a gate into the wall over it, or drops it.
function DungeonBuild.move(which: Gate, open: boolean, seconds: number?)
    if which.isOpen == open then
        return
    end
    which.isOpen = open
    local info = TweenInfo.new(seconds or GATE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    for part, shut in which.parts do
        local goal = if open then shut + Vector3.yAxis * (DOOR_HIGH - 0.5) else shut
        TweenService:Create(part, info, { CFrame = goal }):Play()
    end
end

-- A way from one doorway to the next: `from` stands in the first one and looks along it. Both
-- ends lie inside the rooms' walls, so its own walls and roof stop short of them. It can lead
-- `down`: then only its floor slopes.
local function passage(from: CFrame, length: number, down: number, parent: Instance): CFrame
    local to = from * CFrame.new(0, -down, -length)
    local slope = CFrame.lookAt(from:Lerp(to, 0.5).Position, to.Position)
    local across = DOOR_WIDE + THICK * 2
    local between = length - THICK * 2
    local tall = DOOR_HIGH + down
    local middle = from * CFrame.new(0, 0, -length / 2)
    -- (A hair lower than the rooms' floors, so that the two never flicker.)
    stone(
        "PassageFloor",
        Vector3.new(across, THICK, (to.Position - from.Position).Magnitude),
        slope * CFrame.new(0, -THICK / 2 - 0.04, 0),
        FLOOR,
        parent
    )
    stone(
        "PassageRoof",
        Vector3.new(across, THICK, between),
        middle * CFrame.new(0, DOOR_HIGH + THICK / 2, 0),
        WALL,
        parent
    )
    if down > 0 then
        -- Over the lower doorway, up to the roof.
        stone(
            "PassageEnd",
            Vector3.new(DOOR_WIDE, down, THICK),
            from * CFrame.new(0, DOOR_HIGH - down / 2, -length + THICK * 1.5),
            WALL,
            parent
        )
    end
    for _, sign in { -1, 1 } do
        stone(
            "PassageWall",
            Vector3.new(THICK, tall + 2, between),
            middle * CFrame.new(sign * (DOOR_WIDE + THICK) / 2, DOOR_HIGH - tall / 2 - 1, 0),
            WALL,
            parent
        )
        local strip = Build.part(
            "PassageLight",
            Vector3.new(0.4, 0.5, between - 2),
            slope * CFrame.new(sign * (DOOR_WIDE / 2 - 0.2), 0.6, 0),
            MOLTEN,
            parent,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        lamp(strip, 18, 0.8)
    end
    return to
end

-- The way in, with nothing behind it. Returns where you arrive, looking into the first room.
function DungeonBuild.landing(entry: CFrame, parent: Instance): CFrame
    local folder = Build.folder("Landing", parent)
    local from = entry * CFrame.new(0, 0, PASSAGE + THICK)
    passage(from, PASSAGE + THICK, 0, folder)
    stone(
        "LandingBack",
        Vector3.new(DOOR_WIDE + THICK * 2, DOOR_HIGH + 2, THICK),
        from * CFrame.new(0, DOOR_HIGH / 2, -THICK / 2),
        WALL,
        folder
    )
    return from * CFrame.new(0, 3, -THICK - 5)
end

--[[
    Builds a room. `turn` is where its way out lies: -1 left, 0 straight on, 1 right. From a boss
    room it goes down to the next floor. The gate behind you is open, and the one ahead shut.
]]
function DungeonBuild.room(entry: CFrame, name: string, isBoss: boolean, turn: number, parent: Instance): Room
    local folder = Build.folder(name, parent)
    local wide, deep, high = 64, 64, 26
    if isBoss then
        wide, deep, high = 96, 96, 38
    end
    local middle = entry * CFrame.new(0, 0, -deep / 2)

    -- The floor, with a channel left open along both sides.
    local channel = wide / 2 - CHANNEL_IN
    local inner = channel * 2 - CHANNEL_WIDE
    local outer = CHANNEL_IN - CHANNEL_WIDE / 2 + THICK
    stone("Floor", Vector3.new(inner, THICK, deep), middle * CFrame.new(0, -THICK / 2, 0), FLOOR, folder)
    for _, sign in { -1, 1 } do
        local x = sign * (channel + CHANNEL_WIDE / 2 + outer / 2)
        stone("FloorSide", Vector3.new(outer, THICK, deep), middle * CFrame.new(x, -THICK / 2, 0), FLOOR, folder)
        local metal = Build.part(
            "Molten",
            Vector3.new(CHANNEL_WIDE, 1, deep),
            middle * CFrame.new(sign * channel, -CHANNEL_DEEP - 0.5, 0),
            MOLTEN,
            folder,
            { material = Enum.Material.Neon, castShadow = false }
        )
        for _, z in { -0.3, 0.3 } do
            local holder = Instance.new("Attachment")
            holder.Position = Vector3.new(0, 2, z * deep)
            holder.Parent = metal
            local light = Instance.new("PointLight")
            light.Color = MOLTEN
            light.Range = 30
            light.Brightness = 1.3
            light.Shadows = false
            light.Parent = holder
        end
    end
    stone(
        "Roof",
        Vector3.new(wide + THICK * 2, THICK, deep + THICK * 2),
        middle * CFrame.new(0, high + THICK / 2, 0),
        WALL,
        folder
    )

    -- The four walls, each seen from inside.
    local function facing(x: number, z: number): CFrame
        local at = (entry * CFrame.new(x, 0, z)).Position
        return CFrame.lookAt(at, middle.Position)
    end
    local sides = {
        { frame = facing(0, 0), length = wide, hasDoor = true },
        { frame = facing(-wide / 2, -deep / 2), length = deep, hasDoor = turn == -1 },
        { frame = facing(0, -deep), length = wide, hasDoor = turn == 0 },
        { frame = facing(wide / 2, -deep / 2), length = deep, hasDoor = turn == 1 },
    }
    for _, side in sides do
        wall(side.frame, side.length, high, side.hasDoor, folder)
        if not side.hasDoor then
            dress(side.frame, side.length, folder)
        end
    end

    -- Out of the door ahead: the wall's frame looks in, so turn round, past the wall.
    local out = sides[turn + 3].frame * CFrame.Angles(0, math.pi, 0)
    local nextEntry = passage(out, if isBoss then STEEP_PASSAGE else PASSAGE, if isBoss then STEEP_DOWN else 0, folder)
    local back = gate(entry * CFrame.new(0, 0, 1), folder)
    DungeonBuild.move(back, true, 0)
    return {
        folder = folder,
        entry = entry,
        wide = wide,
        deep = deep,
        back = back,
        ahead = gate(out * CFrame.new(0, 0, -1), folder),
        nextEntry = nextEntry,
    }
end

-- Whether a point is well inside the room, past its doorway.
function DungeonBuild.isInside(room: Room, point: Vector3): boolean
    local p = room.entry:PointToObjectSpace(point)
    return p.Z < -7 and p.Z > -room.deep and math.abs(p.X) < room.wide / 2 and p.Y > -4 and p.Y < 60
end

-- Places on the floor for so many machines, away from each other and from `from`.
function DungeonBuild.spots(room: Room, count: number, from: { Vector3 }, random: Random): { Vector3 }
    local list: { Vector3 } = {}
    for _ = 1, count do
        local best, bestRoom = room.entry * Vector3.new(0, 0, -room.deep / 2), -1
        for _ = 1, 14 do
            local x = random:NextNumber(-room.wide / 2 + 11, room.wide / 2 - 11)
            local z = random:NextNumber(-room.deep + 9, -12)
            local spot = room.entry * Vector3.new(x, 0, z)
            local free = 40
            for _, other in list do
                free = math.min(free, (other - spot).Magnitude * 2)
            end
            for _, player in from do
                free = math.min(free, (player - spot).Magnitude)
            end
            if free > bestRoom then
                best, bestRoom = spot, free
            end
        end
        table.insert(list, best)
    end
    return list
end

--[[
    The door down, in the Lion's hall. `frame` stands on the floor against the wall and looks
    into the hall. The client gives it a prompt (tag "DungeonDoor") for whoever has beaten him.
]]
function DungeonBuild.door(frame: CFrame, parent: Instance)
    local folder = Build.folder("DungeonDoor", parent)
    for _, sign in { -1, 1 } do
        stone("DoorPost", Vector3.new(2.4, 13, 2.6), frame * CFrame.new(sign * 5.7, 6.5, -1.1), TRIM, folder)
    end
    stone("DoorLintel", Vector3.new(16, 2.6, 3), frame * CFrame.new(0, 14.2, -1.2), TRIM, folder)
    stone("DoorSill", Vector3.new(14, 0.5, 4), frame * CFrame.new(0, 0.25, -1.8), TRIM, folder)
    -- Dark, with the glow of the metal far below in it.
    Build.part("DoorDark", Vector3.new(9, 13, 0.6), frame * CFrame.new(0, 6.5, -0.2), Color3.new(0, 0, 0), folder)
    local glow = Build.part(
        "DoorGlow",
        Vector3.new(9, 0.35, 0.3),
        frame * CFrame.new(0, 0.7, -0.6),
        MOLTEN,
        folder,
        { material = Enum.Material.Neon, canCollide = false, castShadow = false }
    )
    lamp(glow, 20, 1.4)
    local mark = Build.part(
        "DungeonDoorMark",
        Vector3.one,
        frame * CFrame.new(0, 4, -1.5),
        MOLTEN,
        folder,
        { transparency = 1, canCollide = false, castShadow = false }
    )
    mark.CanQuery = false
    -- Where you stand when you come back up.
    mark:SetAttribute("Outside", frame * CFrame.new(0, 3, -9) * CFrame.Angles(0, math.pi, 0))
    CollectionService:AddTag(mark, "DungeonDoor")
end

return DungeonBuild
