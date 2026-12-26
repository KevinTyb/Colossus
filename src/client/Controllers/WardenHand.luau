--!strict

--[[
    The giant hand round the Warden's field, closing over him at his end (M4, docs
    17-Warden-Defeat.md), on this screen only.

    The fingers come from the arena's art in two parts, both with their pivot in the middle
    of the field: the tower (its two lowest joints) and the rest. The tower leans in from
    where it stands, and the rest curls over on top of it. Where each stands and how it is
    built are WardenArenaBuild's numbers, which the art was made to.

    In the arena's own frame: the middle of the field on the ground, the fingers at -Z.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WardenArena = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("WardenArena"))

local WardenHand = {}

-- `angle` is round the compass from the far side (-Z), towards +X, in degrees; `out` how
-- far from the middle; `joints` the length and the bend of its two lowest joints; `delay`
-- how late it starts (0 to 1 of LATEST), so that they never move as one.
type Finger = { angle: number, out: number, joints: { { number } }, delay: number }

local FINGERS: { [string]: Finger } = {
    A = { angle = -58, out = 335, joints = { { 200, 3 }, { 110, 16 } }, delay = 0.35 },
    B = { angle = -33, out = 345, joints = { { 270, -3 }, { 170, 14 } }, delay = 0.1 },
    C = { angle = -21, out = 330, joints = { { 190, 7 }, { 90, -14 } }, delay = 0.6 },
    D = { angle = 3, out = 350, joints = { { 300, 2 }, { 190, 10 } }, delay = 0 },
    E = { angle = 18, out = 330, joints = { { 240, -4 }, { 60, 24 } }, delay = 0.75 },
    F = { angle = 44, out = 345, joints = { { 230, 4 }, { 140, 18 } }, delay = 0.25 },
    T = { angle = 108, out = 345, joints = { { 190, 6 }, { 130, 28 } }, delay = 1 },
    U = { angle = -130, out = 340, joints = { { 170, 2 }, { 150, 24 } }, delay = 0.85 },
}

local ACROSS = { "U", "A", "B", "C", "D", "E", "F", "T" }
WardenHand.Fingers = #ACROSS

-- They stand on something this far down.
local DEEP = -140
-- How far the towers lean in, and the rest of each curls on top of that (degrees).
local LEAN, CURL = 7, 30
-- The last of them starts this much of the way through.
local LATEST = 0.3

local function smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

-- Turned by `turn` about a point.
local function about(point: Vector3, turn: CFrame): CFrame
    return CFrame.new(point) * turn * CFrame.new(-point)
end

-- Where a finger stands, where its tower ends, and the way it leans (an axis to turn
-- about, so that a turn above 0 brings it in over the field).
function WardenHand.joints(name: string): (Vector3, Vector3, Vector3)
    local finger = FINGERS[name]
    local angle = math.rad(finger.angle)
    local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
    local axis = Vector3.new(0, 1, 0):Cross(-out)
    local base = out * finger.out + Vector3.new(0, DEEP, 0)
    local at, bend = base, 0
    for _, joint in finger.joints do
        bend += math.rad(joint[2])
        at += (Vector3.yAxis * math.cos(bend) - out * math.sin(bend)) * joint[1]
    end
    return base, at, axis
end

-- How far the finger's tower, and the rest of it, have moved from where they were made
-- when the hand is `k` (0 to 1) closed: put it in front of their own places.
function WardenHand.closing(name: string, k: number): (CFrame, CFrame)
    local base, knuckle, axis = WardenHand.joints(name)
    local own = smooth((k - FINGERS[name].delay * LATEST) / (1 - LATEST))
    local tower = about(base, CFrame.fromAxisAngle(axis, math.rad(LEAN) * own))
    -- The tip leads, and the tower follows it.
    local rest = about(knuckle, CFrame.fromAxisAngle(axis, math.rad(CURL) * smooth(own * 1.25)))
    return tower, tower * rest
end

-- What the pieces of the hand are called, in the art and in the blocks that stand in for
-- it: its fingers, and the chains hung between them.
local FINGER_NAMES = { "_Finger", "_Knuckle", "_Spur", "_Nail" }
local CHAIN_NAMES = { "_Chain" }

-- Every piece of the fingers that has moved, and where it was made.
local rests: { [BasePart]: CFrame } = {}
local shut = 0

local function named(part: BasePart, names: { string }): boolean
    for _, name in names do
        if string.find(part.Name, name, 1, true) ~= nil then
            return true
        end
    end
    return false
end

-- Whether that piece of the scenery is part of the hand.
function WardenHand.owns(part: BasePart): boolean
    return named(part, FINGER_NAMES) or named(part, CHAIN_NAMES)
end

-- Whether it is one of the chains hung between the fingers, which can't follow them.
function WardenHand.hangs(part: BasePart): boolean
    return named(part, CHAIN_NAMES)
end

-- Which finger that piece belongs to, counted from one end of the hand to the other as you
-- see it from the middle of the field; nil if it doesn't say.
function WardenHand.rank(part: BasePart): number?
    local name = string.match(part.Name, "_Finger_(%u)_")
    return if name ~= nil then table.find(ACROSS, name) else nil
end

-- Closes it `k` (0 to 1) of the way; at 0 it is just as it was made. (The stand-in blocks
-- don't say which finger they belong to, so they stay where they are.)
function WardenHand.close(k: number)
    if k == shut then
        return
    end
    shut = k
    local origin = CFrame.new(WardenArena.X, WardenArena.Y, WardenArena.Z)
    for _, part in CollectionService:GetTagged("WardenScenery") do
        local name, half = string.match(part.Name, "_Finger_(%u)_(%a+)$")
        if name == nil or FINGERS[name] == nil or not part:IsA("BasePart") then
            continue
        end
        local rest = rests[part] or part.CFrame
        rests[part] = rest
        local tower, past = WardenHand.closing(name, k)
        part.CFrame = origin * (if half == "Tower" then tower else past) * origin:Inverse() * rest
    end
    if k == 0 then
        table.clear(rests)
    end
end

return WardenHand
