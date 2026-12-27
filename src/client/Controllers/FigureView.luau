--!strict

--[[
    You on a page of a menu, standing straight and turning slowly, in the pieces of the dungeon's
    armour the page is about. It is a copy of your own figure, without what you carry.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmourBody = require(Shared:WaitForChild("Dungeon"):WaitForChild("ArmourBody"))

local FIELD_OF_VIEW = 26
-- Room over the head and under the feet, how far it looks down, and how it stands at first.
local ROOM, DOWN, FIRST_TURN = 1.12, math.rad(6), math.rad(-24)
local TURN_SECONDS = 14
-- What a figure carries: it would hide the armour.
local CARRIED = { "EngineeringGauntlet", "RestorersPick" }

local FigureView = {}

-- When it began to turn, and when it was last on the screen: it turns on from where it was when
-- the page is only written again.
local began, seen = 0, 0

-- A copy of your figure that only stands there. Nil while there is none.
local function copy(): Model?
    local character = Players.LocalPlayer.Character
    if character == nil or character:FindFirstChild("HumanoidRootPart") == nil then
        return nil
    end
    -- (Players' figures can't be copied unless they are told so.)
    local before = character.Archivable
    character.Archivable = true
    local figure = character:Clone()
    character.Archivable = before
    if figure == nil then
        return nil
    end
    for _, name in CARRIED do
        local thing = figure:FindFirstChild(name)
        if thing ~= nil then
            thing:Destroy()
        end
    end
    for _, thing in figure:GetDescendants() do
        if
            thing:IsA("LuaSourceContainer")
            or thing:IsA("Sound")
            or thing:IsA("ParticleEmitter")
            or thing:IsA("Light")
            or thing:IsA("BillboardGui")
        then
            thing:Destroy()
        elseif thing:IsA("BasePart") then
            thing.LocalTransparencyModifier = 0
            thing.Anchored = thing.Name == "HumanoidRootPart"
        end
    end
    local humanoid = figure:FindFirstChildOfClass("Humanoid")
    if humanoid ~= nil then
        humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    end
    return figure
end

-- Fills `parent` with you in these pieces.
function FigureView.fill(parent: Frame, worn: ArmourBody.Worn)
    local figure = copy()
    if figure == nil then
        return
    end
    local view = Instance.new("ViewportFrame")
    view.Name = "Figure"
    view.BackgroundTransparency = 1
    view.Size = UDim2.fromScale(1, 1)
    view.Ambient = Color3.fromHex("#A8A298")
    view.LightColor = Color3.fromHex("#FFF1D6")
    view.LightDirection = Vector3.new(0.5, -1, 0.8)
    -- (Joints only hold inside a world of their own.)
    local world = Instance.new("WorldModel")
    world.Parent = view
    figure:PivotTo(CFrame.identity)
    figure.Parent = world
    ArmourBody.dress(figure, worn)

    -- Its middle and its height without its own hats, wide sleeves or long hair.
    local head, foot = figure:FindFirstChild("Head"), figure:FindFirstChild("RightFoot")
    local top, bottom = 2.4, -3
    if head ~= nil and head:IsA("BasePart") and foot ~= nil and foot:IsA("BasePart") then
        top, bottom = head.Position.Y + head.Size.Y, foot.Position.Y - foot.Size.Y / 2
    end
    local middle, high = Vector3.new(0, (top + bottom) / 2, 0), math.max(top - bottom, 1)
    local camera = Instance.new("Camera")
    camera.FieldOfView = FIELD_OF_VIEW
    camera.Parent = view
    view.CurrentCamera = camera
    -- It faces -Z, so the camera stands there and goes round it.
    local back = high * ROOM / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2))
    local function look(turn: number)
        camera.CFrame = CFrame.new(middle)
            * CFrame.Angles(0, math.pi + turn, 0)
            * CFrame.Angles(-DOWN, 0, 0)
            * CFrame.new(0, 0, back)
    end
    if os.clock() - seen > 0.5 then
        began = os.clock()
    end
    local function turnOn()
        seen = os.clock()
        look(FIRST_TURN + (seen - began) / TURN_SECONDS * math.pi * 2)
    end
    turnOn()
    local turning = RunService.RenderStepped:Connect(turnOn)
    view.Destroying:Connect(function()
        turning:Disconnect()
    end)
    view.Parent = parent
end

return FigureView
