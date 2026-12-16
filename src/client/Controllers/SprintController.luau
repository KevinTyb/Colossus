--!strict

--[[
    Sprint: hold Left Shift (keyboard) or press the left stick (gamepad).
    On touch screens a Sprint button toggles it on and off.

    Movement is client-owned on Roblox, so this only changes the local Humanoid.
    Every server check that matters (mining, repairs, pickups) measures distance itself.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MovementConfig =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MovementConfig"))

local ACTION = "Sprint"

local SprintController = {}

local sprinting = false

local function apply()
    local character = Players.LocalPlayer.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if humanoid ~= nil then
        humanoid.WalkSpeed = if sprinting then MovementConfig.SprintSpeed else MovementConfig.WalkSpeed
    end
    local camera = workspace.CurrentCamera
    if camera ~= nil then
        local fov = if sprinting then MovementConfig.SprintFieldOfView else MovementConfig.WalkFieldOfView
        TweenService:Create(camera, TweenInfo.new(0.25), { FieldOfView = fov }):Play()
    end
end

local function setSprinting(value: boolean)
    if sprinting ~= value then
        sprinting = value
        apply()
    end
end

local function onAction(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
    if input.UserInputType == Enum.UserInputType.Touch then
        if state == Enum.UserInputState.Begin then
            setSprinting(not sprinting)
        end
    elseif state == Enum.UserInputState.Begin then
        setSprinting(true)
    elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
        setSprinting(false)
    end
    return Enum.ContextActionResult.Pass
end

function SprintController.start()
    ContextActionService:BindAction(ACTION, onAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
    ContextActionService:SetTitle(ACTION, "Sprint")
    ContextActionService:SetPosition(ACTION, UDim2.new(1, -150, 1, -150))

    Players.LocalPlayer.CharacterAdded:Connect(function(character: Model)
        character:WaitForChild("Humanoid")
        apply()
    end)
    if Players.LocalPlayer.Character ~= nil then
        apply()
    end
end

return SprintController
