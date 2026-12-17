--!strict

--[[
    The Restorer's Guide: controls and the basics, opened from the Camp notice board
    (any part tagged "GuideBoard"). Purely local: the prompt and panel live on the
    client, so the server isn't involved.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Guide = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Guide"))

local UiScale = require(script.Parent.UiScale)

local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local BRASS = Color3.fromHex("#C8963E")
local MUTED = Color3.fromHex("#8A8377")
local WARNING = Color3.fromHex("#C9553F")

local TAG = "GuideBoard"
local PROMPT_DISTANCE = 12
-- The panel closes when the player walks further than this from the board.
local CLOSE_DISTANCE = 22

local GuideController = {}

local gui: ScreenGui? = nil
local openBoard: BasePart? = nil

local function corner(parent: Instance, radius: number)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
end

local function label(
    parent: Instance,
    text: string,
    size: number,
    bold: boolean,
    color: Color3,
    order: number
): TextLabel
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Size = UDim2.new(1, 0, 0, size + 4)
    l.AutomaticSize = Enum.AutomaticSize.Y
    l.TextWrapped = true
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Font = if bold then Enum.Font.FredokaOne else Enum.Font.GothamMedium
    l.TextSize = size
    l.TextColor3 = color
    l.RichText = true
    l.Text = text
    l.LayoutOrder = order
    l.Parent = parent
    return l
end

-- The column of the controls table that fits this player's device.
local function controlFor(control: Guide.Control): string
    if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
        return control.touch
    elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
        return control.gamepad
    end
    return control.keyboard
end

local function close()
    openBoard = nil
    if gui ~= nil then
        gui.Enabled = false
    end
    GuiService.SelectedObject = nil
end

local function build(playerGui: Instance)
    local screen = Instance.new("ScreenGui")
    screen.Name = "GuidePanel"
    UiScale.attach(screen)
    screen.ResetOnSpawn = false
    screen.Enabled = false
    screen.DisplayOrder = 5
    screen.Parent = playerGui

    local panel = Instance.new("ScrollingFrame")
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Size = UDim2.new(0, 460, 0.8, 0)
    panel.CanvasSize = UDim2.fromScale(0, 0)
    panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
    panel.ScrollBarThickness = 6
    panel.ScrollBarImageColor3 = BRASS
    panel.BackgroundColor3 = PARCHMENT
    panel.Parent = screen
    corner(panel, 12)
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 3
    stroke.Parent = panel
    local sizeLimit = Instance.new("UISizeConstraint")
    sizeLimit.MaxSize = Vector2.new(460, 560)
    sizeLimit.Parent = panel
    local padding = Instance.new("UIPadding")
    for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
        (padding :: any)[side] = UDim.new(0, 14)
    end
    padding.Parent = panel
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = panel

    local title = label(panel, Guide.Title, 24, true, INK, 0)
    label(panel, Guide.Subtitle, 14, false, MUTED, 1)

    local closeButton = Instance.new("TextButton")
    closeButton.Name = "Close"
    closeButton.AnchorPoint = Vector2.new(1, 0)
    closeButton.Position = UDim2.fromScale(1, 0)
    closeButton.Size = UDim2.fromOffset(32, 32)
    closeButton.BackgroundColor3 = WARNING
    closeButton.TextColor3 = PARCHMENT
    closeButton.Font = Enum.Font.GothamBold
    closeButton.TextSize = 18
    closeButton.Text = "X"
    corner(closeButton, 8)
    closeButton.Parent = title
    closeButton.Activated:Connect(close)

    local order = 2
    label(panel, "Controls", 18, true, INK, order)
    for _, control in Guide.Controls do
        order += 1
        label(panel, `<b>{control.action}</b>   {controlFor(control)}`, 15, false, INK, order)
    end
    for _, section in Guide.Sections do
        order += 1
        label(panel, section.title, 18, true, INK, order)
        for _, line in section.lines do
            order += 1
            label(panel, `•  {line}`, 15, false, INK, order)
        end
    end

    gui = screen
end

local function open(board: BasePart)
    openBoard = board
    if gui ~= nil then
        gui.Enabled = true
    end
end

local function setUpBoard(instance: Instance)
    if not instance:IsA("BasePart") or instance:FindFirstChild("GuidePrompt") ~= nil then
        return
    end
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "GuidePrompt"
    prompt.ActionText = "Read"
    prompt.ObjectText = "Restorer's Guide"
    prompt.HoldDuration = 0
    prompt.MaxActivationDistance = PROMPT_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.Parent = instance
    prompt.Triggered:Connect(function()
        open(instance)
    end)
end

local function characterDistance(part: BasePart): number
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root == nil or not root:IsA("BasePart") then
        return math.huge
    end
    return (part:GetClosestPointOnSurface(root.Position) - root.Position).Magnitude
end

function GuideController.start()
    build(Players.LocalPlayer:WaitForChild("PlayerGui"))
    for _, instance in CollectionService:GetTagged(TAG) do
        setUpBoard(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUpBoard)

    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if openBoard ~= nil and not processed then
            if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
                close()
            end
        end
    end)

    local elapsed = 0
    RunService.Heartbeat:Connect(function(dt: number)
        elapsed += dt
        local board = openBoard
        if board == nil or elapsed < 0.25 then
            return
        end
        elapsed = 0
        if board.Parent == nil or characterDistance(board) > CLOSE_DISTANCE then
            close()
        end
    end)
end

return GuideController
