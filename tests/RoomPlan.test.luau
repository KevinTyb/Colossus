--!strict

local Dungeon = require("../src/shared/Dungeon/Dungeon")
local RoomPlan = require("../src/shared/Dungeon/RoomPlan")
local Ways = require("../src/shared/Dungeon/Ways")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local THEMES: { RoomPlan.Theme } = { "Foundry", "Drowned", "Giants" }

local function rolls(seed: number): () -> number
    local state = seed
    return function()
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end
end

-- The ways out of a room: one, or for an ordinary room also two to choose from.
local ONE: { { number } } = { { -1 }, { 0 }, { 1 } }
local TWO: { { number } } = { { -1 }, { 0 }, { 1 }, { 0, -1 }, { 0, 1 } }

-- Every kind of room there can be, a few times over: its plan, whether it is a boss's, the side
-- a way out lies at (0: none), what it is in words, and how many ways out it has.
local function each(visit: (RoomPlan.Plan, boolean, number, string, number) -> ())
    for _, theme: RoomPlan.Theme in THEMES do
        for _, isBoss in { false, true } do
            local ways: { { number } } = if isBoss then ONE else TWO
            for _, turns: { number } in ways do
                local side = turns[#turns]
                for seed = 1, 12 do
                    local plan = RoomPlan.make(isBoss, turns, theme, rolls(seed * 7919))
                    local what = `{theme}, boss {isBoss}, ways {table.concat(turns, " and ")}, seed {seed}`
                    visit(plan, isBoss, side, what, #turns)
                end
            end
        end
    end
end

-- The space a solid piece takes on the floor: from x, to x, from z, to z.
local function footprint(piece: RoomPlan.Piece): (number, number, number, number)
    local solid = piece.solid
    assert(solid ~= nil, piece.name)
    local yaw = math.rad(piece.yaw)
    local outX, outZ = math.sin(yaw), math.cos(yaw)
    -- (A thing against a wall is placed by its back, and the others by their middle.)
    local out = if piece.againstWall then solid.deep / 2 else 0
    local x, z = piece.x + outX * out, piece.z + outZ * out
    local halfX = math.abs(outX) * solid.deep / 2 + math.abs(outZ) * solid.wide / 2
    local halfZ = math.abs(outZ) * solid.deep / 2 + math.abs(outX) * solid.wide / 2
    return x - halfX, x + halfX, z - halfZ, z + halfZ
end

test("The grid of the walls fits every room", function()
    for _, isBoss in { false, true } do
        local size = RoomPlan.size(isBoss)
        assertEqual(size.wide % RoomPlan.Tile, 0, "wide")
        assertEqual(size.deep % RoomPlan.Tile, 0, "deep")
        assertEqual(size.high % RoomPlan.Row, 0, "high")
        assertEqual(size.free + RoomPlan.Strip * 2, size.wide, "the middle and two strips")
        -- The doorway's piece is two tiles wide, in the middle of a wall.
        assertEqual(size.wide / RoomPlan.Tile % 2, 0, "a door in the middle of the end")
        assertEqual(size.deep / RoomPlan.Tile % 2, 0, "and of a side")
    end
end)

test("Nothing stands in the middle, where they fight", function()
    each(function(plan, _isBoss, _turn, what)
        local half = plan.size.free / 2
        for _, piece in plan.pieces do
            if piece.solid ~= nil then
                local x1, x2, z1, z2 = footprint(piece)
                local isInside = x2 > -half + 0.01 and x1 < half - 0.01 and z2 > -plan.clear + 0.01 and z1 < -0.01
                assert(not isInside, `{what}: {piece.name} stands on the floor`)
                assert(x1 >= -plan.size.wide / 2 - 0.01 and x2 <= plan.size.wide / 2 + 0.01, `{what}: {piece.name} x`)
                assert(z1 >= -plan.size.deep - 0.01 and z2 <= 0.01, `{what}: {piece.name} z`)
            end
        end
        assert(plan.clear >= plan.size.deep - 12, what)
    end)
end)

test("Bosses have room, whatever they do", function()
    for _, boss in Dungeon.bosses do
        local plan = RoomPlan.make(true, { 1 }, "Foundry", rolls(3))
        local size = plan.size
        for _, move in boss.moves do
            -- Two of its shockwaves fit side by side, so there is always somewhere to stand.
            assert(move.radius * 4 <= size.free + 1, `{boss.name}: {move.kind} reaches too far`)
            assert(move.speed * move.activeSeconds < size.free, `{boss.name}: runs into the wall`)
            local tall = boss.scale * (if boss.body == "Sentinel" then 11 else 4)
            assert(move.height + tall < size.high, `{boss.name}: jumps through the roof`)
        end
    end
end)

test("Things on the floor don't stand in each other or before a door", function()
    each(function(plan, _isBoss, turn, what)
        local solids: { RoomPlan.Piece } = {}
        for _, piece in plan.pieces do
            if piece.solid ~= nil then
                table.insert(solids, piece)
            end
        end
        for i, one in solids do
            local a1, a2, a3, a4 = footprint(one)
            for j = i + 1, #solids do
                local b1, b2, b3, b4 = footprint(solids[j])
                local isApart = a2 <= b1 + 0.01 or b2 <= a1 + 0.01 or a4 <= b3 + 0.01 or b4 <= a3 + 0.01
                -- (A scaffold is built round the block it belongs to.)
                local isBuiltOn = string.sub(one.name, 1, 7) == "Knight_"
                    and string.sub(solids[j].name, 1, 8) == "Scaffold"
                assert(isApart or isBuiltOn, `{what}: {one.name} and {solids[j].name}`)
            end
            if turn ~= 0 then
                local middle = -plan.size.deep / 2
                local isAtDoor = a4 > middle - 7 and a3 < middle + 7 and (a1 + a2) * turn > 0
                assert(not isAtDoor, `{what}: {one.name} is before the door`)
            end
        end
    end)
end)

test("What stands at the walls is between the pillars", function()
    each(function(plan, _isBoss, _turn, what)
        for _, piece in plan.pieces do
            if piece.solid == nil or not piece.againstWall then
                continue
            end
            local x1, x2, z1, z2 = footprint(piece)
            for _, pier in plan.pieces do
                if pier.name == "PierFoot" then
                    local isApart = pier.x + 1.2 <= x1 or pier.x - 1.2 >= x2 or pier.z + 1.2 <= z1 or pier.z - 1.2 >= z2
                    assert(isApart, `{what}: {piece.name} stands in a pillar`)
                end
            end
        end
    end)
end)

test("In the drowned halls lies one fallen face, and the river is on both sides", function()
    each(function(plan, isBoss, turn, what)
        local counts: { [string]: number } = {}
        for _, piece in plan.pieces do
            counts[piece.name] = (counts[piece.name] or 0) + 1
        end
        local isDrowned = string.sub(what, 1, 7) == "Drowned"
        assertEqual(counts.FaceFallen or 0, if isDrowned then 1 else 0, what)
        assertEqual(counts.Weeper or 0, if isDrowned and isBoss and turn ~= 0 then 1 else 0, what)
        assertEqual(counts.Bridge or 0, if isDrowned and turn ~= 0 then 1 else 0, what)
        local waters = 0
        for _, box in plan.boxes do
            if box.kind == "Water" then
                waters += 1
                assert(math.abs(box.x) - box.wide / 2 >= plan.size.free / 2 - 0.01, `{what}: water where they fight`)
            elseif box.kind == "Bed" then
                assert(box.y + box.high / 2 < 0.01, `{what}: the bed is over the floor`)
            end
        end
        assertEqual(waters, if isDrowned then 2 else 0, what)
        assert((#plan.falls > 0) == isDrowned, `{what}: water runs in every hall, and only there`)
        assert((plan.light ~= nil) == isDrowned, `{what}: the light from above`)
        for _, fall in plan.falls do
            assert(fall.y > fall.foot + 1, `{what}: it falls down`)
            assert(math.abs(fall.x) < plan.size.wide / 2 and -fall.z < plan.size.deep, `{what}: inside the room`)
        end
    end)
end)

test("The giants' workshop has every kind of block once in its corners", function()
    each(function(plan, isBoss, turn, what, ways)
        if string.sub(what, 1, 6) ~= "Giants" then
            return
        end
        local counts: { [string]: number } = {}
        for _, piece in plan.pieces do
            counts[piece.name] = (counts[piece.name] or 0) + 1
        end
        local hasGreat = isBoss and turn ~= 0
        assertEqual(counts.HeadBlock, 1, what)
        assertEqual(counts.HandBlock, 1, what)
        assertEqual(counts.ToolBench, 1, what)
        assertEqual(counts.KnightDone, if hasGreat then 2 else 1, what)
        assertEqual(counts.Cradle or 0, if hasGreat then 1 else 0, what)
        assertEqual(counts.PlanWall or 0, if turn ~= 0 and ways == 1 and not isBoss then 1 else 0, what)
        assertEqual(counts.Niche or 0, if turn ~= 0 and ways == 1 then 1 else 0, what)
        local knights = (counts.Knight_A or 0) + (counts.Knight_B or 0)
        assertEqual(knights, (if isBoss then 6 else 2) - (if turn ~= 0 then 1 else 0), what)
        local lanterns = knights + (if hasGreat then 2 else 0)
        assertEqual(counts.Lantern, lanterns, `{what}: a light for each of them, and two on her block`)
        assertEqual(counts.Scaffold_A or 0, counts.Knight_A or 0, what)
        assertEqual(counts.Scaffold_B or 0, counts.Knight_B or 0, what)
        -- The high scaffold hides nobody who is finished, and the helmet looks into the room.
        local deep = plan.size.deep
        for _, piece in plan.pieces do
            if piece.name == "HeadBlock" then
                assert(piece.x < 0, `{what}: the helmet lies on the left`)
            elseif piece.name == "KnightDone" and piece.x > 0 and piece.yaw == -90 and piece.z < -deep / 2 then
                for _, other in plan.pieces do
                    local isNext = other.x > 0 and other.z < -deep / 2 + 1
                    assert(not (other.name == "Knight_A" and isNext) or other.z > piece.z + 40, `{what}: hidden`)
                end
            end
        end
    end)
end)

test("What hangs from the beams is out of the crane's way", function()
    for _, isBoss in { false, true } do
        local plan = RoomPlan.make(isBoss, { 1 }, "Foundry", rolls(11))
        for _, piece in plan.pieces do
            if piece.name == "ChainHook" then
                for seconds = 0, 104 do
                    local crane = RoomPlan.craneAt(plan.size, seconds)
                    assert(math.abs(crane - piece.z) > 3.5, `boss {isBoss}, after {seconds}`)
                end
            end
        end
    end
end)

test("Every wall is closed, except for the doorways", function()
    each(function(plan, _isBoss, _turn, what, ways)
        local size = plan.size
        local columns = 2 * (size.wide + size.deep) / RoomPlan.Tile * (size.high / RoomPlan.Row)
        local count, doors = 0, 0
        for _, piece in plan.pieces do
            if string.sub(piece.name, 1, 5) == "Wall_" then
                count += 1
            elseif piece.name == "DoorWall" then
                doors += 1
            end
        end
        assertEqual(doors, 1 + ways, what)
        assertEqual(count, columns - 4 * (1 + ways), what)
    end)
end)

test("A leap lands on the empty floor", function()
    local plan = RoomPlan.make(true, { 1 }, "Foundry", rolls(5))
    local x, z = RoomPlan.clamp(plan, 200, -500, 8)
    assertEqual(x, plan.size.free / 2 - 8, "not in the strip")
    assertEqual(z, -plan.clear + 8, "not in the furnace")
    x, z = RoomPlan.clamp(plan, 3, -40, 8)
    assertEqual(x, 3, "left alone")
    assertEqual(z, -40, "left alone")
end)

test("The crane stays in the room", function()
    for _, isBoss in { false, true } do
        local size = RoomPlan.size(isBoss)
        local last = RoomPlan.craneAt(size, 0)
        for step = 1, 1200 do
            local z = RoomPlan.craneAt(size, step / 10)
            assert(z < -8 and z > -size.deep + 8, `at {step}`)
            assert(math.abs(z - last) < 1.2, "it glides")
            last = z
        end
    end
end)

--[[
    Rooms are only built while the path goes on: the one you are in, the one before and the next
    one stand at the same time. Whatever way the path turns, none of them may meet, nor may one
    stand in the passage behind the gate that stayed shut.
]]
type Spot = { x: number, z: number, heading: number, isBoss: boolean }

local function corners(spot: Spot): (number, number, number, number)
    local size = RoomPlan.size(spot.isBoss)
    local thick = RoomPlan.Thick
    local yaw = -spot.heading * math.pi / 2
    -- Right and ahead of somebody who comes in.
    local rightX, rightZ = math.cos(yaw), -math.sin(yaw)
    local aheadX, aheadZ = -math.sin(yaw), -math.cos(yaw)
    local x1, x2, z1, z2 = math.huge, -math.huge, math.huge, -math.huge
    for _, side in { -1, 1 } do
        for _, far in { -thick, size.deep + thick } do
            local x = spot.x + rightX * side * (size.wide / 2 + thick) + aheadX * far
            local z = spot.z + rightZ * side * (size.wide / 2 + thick) + aheadZ * far
            x1, x2, z1, z2 = math.min(x1, x), math.max(x2, x), math.min(z1, z), math.max(z2, z)
        end
    end
    return x1, x2, z1, z2
end

local function after(spot: Spot, turn: number, isBoss: boolean): Spot
    local size = RoomPlan.size(spot.isBoss)
    local yaw = -spot.heading * math.pi / 2
    local rightX, rightZ = math.cos(yaw), -math.sin(yaw)
    local aheadX, aheadZ = -math.sin(yaw), -math.cos(yaw)
    local side = turn * size.wide / 2
    local ahead = if turn == 0 then size.deep else size.deep / 2
    local x, z = spot.x + rightX * side + aheadX * ahead, spot.z + rightZ * side + aheadZ * ahead
    local heading = spot.heading + turn
    local outYaw = -heading * math.pi / 2
    local long = if spot.isBoss then RoomPlan.SteepPassage else RoomPlan.Passage
    return { x = x - math.sin(outYaw) * long, z = z - math.cos(outYaw) * long, heading = heading, isBoss = isBoss }
end

local function meets(a: { number }, b: { number }): boolean
    return not (a[2] <= b[1] or b[2] <= a[1] or a[4] <= b[3] or b[4] <= a[3])
end

-- The passage out of a room that way, with its walls.
local function passage(spot: Spot, turn: number): { number }
    local to = after(spot, turn, false)
    local yaw = -to.heading * math.pi / 2
    local aheadX, aheadZ = -math.sin(yaw), -math.cos(yaw)
    local fromX, fromZ = to.x - aheadX * RoomPlan.Passage, to.z - aheadZ * RoomPlan.Passage
    local half = RoomPlan.DoorWide / 2 + RoomPlan.Thick
    local acrossX, acrossZ = math.abs(aheadZ) * half, math.abs(aheadX) * half
    return {
        math.min(fromX, to.x) - acrossX,
        math.max(fromX, to.x) + acrossX,
        math.min(fromZ, to.z) - acrossZ,
        math.max(fromZ, to.z) + acrossZ,
    }
end

test("The gate that stays shut leads nowhere near another room", function()
    -- Room one, two and three of a floor, and what comes behind the third.
    local function walk(path: { Spot }, shut: { { number } })
        local at = #path
        local spot = path[at]
        for i, stub in shut do
            -- (Three rooms stand at once.)
            for later = i + 1, math.min(at, i + 2) do
                assert(not meets(stub, { corners(path[later]) }), `the shut way out of {i} meets room {later}`)
            end
        end
        if at == 4 then
            return
        end
        for roll = 0, 0.9, 0.3 do
            local turns = Ways.turns(at, spot.heading, roll)
            for _, turn in turns do
                local longer, more = table.clone(path), table.clone(shut)
                table.insert(longer, after(spot, turn, Dungeon.isBossRoom(at + 1)))
                for _, other in turns do
                    if other ~= turn then
                        table.insert(more, passage(spot, other))
                        for before = math.max(1, at - 1), at - 1 do
                            assert(not meets(more[at], { corners(path[before]) }), "nor the room before")
                        end
                    end
                end
                walk(longer, more)
            end
        end
    end
    for heading = -1, 1 do
        walk({ { x = 0, z = 0, heading = heading, isBoss = false } }, {})
    end
end)

test("Rooms that stand at the same time never meet", function()
    -- All ways the path can take through six rooms, wherever the boss is among them.
    local function walk(path: { Spot }, number: number)
        local spot = path[#path]
        for before = math.max(1, #path - 2), #path - 1 do
            local a1, a2, a3, a4 = corners(path[before])
            local b1, b2, b3, b4 = corners(spot)
            local isApart = a2 <= b1 or b2 <= a1 or a4 <= b3 or b4 <= a3
            assert(isApart, `room {before} meets room {#path} (the first is number {number})`)
        end
        if #path == 6 then
            return
        end
        for turn = -1, 1 do
            if math.abs(spot.heading + turn) <= 1 then
                local longer = table.clone(path)
                table.insert(longer, after(spot, turn, Dungeon.isBossRoom(number + #path)))
                walk(longer, number)
            end
        end
    end
    for number = 1, 4 do
        for heading = -1, 1 do
            walk({ { x = 0, z = 0, heading = heading, isBoss = Dungeon.isBossRoom(number) } }, number)
        end
    end
end)

TestHelpers.finish("RoomPlan")
