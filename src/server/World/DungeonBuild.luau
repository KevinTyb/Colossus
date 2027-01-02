--!strict

--[[
    Builds the rooms of the dungeon (server DungeonService), one at a time as a run goes on, and
    the door to it in the Gate Lion's hall.

    A room stands at its `entry`: the middle of its doorway on the floor, looking in (-Z). What
    stands where in it is worked out in Shared/Dungeon/RoomPlan. Everything solid is a plain
    block. With the kits in ServerStorage.Art (DungeonKit for the walls and floors of every
    floor, FoundryKit for the first one, HallsKit for the second) the blocks can't be seen; without
    them they are stone.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local DungeonPlaces = require(Shared.Dungeon.DungeonPlaces)
local RoomPlan = require(Shared.Dungeon.RoomPlan)

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local WALL = Palette.TerrainRock
local TRIM = Palette.TerrainSlate
local FLOOR = Palette.TerrainCobble
local MOLTEN = Color3.fromHex("#FF7A2E")
-- The stone over a door: while its gate is shut, and once the way is open.
local SHUT, OPEN = Color3.fromHex("#4A3A2C"), Palette.CoreTeal

-- The river in the drowned halls, and the stone under it.
local WATER, WET = Color3.fromHex("#12403E"), Color3.fromHex("#26322F")
-- The light from above.
local SKY = Color3.fromHex("#BFEDE3")
-- What gives light in a room: how far, and how brightly.
local LAMPS: { [string]: { number } } = table.freeze({
    Furnace = { 46, 2 },
    Spout = { 24, 1.2 },
    Ladle = { 22, 1.2 },
    Weeper = { 46, 1.6 },
    Lamp = { 30, 1.7 },
    Mason_B = { 28, 1.5 },
    ColumnBroken = { 18, 0.8 },
    Sconce = { 26, 1.3 },
    Relief = { 20, 0.8 },
})

-- The colour of the kit's floors.
local PAVING = Color3.fromHex("#8F8D88")
-- The passages' roofs are this much wider, to lie on the walls' cut edges without a slit.
local ROOF_WIDER = 1.021

local THICK = RoomPlan.Thick
local DOOR_WIDE, DOOR_HIGH = RoomPlan.DoorWide, RoomPlan.DoorHigh
local GATE_SECONDS = 1.1
-- A gate hangs this far behind the face of the wall, and lifts by this much, into the wall.
local GATE_IN, GATE_LIFT = 0.5, DOOR_HIGH - 0.1
local SHELL = "DungeonKit"
-- Each kit's pieces are named with this before their own name.
local PREFIX: { [string]: string } = { DungeonKit = "VV_DK_", FoundryKit = "VV_FY_", HallsKit = "VV_HL_" }
-- A piece of each kit whose middle lies in front of its origin: if it lies behind, the importer
-- has turned the whole kit half round.
local TELLS: { [string]: string } =
    { DungeonKit = "VV_DK_DoorWall", FoundryKit = "VV_FY_Pipes_A", HallsKit = "VV_HL_Roots_A" }
-- These are solid themselves as well, because the camera only stops at what can be seen.
local STOPS_CAMERA = { "Wall", "Floor", "Ceiling", "PassageWall", "PassageRoof", "PassageFloor" }
-- Machines come out this far from the scenery and from the doors, at least.
local SPOT_SIDE, SPOT_DOOR = 9, 14

-- `at` is its doorway, and `mark` the stone over it.
type Gate = { at: CFrame, parts: { [BasePart]: CFrame }, mark: BasePart?, isOpen: boolean }
-- A way out: where it leads (-1 left, 0 straight on, 1 right), its gate, and where the next room
-- begins behind it.
export type Exit = { turn: number, gate: Gate, nextEntry: CFrame }
export type Room = {
    folder: Folder,
    plan: RoomPlan.Plan,
    entry: CFrame,
    wide: number,
    deep: number,
    -- The gate behind you, and the ways on: one, or two to choose from.
    back: Gate,
    exits: { Exit },
}

local DungeonBuild = {}

local function hasShell(): boolean
    return Kit.has(SHELL, PREFIX[SHELL] .. "Wall_A")
end

-- A solid block: stone, or not to be seen where the kit's pieces are.
local function stone(name: string, size: Vector3, at: CFrame, color: Color3, parent: Instance): BasePart
    local isHidden = hasShell()
    return Build.part(name, size, at, color, parent, {
        material = Enum.Material.Slate,
        transparency = if isHidden then 1 else 0,
        castShadow = not isHidden,
    })
end

local function lamp(parent: Instance, color: Color3, range: number, brightness: number)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = range
    light.Brightness = brightness
    light.Shadows = false
    light.Parent = parent
end

local function stopsCamera(name: string): boolean
    for _, start in STOPS_CAMERA do
        if string.sub(name, 1, #start) == start then
            return true
        end
    end
    return false
end

local function isTurned(kit: string): boolean
    local middle = Kit.middle(kit, TELLS[kit])
    return middle ~= nil and middle.Z < 0
end

-- A piece of a kit with its origin at `at`, or nil without that kit.
local function kitPiece(kit: string, name: string, at: CFrame, scale: Vector3?, parent: Instance): BasePart?
    local ground = if isTurned(kit) then at * CFrame.Angles(0, math.pi, 0) else at
    local part = Kit.place(kit, PREFIX[kit] .. name, name, ground, scale, parent)
    if part ~= nil then
        part.CanTouch = false
        local isSolid = stopsCamera(name)
        part.CanCollide, part.CanQuery = isSolid, isSolid
    end
    return part
end

-- The part of it that glows, at the same place.
local function kitGlow(kit: string, name: string, at: CFrame, color: Color3, parent: Instance): BasePart?
    local glow = kitPiece(kit, `{name}_Glow`, at, nil, parent)
    if glow ~= nil then
        glow.CanCollide, glow.CanQuery, glow.CastShadow = false, false, false
        glow.Material = Enum.Material.Neon
        glow.Color = color
    end
    return glow
end

local function gate(doorway: CFrame, mark: BasePart?, parent: Instance): Gate
    local parts: { [BasePart]: CFrame } = {}
    local made = kitPiece(SHELL, "Gate", doorway, nil, parent)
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
    if mark ~= nil then
        mark.Color = SHUT
    end
    return { at = doorway, parts = parts, mark = mark, isOpen = false }
end

-- Lifts a gate into the wall over it, or drops it.
function DungeonBuild.move(which: Gate, open: boolean, seconds: number?)
    if which.isOpen == open then
        return
    end
    which.isOpen = open
    local info = TweenInfo.new(seconds or GATE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    for part, shut in which.parts do
        local goal = if open then shut + Vector3.yAxis * GATE_LIFT else shut
        TweenService:Create(part, info, { CFrame = goal }):Play()
    end
    if which.mark ~= nil then
        TweenService:Create(which.mark, info, { Color = if open then OPEN else SHUT }):Play()
    end
end

--[[
    A way from one doorway to the next: `from` stands in the first one and looks along it. Its
    ends lie in the rooms' walls and are level. In between it can lead `down`, by stairs.
]]
local function passage(from: CFrame, length: number, down: number, metal: Color3, parent: Instance): CFrame
    local to = from * CFrame.new(0, -down, -length)
    local across = DOOR_WIDE + THICK * 2
    local between = length - THICK * 2
    local tall = DOOR_HIGH + down
    local middle = from * CFrame.new(0, 0, -length / 2)
    local top, foot = from * CFrame.new(0, 0, -THICK), from * CFrame.new(0, -down, -length + THICK)
    local slope = CFrame.lookAt(top:Lerp(foot, 0.5).Position, foot.Position)
    -- (A hair lower than the rooms' floors, so that the two never flicker.)
    local under = -THICK / 2 - 0.04
    stone(
        "PassageFloor",
        Vector3.new(across, THICK, (foot.Position - top.Position).Magnitude),
        slope * CFrame.new(0, under, 0),
        FLOOR,
        parent
    )
    for _, at in { from * CFrame.new(0, under, -THICK / 2), to * CFrame.new(0, under, THICK / 2) } do
        stone("PassageSill", Vector3.new(across, THICK, THICK + 0.1), at, FLOOR, parent)
    end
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
            metal,
            parent,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        lamp(strip, metal, 18, 0.8)
    end
    if hasShell() then
        -- The kit's pieces are 12 long. The outer ones reach into the rooms' walls.
        local count = math.max(1, math.round(between / 12))
        local each, drop = between / count, down / count
        for i = 1, count do
            local high = -drop * (i - 1)
            local near = -THICK - each * (i - 1)
            local far = near - each
            local reachNear = if i == 1 then -1 else near
            local reachFar = if i == count and down == 0 then -length + 1 else far
            local long = reachNear - reachFar
            local at = from * CFrame.new(0, high, (reachNear + reachFar) / 2)
            local stretch = Vector3.new(1, 1, long / 12)
            local roof = stretch * Vector3.new(ROOF_WIDER, 1, 1)
            kitPiece(SHELL, "PassageRoof", at * CFrame.new(0, DOOR_HIGH, 0), roof, parent)
            for _, sign in { -1, 1 } do
                kitPiece(
                    SHELL,
                    "PassageWall",
                    at * CFrame.new(sign * (DOOR_WIDE / 2 + 0.5), -5, 0) * CFrame.Angles(0, -sign * math.pi / 2, 0),
                    Vector3.new(long / 12, 1, 1),
                    parent
                )
            end
            if down > 0 then
                kitPiece(SHELL, "Stairs", from * CFrame.new(0, high, (near + far) / 2), nil, parent)
            end
            if i < count or down > 0 then
                -- An arch at each joint. It is tall enough to close the step in the roof.
                kitPiece(SHELL, "PassageRib", from * CFrame.new(0, high - drop, far), nil, parent)
            end
        end
        if down == 0 then
            -- (The doorways' own pieces are the first and the last stud of the floor.)
            kitPiece(SHELL, "PassageFloor", middle, Vector3.new(1, 1, (length - 2) / 12), parent)
        else
            -- The level ends of the stairs, and what is around the lower one.
            local rest = THICK - 1
            local last = to * CFrame.new(0, 0, 1 + rest / 2)
            for _, at in { from * CFrame.new(0, 0, -1 - rest / 2), last } do
                -- (Plain, because the joints of the kit's floor would be squashed in so short a piece.)
                Build.part(
                    "PassageFloorEnd",
                    Vector3.new(DOOR_WIDE, 1, rest),
                    at * CFrame.new(0, -0.5, 0),
                    PAVING,
                    parent,
                    { material = Enum.Material.Slate, castShadow = false }
                )
            end
            local roof = Vector3.new(ROOF_WIDER, 1, rest / 12)
            kitPiece(SHELL, "PassageRoof", last * CFrame.new(0, DOOR_HIGH, 0), roof, parent)
            for _, sign in { -1, 1 } do
                kitPiece(
                    SHELL,
                    "PassageWall",
                    last * CFrame.new(sign * (DOOR_WIDE / 2 + 0.5), -5, 0) * CFrame.Angles(0, -sign * math.pi / 2, 0),
                    Vector3.new(rest / 12, 1, 1),
                    parent
                )
            end
        end
    end
    return to
end

-- The way in, with nothing behind it. Returns where you arrive, looking into the first room.
function DungeonBuild.landing(entry: CFrame, floor: number, parent: Instance): CFrame
    local folder = Build.folder("Landing", parent)
    local long = RoomPlan.Passage
    local from = entry * CFrame.new(0, 0, long)
    passage(from, long, 0, Color3.fromHex(DungeonPlaces.of(floor).glow), folder)
    stone(
        "LandingBack",
        Vector3.new(DOOR_WIDE + THICK * 2, DOOR_HIGH + 2, THICK),
        from * CFrame.new(0, DOOR_HIGH / 2, -THICK / 2),
        WALL,
        folder
    )
    if hasShell() then
        -- A gate that leads nowhere any more.
        kitPiece(SHELL, "Gate", from * CFrame.new(0, 0, -THICK - 0.2) * CFrame.Angles(0, math.pi, 0), nil, folder)
    end
    return from * CFrame.new(0, 3, -THICK - 5)
end

-- What stands in the room, piece by piece. Returns the stones over its doors, by the wall's yaw.
local function dress(plan: RoomPlan.Plan, entry: CFrame, glowing: Color3, folder: Instance): { [number]: BasePart }
    local marks: { [number]: BasePart } = {}
    local crane = Build.folder("Crane", folder)
    crane:SetAttribute("Entry", entry)
    crane:SetAttribute("Deep", plan.size.deep)
    local isThere = false
    for _, piece in plan.pieces do
        local size = Kit.size(piece.kit, PREFIX[piece.kit] .. piece.name)
        if size == nil then
            continue
        end
        local at = entry * CFrame.new(piece.x, piece.y, piece.z) * CFrame.Angles(0, math.rad(piece.yaw), 0)
        local isHalls = piece.kit == "HallsKit"
        if piece.againstWall and not isHalls then
            at *= CFrame.new(0, 0, size.Z / 2)
        end
        local parent = if piece.isCrane then crane else folder
        local scale = if piece.stretch ~= 1 then Vector3.new(piece.stretch, 1, 1) else nil
        local part = kitPiece(piece.kit, piece.name, at, scale, parent)
        isThere = isThere or piece.isCrane
        if part ~= nil and piece.hangs then
            CollectionService:AddTag(part, "DungeonSwing")
        end
        if piece.glows then
            local isDoor = piece.name == "DoorWall"
            local glow = kitGlow(piece.kit, piece.name, at, if isDoor then SHUT else glowing, parent)
            if glow ~= nil then
                if isDoor then
                    marks[piece.yaw] = glow
                elseif piece.hangs then
                    CollectionService:AddTag(glow, "DungeonSwing")
                end
                local given: { number }? = LAMPS[piece.name]
                if given ~= nil then
                    lamp(glow, glowing, given[1], given[2])
                end
            end
        end
        local solid = piece.solid
        if solid ~= nil then
            -- Up to the roof, so that nobody waits out a fight on top of it.
            local wide, deep = math.min(size.X, solid.wide), solid.deep
            if not isHalls then
                deep = math.min(size.Z, deep)
            end
            Build.part(
                "Solid",
                Vector3.new(wide, plan.size.high, deep),
                at * CFrame.new(0, plan.size.high / 2, if isHalls and piece.againstWall then deep / 2 else 0),
                Palette.Ink,
                folder,
                { transparency = 1, castShadow = false }
            )
        end
    end
    if isThere then
        CollectionService:AddTag(crane, "DungeonCrane")
    else
        crane:Destroy()
    end
    return marks
end

-- The river, and what is under it and at its edge. The bed is never hidden: no kit has it.
local WETS: { [RoomPlan.BoxKind]: boolean } = { Water = true, Bed = true, Kerb = true, Walk = true }
local HAS: { [RoomPlan.BoxKind]: string } = { Kerb = "Kerb_A", Walk = "Bridge" }
local function wetBox(kind: RoomPlan.BoxKind, size: Vector3, at: CFrame, parent: Instance)
    if kind == "Water" then
        local water = Build.part("Water", size, at, WATER, parent, {
            material = Enum.Material.Glass,
            transparency = 0.12,
            canCollide = false,
            castShadow = false,
        })
        water.Reflectance = 0.12
        water.CanQuery = false
        CollectionService:AddTag(water, "DungeonWater")
        return
    end
    local piece: string? = HAS[kind]
    local isHidden = piece ~= nil and Kit.has("HallsKit", PREFIX.HallsKit .. piece)
    Build.part(kind, size, at, if kind == "Bed" then WET else TRIM, parent, {
        material = Enum.Material.Slate,
        transparency = if isHidden then 1 else 0,
        castShadow = false,
    })
end

-- Light that comes down through the broken roof, from the lake over the halls. (Each screen draws
-- the light in the air: client HallsWater.)
local function skylight(at: CFrame, high: number, parent: Instance)
    local hole = Build.part("Skylight", Vector3.new(11, 0.2, 11), at * CFrame.new(0, 1.2, 0), SKY, parent, {
        material = Enum.Material.Neon,
        canCollide = false,
        castShadow = false,
    })
    hole.CanQuery = false
    local light = Instance.new("SpotLight")
    light.Face = Enum.NormalId.Bottom
    light.Angle = 34
    light.Range = 60
    light.Brightness = 2.6
    light.Color = SKY
    light.Parent = hole
    hole:SetAttribute("High", high)
    CollectionService:AddTag(hole, "DungeonSkylight")
end

-- The stone over a gate that you may open shows what waits behind it.
function DungeonBuild.sign(which: Gate, color: Color3)
    if which.mark ~= nil then
        which.mark.Color = color
    end
end

--[[
    Builds a room. `turns` is where its ways out lie: -1 left, 0 straight on, 1 right. From a boss
    room it goes down to the next floor. The gate behind you is open, and those ahead are shut.
]]
function DungeonBuild.room(
    entry: CFrame,
    name: string,
    floor: number,
    isBoss: boolean,
    turns: { number },
    random: Random,
    parent: Instance
): Room
    local folder = Build.folder(name, parent)
    local place = DungeonPlaces.of(floor)
    local metal, glowing = Color3.fromHex(place.metal), Color3.fromHex(place.glow)
    local plan = RoomPlan.make(isBoss, turns, place.theme, function()
        return random:NextNumber()
    end)
    local size = plan.size

    local hasChannel = place.theme == "Foundry" and Kit.has("FoundryKit", PREFIX.FoundryKit .. "Channel")
    for _, box in plan.boxes do
        local at = entry * CFrame.new(box.x, box.y, box.z)
        local measures = Vector3.new(box.wide, box.high, box.deep)
        if WETS[box.kind] then
            wetBox(box.kind, measures, at, folder)
            continue
        elseif box.kind ~= "Metal" then
            local color = if box.kind == "Wall" then WALL elseif box.kind == "Trim" then TRIM else FLOOR
            stone(box.kind, measures, at, color, folder)
            continue
        end
        local part = Build.part("Metal", measures, at, metal, folder, {
            material = if place.isGlowing then Enum.Material.Neon else Enum.Material.Glass,
            transparency = if hasChannel then 1 else 0,
            castShadow = false,
        })
        for _, share in { -0.3, 0.3 } do
            local holder = Instance.new("Attachment")
            holder.Position = Vector3.new(0, 3, share * size.deep)
            holder.Parent = part
            lamp(holder, metal, 32, if place.isGlowing then 1.3 else 0.8)
        end
    end
    for _, fall in plan.falls do
        -- (Each screen draws what falls there: client HallsWater.)
        local lip = Build.part(
            "Fall",
            Vector3.new(fall.wide, 0.2, 0.2),
            entry * CFrame.new(fall.x, fall.y, fall.z) * CFrame.Angles(0, math.rad(fall.yaw), 0),
            WATER,
            folder,
            { transparency = 1, canCollide = false, castShadow = false }
        )
        lip:SetAttribute("Way", Vector3.new(fall.aside, fall.foot - fall.y, fall.out))
        lip:SetAttribute("Splashes", fall.splashes)
        CollectionService:AddTag(lip, "DungeonFall")
    end
    if plan.light ~= nil then
        skylight(entry * CFrame.new(plan.light.x, size.high, plan.light.z), size.high, folder)
    end
    local marks = dress(plan, entry, glowing, folder)

    -- Out of the doors ahead.
    local exits: { Exit } = {}
    for _, turn in turns do
        local side = turn * size.wide / 2
        local ahead = if turn == 0 then -size.deep else -size.deep / 2
        local out = entry * CFrame.new(side, 0, ahead) * CFrame.Angles(0, -turn * math.pi / 2, 0)
        local long = if isBoss then RoomPlan.SteepPassage else RoomPlan.Passage
        table.insert(exits, {
            turn = turn,
            gate = gate(out * CFrame.new(0, 0, -GATE_IN), marks[0 - turn * 90], folder),
            nextEntry = passage(out, long, if isBoss then RoomPlan.SteepDown else 0, glowing, folder),
        })
    end
    -- (The front of a gate looks into the room.)
    local back = gate(entry * CFrame.new(0, 0, GATE_IN) * CFrame.Angles(0, math.pi, 0), marks[180], folder)
    DungeonBuild.move(back, true, 0)
    return {
        folder = folder,
        plan = plan,
        entry = entry,
        wide = size.wide,
        deep = size.deep,
        back = back,
        exits = exits,
    }
end

-- Whether a point is well inside the room, past its doorway.
function DungeonBuild.isInside(room: Room, point: Vector3): boolean
    local p = room.entry:PointToObjectSpace(point)
    return p.Z < -7 and p.Z > -room.deep and math.abs(p.X) < room.wide / 2 and p.Y > -4 and p.Y < 60
end

-- The nearest place to it on the empty floor, `margin` away from the scenery, as high as it is.
function DungeonBuild.clamp(room: Room, point: Vector3, margin: number): Vector3
    local p = room.entry:PointToObjectSpace(point)
    local x, z = RoomPlan.clamp(room.plan, p.X, p.Z, margin)
    return room.entry * Vector3.new(x, p.Y, z)
end

-- Places for so many things to choose from, side by side across the room, a little past its
-- middle. (In the middle of a boss's room stands the light that leads up.)
function DungeonBuild.choices(room: Room, count: number): { Vector3 }
    local list: { Vector3 } = {}
    for i = 1, count do
        table.insert(list, room.entry * Vector3.new((i - (count + 1) / 2) * 13, 0, -room.deep * 0.5 - 18))
    end
    return list
end

-- Places on the floor for so many machines, away from each other and from `from`.
function DungeonBuild.spots(room: Room, count: number, from: { Vector3 }, random: Random): { Vector3 }
    local side = room.plan.size.free / 2 - SPOT_SIDE
    local list: { Vector3 } = {}
    for _ = 1, count do
        local best, bestRoom = room.entry * Vector3.new(0, 0, -room.deep / 2), -1
        for _ = 1, 14 do
            local x = random:NextNumber(-side, side)
            local z = random:NextNumber(-room.plan.clear + SPOT_DOOR, -SPOT_DOOR)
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

local function doorStone(name: string, size: Vector3, at: CFrame, parent: Instance)
    Build.part(name, size, at, TRIM, parent, { material = Enum.Material.Slate })
end

--[[
    The door down, in the Lion's hall. `frame` stands on the floor against the wall and looks
    into the hall. The client gives it a prompt (tag "DungeonDoor") for whoever has beaten him.
]]
function DungeonBuild.door(frame: CFrame, parent: Instance)
    local folder = Build.folder("DungeonDoor", parent)
    for _, sign in { -1, 1 } do
        doorStone("DoorPost", Vector3.new(2.4, 13, 2.6), frame * CFrame.new(sign * 5.7, 6.5, -1.1), folder)
    end
    doorStone("DoorLintel", Vector3.new(16, 2.6, 3), frame * CFrame.new(0, 14.2, -1.2), folder)
    doorStone("DoorSill", Vector3.new(14, 0.5, 4), frame * CFrame.new(0, 0.25, -1.8), folder)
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
    lamp(glow, MOLTEN, 20, 1.4)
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
