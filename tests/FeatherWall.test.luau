--!strict

local FeatherWall = require("../src/shared/World/FeatherWall")
local Plan = require("../src/shared/World/SanctuaryPlan")
local Sanctuary = require("../src/shared/World/Sanctuary")
local SanctuarySongs = require("../src/shared/Config/SanctuarySongs")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

-- Whether a point of the wall is behind this piece, which is taken to be a plain rectangle.
local function covers(piece: FeatherWall.Piece, played: number, x: number, y: number, slack: number?): boolean
    local pose, size = FeatherWall.pose(piece, played), FeatherWall.sizes[piece.kind]
    local dx, dy = x - pose.x, y - pose.y
    local across = dx * math.cos(pose.roll) + dy * math.sin(pose.roll)
    local up = -dx * math.sin(pose.roll) + dy * math.cos(pose.roll)
    local room = slack or 0
    return math.abs(across) < size.wide / 2 - room and up < size.up - room and up > -size.down + room
end

test("It is 21 feathers and a lock, and every song moves some of it", function()
    assertEqual(#FeatherWall.pieces, 22, "pieces")
    assertEqual(#FeatherWall.seconds, #SanctuarySongs.songs, "a part for every song")
    local counts = { 0, 0, 0 }
    local names: { [string]: boolean } = {}
    for _, piece in FeatherWall.pieces do
        counts[piece.song] += 1
        assert(names[piece.name] == nil, `{piece.name} only once`)
        names[piece.name] = true
        assert(piece.from + piece.long <= 1, `{piece.name} gets there in time`)
        local before, after = FeatherWall.pose(piece, 0), FeatherWall.pose(piece, 1)
        assert(before.gone == 0 and after.gone == 1, `{piece.name} goes all the way`)
    end
    assertEqual(counts[1], 7, "the lock and the top row")
    assertEqual(counts[2], 7, "the middle row")
    assertEqual(counts[3], 8, "the long feathers")
end)

test("Shut, nothing shows between the feathers", function()
    local door = FeatherWall.Door
    for x = -FeatherWall.Half + 0.3, FeatherWall.Half - 0.3, 0.45 do
        for y = 0.2, door.point, 0.45 do
            local hidden = false
            for _, piece in FeatherWall.pieces do
                hidden = hidden or covers(piece, 0, x, y)
            end
            assert(hidden, `a gap at {x}, {y}`)
        end
    end
end)

test("After two songs the doorway is still shut; after the third it is clear", function()
    local door = FeatherWall.Door
    for _, last in { 0, 1 } do
        for x = -door.wide / 2 + 0.2, door.wide / 2 - 0.2, 0.4 do
            for y = 0.2, door.sides - 0.2, 0.4 do
                local behind = nil
                for _, piece in FeatherWall.pieces do
                    -- (Between the middle two there is a crack as thin as a hair.)
                    if covers(piece, if piece.song == 3 then last else 1, x, y, -0.03) then
                        behind = piece.name
                    end
                end
                assert((behind == nil) == (last == 1), `{x}, {y} with the last song at {last}: {behind or "nothing"}`)
            end
        end
    end
end)

test("You can only walk through once there is room for you", function()
    for _, piece in FeatherWall.pieces do
        local played = if piece.song == 3 then FeatherWall.OpenAt else 1
        for x = -3, 3, 0.5 do
            for y = 0.5, 7, 0.5 do
                assert(not covers(piece, played, x, y), `{piece.name} is still at {x}, {y}`)
            end
        end
    end
end)

test("No two feathers of a row go through each other", function()
    for i, a in FeatherWall.pieces do
        for k = i + 1, #FeatherWall.pieces do
            local b = FeatherWall.pieces[k]
            if math.abs(a.z - b.z) >= FeatherWall.Thick or a.kind == "Lock" or b.kind == "Lock" then
                continue
            end
            for step = 0, 20 do
                local played = step / 20
                local pose, size = FeatherWall.pose(a, played), FeatherWall.sizes[a.kind]
                for across = -1, 1, 0.25 do
                    for down = -1, 1, 0.1 do
                        local u = across * (size.wide / 2 - 0.2)
                        local v = if down > 0 then down * size.up else down * size.down
                        local x = pose.x + u * math.cos(pose.roll) - v * math.sin(pose.roll)
                        local y = pose.y + u * math.sin(pose.roll) + v * math.cos(pose.roll)
                        local through = covers(b, if b.song == a.song then played else 0, x, y, 0.2)
                        assert(not through, `{a.name} is in {b.name} at {played}`)
                    end
                end
            end
        end
    end
end)

test("Every feather moves smoothly, and stays between the piers", function()
    for _, piece in FeatherWall.pieces do
        local last = FeatherWall.pose(piece, 0)
        local frames = math.floor(FeatherWall.seconds[piece.song] * 60)
        for i = 1, frames do
            local now = FeatherWall.pose(piece, i / frames)
            assert(math.abs(now.x - last.x) + math.abs(now.y - last.y) < 0.12, `{piece.name} jumps`)
            assert(math.abs(now.roll - last.roll) < 0.05, `{piece.name} spins`)
            last = now
        end
        local half = FeatherWall.sizes[piece.kind].wide / 2
        assert(math.abs(last.x) + half < Plan.pier.from + 2, `{piece.name} is out over the pier`)
    end
end)

test("The plan: beds, pools, lamps and trees are all on the floor", function()
    local function onFloor(x: number, z: number, what: string)
        assert(math.abs(x) < Plan.reach(z), `{what} at {x}, {z} is off the floor, which reaches {Plan.reach(z)}`)
    end
    for _, list in { Plan.bedFront, Plan.pool } do
        for _, at in list do
            onFloor(at.x, at.z, "a corner")
        end
    end
    for _, line in Plan.soil do
        for _, at in line do
            onFloor(at.x, at.z, "the soil")
        end
    end
    for _, tree in Plan.trees do
        onFloor(tree.x, tree.z, "a tree")
    end
    for _, lamp in Plan.lamps do
        onFloor(lamp.x, lamp.z, "a lamp")
    end
    onFloor(0, Sanctuary.ArriveZ, "you")
    onFloor(6, Sanctuary.GateZ, "the gate")
end)

test("The plan: the way to the crystal and to the wall is clear", function()
    local half = Plan.way.half
    for _, at in Plan.pool do
        assert(at.x > half + 2, "the pool is beside the way")
    end
    for _, lamp in Plan.lamps do
        assert(math.abs(lamp.x) - Plan.LampFoot * lamp.size / 2 > half + 1, "and so are the lamps")
    end
    assert(Sanctuary.ArriveZ < Plan.way.from and Sanctuary.GateZ > Sanctuary.ArriveZ + 13, "room for the camera")
    assert(Sanctuary.EchoZ < Plan.room.front and Sanctuary.EchoZ > Plan.room.back + 3, "Echo is in the room")
    assertEqual(Sanctuary.WallZ + FeatherWall.Door.back, Plan.room.front, "the room begins behind the doorway")
end)

test("The soil: its lines lie side by side, and you can climb all of it", function()
    local first = Plan.soil[1]
    for i, line in Plan.soil do
        assertEqual(#line, #first, `points of line {i}`)
        local inner = Plan.soil[i - 1]
        for k, at in line do
            assert(at.y >= first[k].y, `line {i}, point {k} is lower than the kerb's side`)
            if inner ~= nil then
                local across = math.sqrt((at.x - inner[k].x) ^ 2 + (at.z - inner[k].z) ^ 2)
                assert(across > 0.1 and at.y - inner[k].y < across, `line {i}, point {k} is too steep`)
            end
        end
    end
end)

test("Where the water runs over, the floor is open and its bed goes down to the edge", function()
    local bed, channel = Plan.notch.bed, Plan.channel
    assertEqual(bed[1].z, Plan.notch.from, "from where the floor is cut away")
    for i, at in bed do
        assert(i == 1 or (at.y < bed[i - 1].y and at.z > bed[i - 1].z), `on down at {i}`)
        assert(at.x - channel.wide / 2 > Plan.notch.near and at.x + channel.wide / 2 < Plan.notch.far, "in the gap")
    end
    -- What keeps you on the floor crosses it before the water falls.
    for i = 2, #Plan.edge do
        local a, b, x = Plan.edge[i], Plan.edge[i - 1], bed[#bed].x
        if (a.x - x) * (b.x - x) <= 0 and a.z > 60 then
            local z = a.z + (b.z - a.z) * (x - a.x) / (b.x - a.x)
            assert(z < Plan.fall.z - 1, "you can't go over it yourself")
        end
    end
end)

test("The slabs inside the short feathers stand behind the feet of the great ones", function()
    assertEqual(#Plan.behind, 2 * #Plan.wings, "two for each gap")
    for i, slab in Plan.behind do
        local right, up, at = slab.right, slab.up, slab.at
        assert(math.abs(right[1] * up[1] + right[2] * up[3]) < 0.01, `slab {i} is square`)
        assert(math.abs(right[1] ^ 2 + right[2] ^ 2 - 1) < 0.01, `slab {i}: right`)
        assert(math.abs(up[1] ^ 2 + up[2] ^ 2 + up[3] ^ 2 - 1) < 0.01, `slab {i}: up`)
        -- It leans out, away from the crystal.
        assert(up[1] * at[1] + up[3] * at[3] > 0, `slab {i} leans the wrong way`)
        local foot = Plan.wings[(i - 1) % #Plan.wings + 1]
        local x, z = (foot.a.x + foot.b.x) / 2, (foot.a.z + foot.b.z) / 2
        assert(at[1] ^ 2 + at[3] ^ 2 > 0.9 * (x * x + z * z), `slab {i} stands in the garden`)
    end
end)

test("Nothing you can walk to is outside the edge", function()
    -- The edge goes all the way round: each piece of it begins where the last one ended.
    local edge = Plan.edge
    assert(edge[1].x <= Plan.pier.to and edge[1].z > Plan.pier.back, "from the pier")
    assertEqual(edge[#edge].x, 0, "to the middle of the front")
    for _, at in edge do
        assert(at.x <= Plan.reach(at.z) + 0.5, `the edge at {at.x}, {at.z} is over the floor`)
    end
end)

TestHelpers.finish("FeatherWall")
