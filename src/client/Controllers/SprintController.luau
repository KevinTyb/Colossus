--!strict

--[[
    Sprint: hold Left Shift (keyboard) or press the left stick (gamepad).
    On touch screens a Sprint button toggles it on and off.

    Dash (from level 5): double-tap the same input for a quick burst forward, with a
    short cooldown. A dash also dodges enemy hits for a moment; the server checks the
    level and cooldown before granting that.

    Movement is client-owned on Roblox, so this only changes the local Humanoid.
    Every server check that matters (mining, repairs, pickups) measures distance itself.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dash = require(Shared:WaitForChild("Movement"):WaitForChild("Dash"))
local MovementConfig = require(Shared:WaitForChild("Config"):WaitForChild("MovementConfig"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Cinematic = require(script.Parent.Cinematic)
local StateController = require(script.Parent.StateController)

local ACTION = "Sprint"

local SprintController = {}

local sprinting = false
-- Slows walking and sprinting, e.g. while charging a sword strike (1 = normal speed).
local speedScale = 1
local doubleTap = Dash.newDoubleTap()
local lastDash: number? = nil
local dashRemote: RemoteEvent? = nil
local DUST = Color3.fromHex("#D6CDB8")

local function dustPuff(position: Vector3)
    local puff = Instance.new("Part")
    puff.Name = "DashDust"
    puff.Shape = Enum.PartType.Ball
    puff.Material = Enum.Material.SmoothPlastic
    puff.Color = DUST
    puff.Size = Vector3.one * 1.5
    puff.Transparency = 0.35
    puff.Anchored = true
    puff.CanCollide = false
    puff.CanQuery = false
    puff.CanTouch = false
    puff.CastShadow = false
    puff.CFrame = CFrame.new(position)
    puff.Parent = workspace
    TweenService:Create(puff, TweenInfo.new(0.35), { Size = Vector3.one * 5, Transparency = 1 }):Play()
    task.delay(0.4, function()
        puff:Destroy()
    end)
end

local function dash()
    if Cinematic.isPlaying() then
        return
    end
    local state = StateController.get()
    local level = if state ~= nil then Progression.levelForXp(state.xp) else 1
    local now = os.clock()
    if not Dash.canDash(level, lastDash, now) then
        return
    end
    local character = Players.LocalPlayer.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return
    end
    lastDash = now
    if dashRemote ~= nil then
        dashRemote:FireServer()
    end

    -- Dash where the player is steering, or straight ahead when standing still.
    local direction = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
    if direction.Magnitude < 0.1 then
        direction = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    end
    if direction.Magnitude < 0.01 then
        return
    end
    direction = direction.Unit

    local attachment = Instance.new("Attachment")
    attachment.Name = "DashAttachment"
    attachment.Parent = root
    local push = Instance.new("LinearVelocity")
    push.Name = "Dash"
    push.Attachment0 = attachment
    push.RelativeTo = Enum.ActuatorRelativeTo.World
    push.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
    push.LineDirection = direction
    push.LineVelocity = MovementConfig.DashSpeed
    push.MaxForce = 1e6
    push.Parent = root
    dustPuff(root.Position - Vector3.new(0, 2.5, 0))

    local camera = workspace.CurrentCamera
    if camera ~= nil then
        local fov = camera.FieldOfView
        local kick = TweenService:Create(camera, TweenInfo.new(0.08), { FieldOfView = fov + 8 })
        kick:Play()
        kick.Completed:Once(function()
            TweenService:Create(camera, TweenInfo.new(0.25), { FieldOfView = fov }):Play()
        end)
    end
    task.delay(MovementConfig.DashSeconds, function()
        push:Destroy()
        attachment:Destroy()
    end)
end

local function apply()
    local character = Players.LocalPlayer.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if humanoid ~= nil then
        humanoid.WalkSpeed = (if sprinting then MovementConfig.SprintSpeed else MovementConfig.WalkSpeed) * speedScale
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
            -- On touch the button toggles sprint; a quick second tap dashes and
            -- leaves sprint as the first tap set it.
            if Dash.tap(doubleTap, os.clock()) then
                dash()
            else
                setSprinting(not sprinting)
            end
        end
    elseif state == Enum.UserInputState.Begin then
        if Dash.tap(doubleTap, os.clock()) then
            dash()
        end
        setSprinting(true)
    elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
        setSprinting(false)
    end
    return Enum.ContextActionResult.Pass
end

-- Scales the player's speed (1 = normal), until set back to 1.
function SprintController.setSpeedScale(scale: number)
    if speedScale ~= scale then
        speedScale = scale
        apply()
    end
end

function SprintController.start()
    local remotes = ReplicatedStorage:WaitForChild(Remotes.FolderName)
    dashRemote = remotes:WaitForChild(Remotes.Dash) :: RemoteEvent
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
