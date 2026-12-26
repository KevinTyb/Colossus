--!strict

--[[
    The sanctuary (M4, docs 18-Echo.md): the place at the top of the stairs of light, far from
    the valley. Great wings of pale stone folded round a garden above the clouds, in the morning
    sun, and nothing in it like anywhere else: Kevin's calls (26 Dec 2026).

    The art is ServerStorage.Art.Sanctuary, every piece built where it stands in the sanctuary's
    own frame. Shared/World/SanctuaryPlan says where everything is, and what you bump into is
    built from that, unseen. Without the art the same blocks can be seen, with a few more, as a
    stand-in. The tags are the same for both:
    - "SanctuaryFloor": the crystal's place on the floor, in the sanctuary's own frame
      (Shared/World/Sanctuary).
    - "SanctuaryEntry": where a player opens their eyes, facing the crystal.
    - "SanctuaryExit": the gate behind them, back down to the temple.
    - "SanctuaryEcho": the perch in the room behind the wall.
    - "EchoWriting": her letter, on the floor before it (World/EchoWritings).

    What each player's own screen draws and moves (client SanctuaryController): the crystal,
    the feathers of the wall, Echo, the clouds, and the light on the water. This leaves room
    for them.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeatherWall = require(ReplicatedStorage.Shared.World.FeatherWall)
local Plan = require(ReplicatedStorage.Shared.World.SanctuaryPlan)
local Sanctuary = require(ReplicatedStorage.Shared.World.Sanctuary)

local Build = require(script.Parent.Build)
local EchoWritings = require(script.Parent.EchoWritings)
local Kit = require(script.Parent.Kit)

local KIT = "Sanctuary"
local PREFIX = "VV_SN_"
-- One piece that belongs at +Z: it says whether the importer has turned the kit half round.
local GATE = PREFIX .. "BackGate"
local WATER_PREFIX = PREFIX .. "Water_"
-- Stone that the camera must not go behind: it only minds what it can see and bump into.
local WALLS = { PREFIX .. "Wing_", PREFIX .. "WallFrame", PREFIX .. "Room" }

local hex = Color3.fromHex
local IVORY = hex("#F5EEE2")
local IVORY_SHADE = hex("#E4D6CB")
local ROSE = hex("#E9CFC6")
local GOLD = hex("#E3B75E")
local LIGHT = hex("#FFE7B0")
local WATER, FALLING = hex("#9DB9DC"), hex("#EAF1FA")
local EARTH = hex("#C6CDB0")
local BARK = hex("#D8CCC0")
-- The room behind the wall: nobody has been in it for a hundred years.
-- Cool light falls into it.
local DUSTY = hex("#ABA6B0")
local ROOM_LIGHT = hex("#E6E4F2")
local PETALS: { [string]: Color3 } = { Blush = hex("#F6CDD2"), Honey = hex("#F8E1A9"), Pearl = hex("#FBF6F0") }

local WATER_CLEAR = 0.3
local FALL_CLEAR = 0.45

local MARBLE = Enum.Material.Marble
local UP = Vector3.yAxis
local FLOOR_THICK = 4
local SOIL_THICK = 1
-- How deep the stone under it goes, into the clouds.
local DEEP = 90
-- The unseen walls that keep you on it, and how high the great feathers are solid.
local EDGE_HIGH = 44

local SanctuaryBuild = {}

local origin = CFrame.new(Sanctuary.X, Sanctuary.Y, Sanctuary.Z)

-- Where it is built, and whether its blocks are what you see.
type Site = { folder: Instance, seen: boolean }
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

local function hide(part: BasePart)
    part.Transparency = 1
    part.CastShadow = false
    part.CanTouch = false
end

-- What you bump into; seen only while the art isn't in the place.
local function solid(site: Site, name: string, size: Vector3, at: CFrame, color: Color3)
    local part = block(name, size, at, color, site.folder)
    if not site.seen then
        hide(part)
    end
end

-- Never seen.
local function unseen(site: Site, name: string, size: Vector3, at: CFrame)
    hide(block(name, size, at, IVORY, site.folder))
end

local function mark(site: Site, name: string, size: Vector3, at: CFrame)
    local part = block(name, size, at, IVORY, site.folder, { solid = false })
    hide(part)
    part.CanQuery = false
    CollectionService:AddTag(part, name)
end

local function lamp(site: Site, at: CFrame, range: number, brightness: number)
    local part = block("Lamp", Vector3.one, at, LIGHT, site.folder, { solid = false })
    hide(part)
    part.CanQuery = false
    local light = Instance.new("PointLight")
    light.Color = LIGHT
    light.Range = range
    light.Brightness = brightness
    light.Shadows = false
    light.Parent = part
end

-- What stands on the right, and then the same on the left.
local function bothSides(does: (side: number) -> ())
    does(1)
    does(-1)
end

local function on(point: Plan.Point, side: number, y: number): Vector3
    return Vector3.new(side * point.x, y, point.z)
end

-- A box along the floor from `a` to `b`: how thick, from how low to how high.
local function along(a: Vector3, b: Vector3, thick: number, from: number, to: number): (Vector3, CFrame)
    local p, q = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
    local size = Vector3.new(thick, to - from, (q - p).Magnitude)
    return size, CFrame.lookAt(p:Lerp(q, 0.5), q) * CFrame.new(0, (from + to) / 2, 0)
end

-- A sloping slab whose top goes from the line a1-a2 to the line b1-b2.
local function slope(a1: Vector3, a2: Vector3, b1: Vector3, b2: Vector3, thick: number): (Vector3, CFrame)
    local a, b = a1:Lerp(a2, 0.5), b1:Lerp(b2, 0.5)
    local across = ((a2 - a1) + (b2 - b1)) / 2
    local wide = math.max((a2 - a1).Magnitude, (b2 - b1).Magnitude)
    local right = across.Unit
    local up = right:Cross(b - a)
    if up.Y < 0 then
        up = -up
    end
    up = up.Unit
    local at = CFrame.fromMatrix(a:Lerp(b, 0.5) - up * thick / 2, right, up)
    return Vector3.new(wide, thick, (b - a).Magnitude), at
end

-- A flat three-cornered piece of ground, made of the two wedges that meet under its longest
-- side's height: exactly these corners, and stone `thick` under them.
local function triangle(site: Site, name: string, a: Vector3, b: Vector3, c: Vector3, color: Color3)
    -- `a` is the corner across from the longest side.
    if (a - b).Magnitude > (b - c).Magnitude and (a - b).Magnitude >= (a - c).Magnitude then
        a, c = c, a
    elseif (a - c).Magnitude > (b - c).Magnitude then
        a, b = b, a
    end
    local long = (c - b).Unit
    local foot = b + long * (a - b):Dot(long)
    local high = (a - foot).Magnitude
    if high < 0.05 then
        return
    end
    local up = (a - foot) / high
    local under = long:Cross(up)
    if under.Y > 0 then
        under = -under
    end
    for _, corner in { b, c } do
        local reach = (corner - foot).Magnitude
        if reach < 0.05 then
            continue
        end
        -- A wedge is highest at its back (+Z).
        local back = (foot - corner) / reach
        local wedge = Instance.new("WedgePart")
        wedge.Name = `VV_Sanctuary_{name}`
        wedge.Anchored = true
        wedge.Material = Enum.Material.Grass
        wedge.Color = color
        wedge.Size = Vector3.new(SOIL_THICK, high, reach)
        wedge.CFrame = origin * CFrame.fromMatrix((a + corner) / 2 + under * SOIL_THICK / 2, up:Cross(back), up, back)
        if not site.seen then
            hide(wedge)
        end
        wedge.Parent = site.folder
    end
end

local function buildFloor(site: Site)
    local first, last = Plan.floor[1].z, 0
    for _, at in Plan.floor do
        last = math.max(last, at.z)
    end
    local long = last - first
    -- (Slabs under all of it, wider than it is: the edge keeps you on what you can see. The
    -- floor is cut away where the two channels run over.)
    local notch = Plan.notch
    local function ground(left: number, right: number, near: number, far: number)
        local size = Vector3.new(right - left, FLOOR_THICK, far - near)
        unseen(site, "Ground", size, CFrame.new((left + right) / 2, -FLOOR_THICK / 2, (near + far) / 2))
    end
    ground(-76, 76, first - 3, notch.from)
    ground(-notch.near, notch.near, notch.from, last + 3)
    ground(notch.far, 76, notch.from, last + 3)
    ground(-76, -notch.far, notch.from, last + 3)
    local way, arrival = Plan.way, Plan.arrival
    solid(
        site,
        "Way",
        Vector3.new(way.half * 2, 1, way.from - way.to),
        CFrame.new(0, way.high - 0.5, (way.from + way.to) / 2),
        ROSE
    )
    solid(
        site,
        "Arrival",
        Vector3.new(arrival.half * 2, 1, arrival.from - arrival.to),
        CFrame.new(0, arrival.high - 0.5, (arrival.from + arrival.to) / 2),
        IVORY
    )
    for _, step in Plan.dais do
        solid(
            site,
            "Dais",
            Vector3.new(step.x * 2, step.high + 0.5, step.z * 2),
            CFrame.new(0, (step.high - 0.5) / 2, 0),
            IVORY
        )
    end
    if not site.seen then
        return
    end
    -- In strips, as wide as the floor is there, and the stone under it.
    local STRIPS = 22
    local each = long / STRIPS
    for i = 1, STRIPS do
        local z = first + (i - 0.5) * each
        local reach = Plan.reach(z)
        local function piece(left: number, right: number)
            local size = Vector3.new(right - left, FLOOR_THICK, each)
            local at = CFrame.new((left + right) / 2, -FLOOR_THICK / 2, z)
            block("Floor", size, at, IVORY, site.folder, { solid = false })
        end
        if z < notch.from then
            piece(-reach, reach)
        else
            local near = math.min(reach, notch.near)
            piece(-near, near)
            if reach > notch.far then
                piece(notch.far, reach)
                piece(-reach, -notch.far)
            end
        end
        local deep = DEEP * (0.4 + 0.6 * math.sin(math.pi * i / (STRIPS + 1)))
        block(
            "Under",
            Vector3.new(reach * 1.5, deep, each),
            CFrame.new(0, -FLOOR_THICK - deep / 2, z),
            if i % 2 == 0 then IVORY_SHADE else ROSE,
            site.folder,
            { solid = false }
        )
    end
end

-- The beds: a kerb, and the soil behind it, which you can climb up on.
local function buildBeds(site: Site)
    local kerb, soil = Plan.Kerb, Plan.soil
    bothSides(function(side: number)
        for i = 1, #Plan.bedFront - 1 do
            local f1, f2 = on(Plan.bedFront[i], side, 0), on(Plan.bedFront[i + 1], side, 0)
            -- Its front is the line itself: the stone lies behind it.
            local back = UP:Cross(f2 - f1).Unit * side * kerb.deep / 2
            local size, at = along(f1 + back, f2 + back, kerb.deep, -1, kerb.high)
            solid(site, "Kerb", size + Vector3.new(0, 0, 0.6), at, IVORY)
        end
        local function spot(line: number, i: number): Vector3
            local at = soil[line][i]
            return Vector3.new(side * at.x, at.y, at.z)
        end
        for line = 1, #soil - 1 do
            for i = 1, #soil[line] - 1 do
                local a, b, c, d = spot(line, i), spot(line, i + 1), spot(line + 1, i + 1), spot(line + 1, i)
                -- Folded along the shorter way across, as in the model.
                if (c - a).Magnitude <= (d - b).Magnitude then
                    triangle(site, "Soil", a, b, c, EARTH)
                    triangle(site, "Soil", a, c, d, EARTH)
                else
                    triangle(site, "Soil", a, b, d, EARTH)
                    triangle(site, "Soil", b, c, d, EARTH)
                end
            end
        end
    end)
end

local function buildPools(site: Site)
    local kerb, channel = Plan.PoolKerb, Plan.channel
    bothSides(function(side: number)
        for i = 1, #Plan.pool - 1 do
            local a, b = on(Plan.pool[i], side, 0), on(Plan.pool[i + 1], side, 0)
            -- (The line is its outside.)
            local inwards = (b - a):Cross(Vector3.yAxis).Unit * side * kerb.deep / 2
            local size, at = along(a + inwards, b + inwards, kerb.deep, -1, kerb.high)
            solid(site, "PoolKerb", size + Vector3.new(0, 0, 0.5), at, IVORY)
        end
        -- The channel, with the stone on the outside of its two lines.
        for i, line in channel.sides do
            local a, b = on(line[1], side, 0), on(line[2], side, 0)
            local out = UP:Cross(b - a).Unit * (if i == 1 then -side else side) * kerb.deep / 2
            local size, at = along(a + out, b + out, kerb.deep, -FLOOR_THICK, kerb.high)
            solid(site, "PoolKerb", size, at, IVORY)
        end
        -- Where it runs over: its bed, which goes down to the edge, a kerb on each side, and the
        -- floor beside them.
        local bed = Plan.notch.bed
        local function spot(i: number): Vector3
            return Vector3.new(side * bed[i].x, bed[i].y, bed[i].z)
        end
        local start, over = spot(1), spot(#bed)
        local across = UP:Cross(over - start).Unit
        for i = 1, #bed - 1 do
            local p, q = spot(i), spot(i + 1)
            local function strip(from: number, to: number, high: number, thick: number): (Vector3, CFrame)
                local near, far = across * from + UP * high, across * to + UP * high
                return slope(p + near, p + far, q + near, q + far, thick)
            end
            local half = channel.wide / 2
            local size, at = strip(-half, half, 0, 1.5)
            solid(site, "ChannelBed", size, at, IVORY)
            if site.seen then
                local wet, wetAt = strip(-half, half, 0.55, 0.4)
                block(
                    "Water",
                    wet,
                    wetAt,
                    WATER,
                    site.folder,
                    { material = Enum.Material.Glass, solid = false, clear = WATER_CLEAR }
                )
            end
            for _, way in { -1, 1 } do
                local kerbSize, kerbAt = strip(way * half, way * (half + kerb.deep), kerb.high, FLOOR_THICK)
                solid(site, "PoolKerb", kerbSize, kerbAt, IVORY)
            end
        end
        for _, way in { -1, 1 } do
            local out = across * way * (channel.wide / 2 + kerb.deep + 1.5)
            local size, at = along(start + out, over + out, 3, -FLOOR_THICK, 0)
            unseen(site, "Ground", size + Vector3.new(0, 0, 2), at)
        end
        -- (Its water is a block to walk through, not to stand on.)
        if site.seen then
            local head = on(channel.sides[1][1], side, 0):Lerp(on(channel.sides[2][1], side, 0), 0.5)
            local size, at = along(head, start, channel.wide, 0, Plan.WaterHigh)
            block(
                "Water",
                size,
                at,
                WATER,
                site.folder,
                { material = Enum.Material.Glass, solid = false, clear = WATER_CLEAR }
            )
            for i = 1, 7 do
                local near, far = Plan.pool[i], Plan.pool[#Plan.pool + 1 - i]
                local near2, far2 = Plan.pool[i + 1], Plan.pool[#Plan.pool - i]
                local a, b =
                    on(near, side, 0):Lerp(on(near2, side, 0), 0.5), on(far, side, 0):Lerp(on(far2, side, 0), 0.5)
                local long = (on(near2, side, 0) - on(near, side, 0)).Magnitude
                block(
                    "Water",
                    Vector3.new(long, Plan.WaterHigh, (b - a).Magnitude),
                    CFrame.lookAt(a:Lerp(b, 0.5), b) * CFrame.new(0, Plan.WaterHigh / 2, 0),
                    WATER,
                    site.folder,
                    { material = Enum.Material.Glass, solid = false, clear = WATER_CLEAR }
                )
            end
        end
    end)
end

-- The wall's stone: its piers, what is behind the feathers, and the hood over them. The
-- feathers themselves are each player's own, and so is what bars the doorway.
local function buildWall(site: Site)
    local z = Sanctuary.WallZ
    local pier, door, half = Plan.pier, FeatherWall.Door, FeatherWall.Half
    local front, back = z + 0.4, z + door.back
    local beside = half - door.wide / 2
    bothSides(function(side: number)
        solid(
            site,
            "Pier",
            Vector3.new(pier.to - pier.from, pier.high, pier.front - pier.back),
            CFrame.new(side * (pier.from + pier.to) / 2, pier.high / 2, (pier.front + pier.back) / 2),
            IVORY
        )
        -- (The feathers are in front of this: only its back half can be seen.)
        solid(
            site,
            "WallBack",
            Vector3.new(beside, pier.high, door.front - door.back),
            CFrame.new(side * (door.wide / 2 + beside / 2), pier.high / 2, z + (door.front + door.back) / 2),
            IVORY_SHADE
        )
        unseen(
            site,
            "WallFront",
            Vector3.new(beside, pier.high, front - back),
            CFrame.new(side * (door.wide / 2 + beside / 2), pier.high / 2, (front + back) / 2)
        )
    end)
    local over = (door.sides + door.point) / 2
    solid(
        site,
        "WallOver",
        Vector3.new(door.wide, pier.high - over, door.front - door.back),
        CFrame.new(0, (pier.high + over) / 2, z + (door.front + door.back) / 2),
        IVORY_SHADE
    )
    if site.seen then
        block(
            "Hood",
            Vector3.new(half * 2, 2.6, 8),
            CFrame.new(0, 26.4, z + 0.6),
            IVORY,
            site.folder,
            { solid = false }
        )
        block("HoodEdge", Vector3.new(half * 2 + 0.4, 0.5, 8.4), CFrame.new(0, 25, z + 0.6), GOLD, site.folder, {
            material = Enum.Material.SmoothPlastic,
            solid = false,
        })
    end
end

-- The small dusty room behind it.
local function buildRoom(site: Site)
    local room = Plan.room
    local long, middle = room.front - room.back, (room.front + room.back) / 2
    bothSides(function(side: number)
        solid(
            site,
            "RoomSide",
            Vector3.new(2, room.high, long),
            CFrame.new(side * (room.half + 1), room.high / 2, middle),
            DUSTY
        )
    end)
    local wide = room.half * 2 + 4
    solid(site, "RoomBack", Vector3.new(wide, room.high, 2), CFrame.new(0, room.high / 2, room.back - 1), DUSTY)
    solid(site, "RoomTop", Vector3.new(wide, 2, long + 2), CFrame.new(0, room.high + 1, middle - 1), DUSTY)
    -- Light falls on the perch from a gap in the top.
    local gap = block(
        "RoomLight",
        Vector3.new(4, 0.3, 4),
        CFrame.new(0, room.high - 0.1, Sanctuary.EchoZ),
        ROOM_LIGHT,
        site.folder,
        {
            material = Enum.Material.Neon,
            solid = false,
            shadow = false,
        }
    )
    if not site.seen then
        hide(gap)
    end
    local spot = Instance.new("SpotLight")
    spot.Face = Enum.NormalId.Bottom
    spot.Angle = 70
    spot.Range = 26
    spot.Brightness = 3
    spot.Color = ROOM_LIGHT
    spot.Parent = gap
end

-- The great feathers round it all: their feet, which you can walk up to, and an unseen wall
-- from each to the next.
local function buildWings(site: Site)
    bothSides(function(side: number)
        for i, foot in Plan.wings do
            local a, b = on(foot.a, side, 0), on(foot.b, side, 0)
            local size, at = along(a, b, foot.thick, -5, EDGE_HIGH)
            if not site.seen then
                unseen(site, "Wing", size, at)
                continue
            end
            -- Tall behind the wall, and lower towards the front; leaning out a little.
            local high = 96 - 4.6 * i
            local lean = CFrame.Angles(0, 0, math.rad(6))
            if at.RightVector.X * side > 0 then
                lean = lean:Inverse()
            end
            local stands = at * CFrame.new(0, -size.Y / 2, 0) * lean
            local color = IVORY:Lerp(ROSE, (i % 3) / 2)
            block(
                "Wing",
                Vector3.new(foot.thick * 0.6, high, size.Z),
                stands * CFrame.new(0, high / 2, 0),
                color,
                site.folder
            )
            block(
                "WingShaft",
                Vector3.new(foot.thick * 0.75, high * 0.96, 0.8),
                stands * CFrame.new(0, high / 2, 0),
                GOLD,
                site.folder,
                { material = Enum.Material.SmoothPlastic, solid = false }
            )
        end
        -- The camera only stops at what can be seen. The short feathers behind the gaps are part
        -- of a piece too big to bump into, so there is a slab of stone inside each of them.
        if not site.seen then
            for _, slab in Plan.behind do
                local at, size, right, up = slab.at, slab.size, slab.right, slab.up
                block(
                    "WingBehind",
                    -- (A little smaller than the hole it is in, or it would show through.)
                    Vector3.new(size[1] - 0.3, size[2] - 0.3, size[3] - 0.2),
                    CFrame.fromMatrix(
                        Vector3.new(side * at[1], at[2], at[3]),
                        Vector3.new(right[1], 0, side * right[2]),
                        Vector3.new(side * up[1], up[2], up[3])
                    ),
                    IVORY_SHADE,
                    site.folder,
                    { shadow = false }
                )
            end
        end
        for i = 1, #Plan.edge - 1 do
            local a, b = on(Plan.edge[i], side, 0), on(Plan.edge[i + 1], side, 0)
            local size, at = along(a, b, 1, -2, EDGE_HIGH)
            unseen(site, "Edge", size + Vector3.new(0, 0, 1), at)
        end
    end)
end

local function buildGarden(site: Site)
    for i, tree in Plan.trees do
        local s = tree.size
        local at = CFrame.new(tree.x, 0, tree.z) * CFrame.Angles(0, i * 2.4, 0)
        solid(site, "Trunk", Vector3.new(0.9 * s, 13 * s, 0.9 * s), at * CFrame.new(0, 6.5 * s, 0), BARK)
        if not site.seen then
            continue
        end
        local petals = PETALS[tree.color]
        for k = 0, 3 do
            local size = Vector3.new(9 - k, 3.4, 7 + k) * s
            local turn = CFrame.Angles(0.12 * k, k * 1.1, 0.1)
            local out = CFrame.new((k % 2 * 3 - 1.5) * s, (11 + 2.2 * k) * s, (k // 2 * 3 - 1.5) * s)
            block(
                "Blossom",
                size,
                at * out * turn,
                petals,
                site.folder,
                { material = Enum.Material.Grass, solid = false }
            )
        end
    end
    for _, stand in Plan.lamps do
        local s = stand.size
        local foot, high = Plan.LampFoot * s, Plan.LampHigh * s
        solid(site, "LampFoot", Vector3.new(foot, high, foot), CFrame.new(stand.x, high / 2, stand.z), IVORY)
        lamp(site, CFrame.new(stand.x, high + 0.6 * s, stand.z), 20 * s, 1.1)
        if site.seen then
            local flame = Vector3.new(0.8, 2, 0.8) * s
            local glow = CFrame.new(stand.x, high + s, stand.z) * CFrame.Angles(0, math.pi / 4, 0)
            block("LampLight", flame, glow, LIGHT, site.folder, {
                material = Enum.Material.Neon,
                solid = false,
                shadow = false,
            })
        end
    end
end

-- The way back: two feathers that lean together, and nothing between them, so that the camera
-- behind you can look through.
local function buildGate(site: Site)
    local z = Sanctuary.GateZ
    bothSides(function(side: number)
        solid(site, "GateFoot", Vector3.new(1.8, 8, 2), CFrame.new(side * 5.4, 4, z), IVORY)
        if site.seen then
            local foot, tip = Vector3.new(side * 5.4, 0, z), Vector3.new(side * 0.6, 17, z)
            local lean = CFrame.lookAt(foot:Lerp(tip, 0.5), tip, Vector3.zAxis)
            block("Gate", Vector3.new(1.6, 1.6, (tip - foot).Magnitude), lean, IVORY, site.folder, { solid = false })
        end
    end)
end

local function buildMarks(site: Site)
    mark(site, "SanctuaryFloor", Vector3.one, CFrame.identity)
    mark(site, "SanctuaryEntry", Vector3.one, CFrame.new(0, 3.2, Sanctuary.ArriveZ))
    mark(site, "SanctuaryExit", Vector3.new(9, 12, 1.5), CFrame.new(0, 6, Sanctuary.GateZ))
    mark(site, "SanctuaryEcho", Vector3.new(3, 6, 3), CFrame.new(0, 3, Sanctuary.EchoZ))
    EchoWritings.place("Letter", origin * CFrame.new(0, 0, Sanctuary.EchoZ + 4), site.folder, 1.15)
end

local function isWall(name: string): boolean
    for _, prefix in WALLS do
        if string.sub(name, 1, #prefix) == prefix then
            return true
        end
    end
    return false
end

local function placeArt(site: Site)
    local gate = Kit.middle(KIT, GATE)
    local at = if gate ~= nil and gate.Z < 0 then origin * CFrame.Angles(0, math.pi, 0) else origin
    for _, name in Kit.findAll(KIT, PREFIX) do
        local part = Kit.place(KIT, name, name, at, nil, site.folder)
        if part == nil then
            continue
        end
        local wall = isWall(name) and string.sub(name, -5) ~= "_Glow"
        part.CanCollide = wall
        part.CanQuery = wall
        part.CanTouch = false
        if string.sub(name, -5) == "_Glow" then
            part.CastShadow = false
            part.Material = Enum.Material.Neon
            part.Color = LIGHT
        elseif string.sub(name, 1, #WATER_PREFIX) == WATER_PREFIX then
            part.CastShadow = false
            if string.find(name, "Lip", 1, true) ~= nil then
                -- Painted foam that fades out: this much makes its soft edges soft.
                part.Transparency = 0.02
            elseif string.find(name, "Fall", 1, true) ~= nil then
                -- The body of the fall. What runs down it is each player's own.
                part.Material = Enum.Material.SmoothPlastic
                part.Color = FALLING
                part.Transparency = FALL_CLEAR
            else
                part.Material = Enum.Material.Glass
                part.Color = WATER
                part.Transparency = WATER_CLEAR
            end
        end
    end
end

function SanctuaryBuild.build(parent: Instance): Model
    local folder = Instance.new("Model")
    folder.Name = "Sanctuary"
    -- With streaming on it is sent whole to whoever goes there (SanctuaryService), and to
    -- nobody else.
    folder.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
    folder:AddTag("SanctuaryField")
    folder.Parent = parent
    local site: Site = { folder = folder, seen = not Kit.has(KIT, GATE) }
    if not site.seen then
        placeArt(site)
    end
    buildFloor(site)
    buildBeds(site)
    buildPools(site)
    buildWall(site)
    buildRoom(site)
    buildWings(site)
    buildGarden(site)
    buildGate(site)
    buildMarks(site)
    return folder
end

return SanctuaryBuild
