--!strict

--[[
    The Restorer's Guide: a small book of controls and the basics, one topic per page,
    opened from the Camp notice board
    (any part tagged "GuideBoard"). Purely local: the prompt and panel live on the
    client, so the server isn't involved.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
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

local PAPER = Color3.fromHex("#FBF4E4")
local PAGE_TURN_SECONDS = 0.12

local pageNumber = 1
local turning = false
local pageFrame: Frame? = nil
local pageContent: ScrollingFrame? = nil
local pageLabel: TextLabel? = nil
local prevButton: TextButton? = nil
local nextButton: TextButton? = nil

local function button(parent: Instance, name: string, text: string): TextButton
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.fromOffset(110, 34)
    b.BackgroundColor3 = BRASS
    b.TextColor3 = PARCHMENT
    b.Font = Enum.Font.FredokaOne
    b.TextSize = 17
    b.Text = text
    b.AutoButtonColor = true
    corner(b, 8)
    b.Parent = parent
    return b
end

-- Fills the page with one page of the book.
local function renderPage()
    local content = pageContent
    if content == nil then
        return
    end
    for _, child in content:GetChildren() do
        if child:IsA("TextLabel") then
            child:Destroy()
        end
    end
    content.CanvasPosition = Vector2.zero
    local page = Guide.Pages[pageNumber]
    label(content, page.title, 20, true, INK, 0)
    local order = 0
    if page.controls then
        for _, control in Guide.Controls do
            order += 1
            label(content, `<b>{control.action}</b>   {controlFor(control)}`, 15, false, INK, order)
        end
    end
    for _, line in page.lines do
        order += 1
        label(content, `•  {line}`, 15, false, INK, order)
    end

    local count = #Guide.Pages
    if pageLabel ~= nil then
        pageLabel.Text = `Page {pageNumber} of {count}`
    end
    if prevButton ~= nil then
        prevButton.Visible = pageNumber > 1
    end
    if nextButton ~= nil then
        nextButton.Visible = pageNumber < count
    end
end

-- Turns the page like a book: the page folds away towards its spine, the next page
-- is drawn, and it unfolds again.
local function turn(delta: number)
    local target = Guide.turn(pageNumber, delta)
    local frame = pageFrame
    if target == pageNumber or turning or frame == nil then
        return
    end
    turning = true
    -- Forward turns fold towards the left (the spine), backward turns towards the right.
    local spine = if delta > 0 then 0 else 1
    frame.AnchorPoint = Vector2.new(spine, 0)
    frame.Position = UDim2.fromScale(spine, 0)
    local info = TweenInfo.new(PAGE_TURN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    local fold = TweenService:Create(frame, info, { Size = UDim2.fromScale(0, 1) })
    fold:Play()
    fold.Completed:Once(function()
        pageNumber = target
        renderPage()
        local other = 1 - spine
        frame.AnchorPoint = Vector2.new(other, 0)
        frame.Position = UDim2.fromScale(other, 0)
        local unfold = TweenService:Create(
            frame,
            TweenInfo.new(PAGE_TURN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Size = UDim2.fromScale(1, 1) }
        )
        unfold:Play()
        unfold.Completed:Once(function()
            turning = false
        end)
    end)
end

local function build(playerGui: Instance)
    local screen = Instance.new("ScreenGui")
    screen.Name = "GuidePanel"
    UiScale.attach(screen)
    screen.ResetOnSpawn = false
    screen.Enabled = false
    screen.DisplayOrder = 5
    screen.Parent = playerGui

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Size = UDim2.fromOffset(460, 500)
    panel.BackgroundColor3 = PARCHMENT
    panel.Parent = screen
    corner(panel, 12)
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 3
    stroke.Parent = panel
    local padding = Instance.new("UIPadding")
    for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
        (padding :: any)[side] = UDim.new(0, 14)
    end
    padding.Parent = panel

    -- Header: title, subtitle and the close button.
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.BackgroundTransparency = 1
    header.Size = UDim2.new(1, 0, 0, 52)
    header.Parent = panel
    local headerLayout = Instance.new("UIListLayout")
    headerLayout.SortOrder = Enum.SortOrder.LayoutOrder
    headerLayout.Parent = header
    label(header, Guide.Title, 24, true, INK, 0)
    label(header, Guide.Subtitle, 14, false, MUTED, 1)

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
    closeButton.ZIndex = 3
    corner(closeButton, 8)
    closeButton.Parent = panel
    closeButton.Activated:Connect(close)

    -- The page itself, between the header and the footer.
    local holder = Instance.new("Frame")
    holder.Name = "PageHolder"
    holder.BackgroundTransparency = 1
    holder.Position = UDim2.fromOffset(0, 60)
    holder.Size = UDim2.new(1, 0, 1, -110)
    holder.ClipsDescendants = true
    holder.Parent = panel

    local page = Instance.new("Frame")
    page.Name = "Page"
    page.BackgroundColor3 = PAPER
    page.Size = UDim2.fromScale(1, 1)
    page.ClipsDescendants = true
    page.Parent = holder
    corner(page, 8)
    local pageStroke = Instance.new("UIStroke")
    pageStroke.Color = Color3.fromHex("#E2D3B3")
    pageStroke.Thickness = 1
    pageStroke.Parent = page

    -- Scrolls only if a page is ever too long for a small screen.
    local content = Instance.new("ScrollingFrame")
    content.Name = "Content"
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.Size = UDim2.fromScale(1, 1)
    content.CanvasSize = UDim2.fromScale(0, 0)
    content.AutomaticCanvasSize = Enum.AutomaticSize.Y
    content.ScrollBarThickness = 4
    content.ScrollBarImageColor3 = BRASS
    content.Parent = page
    local contentPadding = Instance.new("UIPadding")
    for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
        (contentPadding :: any)[side] = UDim.new(0, 12)
    end
    contentPadding.Parent = content
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = content

    -- Footer: previous, page number, next.
    local footer = Instance.new("Frame")
    footer.Name = "Footer"
    footer.BackgroundTransparency = 1
    footer.AnchorPoint = Vector2.new(0, 1)
    footer.Position = UDim2.fromScale(0, 1)
    footer.Size = UDim2.new(1, 0, 0, 38)
    footer.Parent = panel
    local prev = button(footer, "Previous", "◀  Back")
    prev.Position = UDim2.fromScale(0, 0)
    prev.Activated:Connect(function()
        turn(-1)
    end)
    local nextPage = button(footer, "Next", "Next  ▶")
    nextPage.AnchorPoint = Vector2.new(1, 0)
    nextPage.Position = UDim2.fromScale(1, 0)
    nextPage.Activated:Connect(function()
        turn(1)
    end)
    local number = Instance.new("TextLabel")
    number.Name = "PageNumber"
    number.BackgroundTransparency = 1
    number.AnchorPoint = Vector2.new(0.5, 0.5)
    number.Position = UDim2.fromScale(0.5, 0.5)
    number.Size = UDim2.fromOffset(140, 30)
    number.Font = Enum.Font.GothamMedium
    number.TextSize = 14
    number.TextColor3 = MUTED
    number.Parent = footer

    pageFrame = page
    pageContent = content
    pageLabel = number
    prevButton = prev
    nextButton = nextPage
    gui = screen
    renderPage()
end

local function open(board: BasePart)
    openBoard = board
    -- The book always opens on its first page.
    pageNumber = 1
    renderPage()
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
            elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.ButtonR1 then
                turn(1)
            elseif input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.ButtonL1 then
                turn(-1)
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
