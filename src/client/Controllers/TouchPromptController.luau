--!strict

--[[
    On touch screens, interaction prompts (Mine, Repair, Awaken, Talk...) show as
    buttons in a column on the right, above the action buttons, instead of floating
    over the object in the middle of the view. Holding a button holds the prompt, with
    a fill bar for prompts that need a hold. Mouse, keyboard and gamepad keep the
    standard prompts.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local UiScale = require(script.Parent.UiScale)

local BUTTON_SIZE = Vector2.new(210, 54)
local GAP = 8
local INK = Color3.fromHex("#1E1A16")
local CREAM = Color3.fromHex("#F4EBD8")
local BRASS = Color3.fromHex("#D9A441")

local TouchPromptController = {}

local column: Frame? = nil
local shown: { [ProximityPrompt]: TextButton? } = {}

local function makeButton(prompt: ProximityPrompt, parent: Frame): TextButton
    local button = Instance.new("TextButton")
    button.Name = "Prompt"
    button.Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y)
    button.BackgroundColor3 = INK
    button.BackgroundTransparency = 0.2
    button.AutoButtonColor = false
    button.Text = ""
    button.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = button
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 1.5
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = button

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.BackgroundColor3 = BRASS
    fill.BackgroundTransparency = 0.55
    fill.BorderSizePixel = 0
    fill.Size = UDim2.fromScale(0, 1)
    fill.Parent = button
    local fillCorner = corner:Clone()
    fillCorner.Parent = fill

    local action = Instance.new("TextLabel")
    action.Name = "Action"
    action.BackgroundTransparency = 1
    action.Position = UDim2.fromOffset(12, 6)
    action.Size = UDim2.new(1, -24, 0, 24)
    action.Font = Enum.Font.GothamBold
    action.TextColor3 = CREAM
    action.TextScaled = true
    action.TextXAlignment = Enum.TextXAlignment.Left
    action.Text = prompt.ActionText
    action.Parent = button
    local object = Instance.new("TextLabel")
    object.Name = "Object"
    object.BackgroundTransparency = 1
    object.Position = UDim2.fromOffset(12, 30)
    object.Size = UDim2.new(1, -24, 0, 17)
    object.Font = Enum.Font.Gotham
    object.TextColor3 = CREAM
    object.TextTransparency = 0.25
    object.TextScaled = true
    object.TextXAlignment = Enum.TextXAlignment.Left
    object.Text = prompt.ObjectText
    object.Parent = button

    local holding: Tween? = nil
    local function release()
        if holding ~= nil then
            holding:Cancel()
            holding = nil
        end
        fill.Size = UDim2.fromScale(0, 1)
        prompt:InputHoldEnd()
    end
    button.InputBegan:Connect(function(input: InputObject)
        if
            input.UserInputType ~= Enum.UserInputType.Touch
            and input.UserInputType ~= Enum.UserInputType.MouseButton1
        then
            return
        end
        prompt:InputHoldBegin()
        if prompt.HoldDuration > 0 then
            holding = TweenService:Create(
                fill,
                TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear),
                { Size = UDim2.fromScale(1, 1) }
            )
            if holding ~= nil then
                holding:Play()
            end
        end
    end)
    button.InputEnded:Connect(function(input: InputObject)
        if
            input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1
        then
            release()
        end
    end)
    prompt.Triggered:Connect(function()
        fill.Size = UDim2.fromScale(0, 1)
    end)
    prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
        action.Text = prompt.ActionText
    end)
    prompt:GetPropertyChangedSignal("ObjectText"):Connect(function()
        object.Text = prompt.ObjectText
    end)
    return button
end

local function onShown(prompt: ProximityPrompt)
    local parent = column
    if parent == nil or shown[prompt] ~= nil then
        return
    end
    shown[prompt] = makeButton(prompt, parent)
end

local function onHidden(prompt: ProximityPrompt)
    local button = shown[prompt]
    if button ~= nil then
        shown[prompt] = nil
        button:Destroy()
    end
end

local function useCustomStyle(instance: Instance)
    if instance:IsA("ProximityPrompt") then
        instance.Style = Enum.ProximityPromptStyle.Custom
    end
end

function TouchPromptController.start()
    if not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled then
        return nil
    end
    local screen = Instance.new("ScreenGui")
    screen.Name = "TouchPrompts"
    screen.ResetOnSpawn = false
    screen.DisplayOrder = 8
    screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(screen)

    -- A column on the right, above the Strike button, growing upwards.
    local frame = Instance.new("Frame")
    frame.Name = "Column"
    frame.AnchorPoint = Vector2.new(1, 1)
    frame.Position = UDim2.new(1, -20, 1, -300)
    frame.Size = UDim2.fromOffset(BUTTON_SIZE.X, (BUTTON_SIZE.Y + GAP) * 4)
    frame.BackgroundTransparency = 1
    frame.Parent = screen
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Vertical
    layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    layout.Padding = UDim.new(0, GAP)
    layout.Parent = frame
    column = frame

    for _, descendant in workspace:GetDescendants() do
        useCustomStyle(descendant)
    end
    workspace.DescendantAdded:Connect(useCustomStyle)
    ProximityPromptService.PromptShown:Connect(onShown)
    ProximityPromptService.PromptHidden:Connect(onHidden)
    return nil
end

return TouchPromptController
