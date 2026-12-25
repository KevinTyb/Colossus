--!strict

--[[
    Double jump (from level 10): press jump again in mid-air for a second jump, once
    each time in the air. Works with every jump input (Space, A, the touch Jump button),
    because it listens to Roblox's own jump request.

    Movement is client-owned on Roblox, so this only changes the local character.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DoubleJump = require(Shared:WaitForChild("Movement"):WaitForChild("DoubleJump"))
local MovementConfig = require(Shared:WaitForChild("Config"):WaitForChild("MovementConfig"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))

local PlayerControls = require(script.Parent.PlayerControls)
local StateController = require(script.Parent.StateController)

local RING = Color3.fromHex("#F4EBD8")

local JumpController = {}

local air = DoubleJump.new()

local function ring(position: Vector3)
    local part = Instance.new("Part")
    part.Name = "DoubleJumpRing"
    part.Shape = Enum.PartType.Cylinder
    part.Material = Enum.Material.Neon
    part.Color = RING
    part.Size = Vector3.new(0.2, 2, 2)
    part.Transparency = 0.3
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    -- A flat ring: the cylinder's axis points up.
    part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
    part.Parent = workspace
    TweenService:Create(part, TweenInfo.new(0.3), { Size = Vector3.new(0.2, 7, 7), Transparency = 1 }):Play()
    task.delay(0.35, function()
        part:Destroy()
    end)
end

local function watch(character: Model)
    DoubleJump.landed(air)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid == nil or not humanoid:IsA("Humanoid") then
        return
    end
    humanoid.StateChanged:Connect(function(_old: Enum.HumanoidStateType, new: Enum.HumanoidStateType)
        if new == Enum.HumanoidStateType.Jumping or new == Enum.HumanoidStateType.Freefall then
            DoubleJump.leftGround(air, os.clock())
        elseif
            new == Enum.HumanoidStateType.Landed
            or new == Enum.HumanoidStateType.Running
            or new == Enum.HumanoidStateType.Swimming
            or new == Enum.HumanoidStateType.Climbing
        then
            DoubleJump.landed(air)
        end
    end)
end

local function onJumpRequest()
    if PlayerControls.isHeld() then
        return
    end
    local character = Players.LocalPlayer.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return
    end
    local state = StateController.get()
    local level = if state ~= nil then Progression.levelForXp(state.xp) else 1
    if not DoubleJump.tryJump(air, level, os.clock()) then
        return
    end
    local velocity = root.AssemblyLinearVelocity
    root.AssemblyLinearVelocity = Vector3.new(velocity.X, MovementConfig.DoubleJumpPower, velocity.Z)
    humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
    ring(root.Position - Vector3.new(0, 3, 0))
end

function JumpController.start()
    Players.LocalPlayer.CharacterAdded:Connect(watch)
    if Players.LocalPlayer.Character ~= nil then
        task.spawn(watch, Players.LocalPlayer.Character)
    end
    UserInputService.JumpRequest:Connect(onJumpRequest)
end

return JumpController
