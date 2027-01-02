--!strict

--[[
    Two gates out of a room of the dungeon, on this screen (rules: Shared/Dungeon/Ways): over each
    one is written what waits behind it and what it gives, and you open the one you want. The
    server (DungeonService) lifts it, and the other stays shut.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoomPlan = require(Shared:WaitForChild("Dungeon"):WaitForChild("RoomPlan"))
local Ways = require(Shared:WaitForChild("Dungeon"):WaitForChild("Ways"))

local DungeonFx = require(script.Parent.DungeonFx)
local Look = require(script.Parent.Look)

-- The writing stands this high over the doorway.
local OVER = 4.5
local WIDE, TALL, NAME_TALL = 230, 92, 32

local DungeonGates = {}

local shown: { Part } = {}

local function sign(way: Ways.Way, holder: Part)
    local eye = Instance.new("Attachment")
    eye.Position = Vector3.new(0, RoomPlan.DoorHigh + OVER, 0)
    eye.Parent = holder
    local board = Instance.new("BillboardGui")
    board.Name = "Sign"
    board.Size = UDim2.fromOffset(WIDE, TALL)
    board.MaxDistance = 160
    board.LightInfluence = 0
    board.AlwaysOnTop = true
    board.Adornee = eye
    board.Parent = holder
    Look.floating(board, way.name, 27, Color3.fromHex(way.colorHex)).Size = UDim2.new(1, 0, 0, NAME_TALL)
    local words = Look.floating(board, `{way.waits}\n{way.gives}`, 16, Look.Ink)
    words.Position = UDim2.fromOffset(0, NAME_TALL)
    words.Size = UDim2.new(1, 0, 1, -NAME_TALL)
    words.TextWrapped = true
    words.TextYAlignment = Enum.TextYAlignment.Top
end

function DungeonGates.isChoosing(): boolean
    return #shown > 0
end

function DungeonGates.clear()
    for _, holder in shown do
        holder:Destroy()
    end
    table.clear(shown)
end

-- Writes over both. `onChosen` runs with the number of the one you open.
function DungeonGates.offer(ids: { Ways.WayId }, places: { Vector3 }, onChosen: (index: number) -> ())
    DungeonGates.clear()
    for i, id: Ways.WayId in ids do
        local way = Ways.get(id)
        local holder = DungeonFx.glow("DungeonWay", places[i], 6, Color3.fromHex(way.colorHex))
        sign(way, holder)
        local hand = Instance.new("Attachment")
        hand.Position = Vector3.new(0, 4, 0)
        hand.Parent = holder
        local prompt = Instance.new("ProximityPrompt")
        prompt.ActionText = "Go this way"
        prompt.ObjectText = way.name
        prompt.HoldDuration = 0.4
        prompt.MaxActivationDistance = Ways.Reach
        prompt.RequiresLineOfSight = false
        prompt.Parent = hand
        prompt.Triggered:Connect(function()
            onChosen(i)
        end)
        table.insert(shown, holder)
    end
end

return DungeonGates
