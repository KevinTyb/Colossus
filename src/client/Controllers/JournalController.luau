--!strict

--[[
    The Journal: the player's hidden discoveries.

    Press J (keyboard), D-pad up (gamepad) or the Journal button (touch) to open it.
    It lists all ten discoveries: found ones with their entry, missing ones as "???"
    with where to look and a hint. A find shows a short card, and once a discovery is
    in the Journal its Examine prompt is hidden for this player.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Discoveries = require(Shared:WaitForChild("Config"):WaitForChild("Discoveries"))
local Journal = require(Shared:WaitForChild("Discoveries"):WaitForChild("Journal"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)

local ACTION = "Journal"
local PARCHMENT = Color3.fromHex("#F4EBD8")
local PAPER = Color3.fromHex("#FBF4E4")
local INK = Color3.fromHex("#2B2A33")
local BRASS = Color3.fromHex("#C8963E")
local GOLD = Color3.fromHex("#E8C27A")
local MUTED = Color3.fromHex("#8A8377")
local WARNING = Color3.fromHex("#C9553F")
local CARD_SECONDS = 6

local JournalController = {}

local panelGui: ScreenGui? = nil
local list: ScrollingFrame? = nil
local header: TextLabel? = nil
local cardGui: ScreenGui? = nil
local cardGeneration = 0

local function corner(parent: Instance, radius: number)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
end

local function pad(parent: Instance, pixels: number)
    local padding = Instance.new("UIPadding")
    for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
        (padding :: any)[side] = UDim.new(0, pixels)
    end
    padding.Parent = parent
end

local function text(
    parent: Instance,
    value: string,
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
    l.Text = value
    l.LayoutOrder = order
    l.Parent = parent
    return l
end

-- Fills the list from the player's found discoveries.
local function render()
    local content, title = list, header
    local state = StateController.get()
    if content == nil or title == nil then
        return
    end
    local found: Journal.Found = if state ~= nil and state.discoveries ~= nil then state.discoveries else {}
    for _, child in content:GetChildren() do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    local earned = Journal.title(found)
    title.Text = `Discoveries  {Journal.count(found)} / {Journal.total()}`
        .. (if earned ~= nil then `   <font color="#C8963E">Title: {earned}</font>` else "")
    for order, id: Discoveries.DiscoveryId in Discoveries.order do
        local definition = Discoveries.get(id)
        local isFound = Journal.has(found, id)
        local entry = Instance.new("Frame")
        entry.LayoutOrder = order
        entry.Size = UDim2.fromScale(1, 0)
        entry.AutomaticSize = Enum.AutomaticSize.Y
        entry.BackgroundColor3 = PAPER
        corner(entry, 6)
        local stroke = Instance.new("UIStroke")
        stroke.Color = if isFound then GOLD else Color3.fromHex("#E2D3B3")
        stroke.Thickness = if isFound then 2 else 1
        stroke.Parent = entry
        pad(entry, 10)
        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 3)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = entry
        if isFound then
            text(entry, definition.displayName, 17, true, INK, 1)
            text(entry, definition.location, 13, false, BRASS, 2)
            text(entry, definition.entry, 14, false, INK, 3)
        else
            text(entry, "???", 17, true, MUTED, 1)
            text(entry, definition.location, 13, false, BRASS, 2)
            text(entry, `<i>{definition.hint}</i>`, 14, false, MUTED, 3)
        end
        entry.Parent = content
    end
end

local function close()
    if panelGui ~= nil then
        panelGui.Enabled = false
    end
    GuiService.SelectedObject = nil
end

local function toggle()
    local gui = panelGui
    if gui == nil then
        return
    end
    if gui.Enabled then
        close()
    else
        render()
        gui.Enabled = true
    end
end

local function buildPanel(playerGui: Instance)
    local screen = Instance.new("ScreenGui")
    screen.Name = "Journal"
    screen.ResetOnSpawn = false
    screen.Enabled = false
    screen.DisplayOrder = 20
    screen.Parent = playerGui
    UiScale.attach(screen)

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Size = UDim2.fromOffset(460, 480)
    panel.BackgroundColor3 = PARCHMENT
    panel.Parent = screen
    corner(panel, 12)
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 3
    stroke.Parent = panel
    pad(panel, 14)

    text(panel, "Restorer's Journal", 24, true, INK, 0).Size = UDim2.new(1, -40, 0, 28)
    local count = text(panel, "", 14, false, MUTED, 1)
    count.Position = UDim2.fromOffset(0, 30)
    count.Size = UDim2.new(1, -40, 0, 18)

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
    closeButton.Parent = panel
    closeButton.Activated:Connect(close)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Entries"
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.Position = UDim2.fromOffset(0, 60)
    scroll.Size = UDim2.new(1, 0, 1, -60)
    scroll.CanvasSize = UDim2.fromScale(0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = BRASS
    scroll.Parent = panel
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll
    local scrollPad = Instance.new("UIPadding")
    scrollPad.PaddingRight = UDim.new(0, 8)
    scrollPad.Parent = scroll

    panelGui = screen
    list = scroll
    header = count
end

-- A short card at the top of the screen for a new find.
local function showFind(id: Discoveries.DiscoveryId, xp: number, completed: boolean)
    local gui = cardGui
    if gui == nil then
        return
    end
    for _, child in gui:GetChildren() do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    cardGeneration += 1
    local generation = cardGeneration
    local definition = Discoveries.get(id)
    local state = StateController.get()
    local found = if state ~= nil and state.discoveries ~= nil then Journal.count(state.discoveries) else 0
    -- The new state may not have arrived yet; this find counts either way.
    if state == nil or state.discoveries == nil or not Journal.has(state.discoveries, id) then
        found += 1
    end

    local card = Instance.new("Frame")
    card.AnchorPoint = Vector2.new(0.5, 0)
    card.Position = UDim2.new(0.5, 0, 0, 90)
    card.Size = UDim2.fromOffset(380, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = INK
    card.BackgroundTransparency = 0.1
    corner(card, 10)
    local stroke = Instance.new("UIStroke")
    stroke.Color = GOLD
    stroke.Thickness = 2
    stroke.Parent = card
    pad(card, 12)
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 4)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.Parent = card
    local heading = text(card, "DISCOVERY", 13, true, GOLD, 1)
    heading.TextXAlignment = Enum.TextXAlignment.Center
    local name = text(card, definition.displayName, 22, true, PARCHMENT, 2)
    name.TextXAlignment = Enum.TextXAlignment.Center
    local footer = text(
        card,
        `+{xp} XP  ·  Journal {found}/{Journal.total()}  ·  press J to read`,
        13,
        false,
        Color3.fromHex("#BFB6A5"),
        3
    )
    footer.TextXAlignment = Enum.TextXAlignment.Center
    if completed then
        local done = text(card, `Collection complete! Title earned: {Discoveries.CollectionTitle}`, 15, true, GOLD, 4)
        done.TextXAlignment = Enum.TextXAlignment.Center
    end
    card.Parent = gui

    task.delay(CARD_SECONDS, function()
        if generation ~= cardGeneration or card.Parent == nil then
            return
        end
        local fade = TweenInfo.new(0.5)
        TweenService:Create(card, fade, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
        for _, child in card:GetChildren() do
            if child:IsA("TextLabel") then
                TweenService:Create(child, fade, { TextTransparency = 1 }):Play()
            end
        end
        task.delay(0.6, function()
            if generation == cardGeneration then
                card:Destroy()
            end
        end)
    end)
end

-- Hides the Examine prompt on discoveries this player already has.
local function applyPrompts()
    local state = StateController.get()
    local found: Journal.Found = if state ~= nil and state.discoveries ~= nil then state.discoveries else {}
    for _, part in CollectionService:GetTagged("Discovery") do
        local id = part:GetAttribute("DiscoveryId")
        local prompt = part:FindFirstChild("DiscoveryPrompt")
        if prompt ~= nil and prompt:IsA("ProximityPrompt") and Discoveries.isDiscoveryId(id) then
            prompt.Enabled = not Journal.has(found, id :: Discoveries.DiscoveryId)
        end
    end
end

local function onAction(_name: string, inputState: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if inputState == Enum.UserInputState.Begin then
        toggle()
    end
    return Enum.ContextActionResult.Pass
end

function JournalController.start(remotes: Folder)
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    buildPanel(playerGui)
    local cards = Instance.new("ScreenGui")
    cards.Name = "DiscoveryCard"
    cards.ResetOnSpawn = false
    cards.DisplayOrder = 15
    cards.Parent = playerGui
    UiScale.attach(cards)
    cardGui = cards

    ContextActionService:BindAction(ACTION, onAction, true, Enum.KeyCode.J, Enum.KeyCode.DPadUp)
    ContextActionService:SetTitle(ACTION, "Journal")
    ContextActionService:SetPosition(ACTION, UDim2.new(1, -290, 1, -60))
    -- Keep the word on one line on small phones: shrink it to fit instead of wrapping.
    local button = ContextActionService:GetButton(ACTION)
    local title = if button ~= nil then button:FindFirstChild("ActionTitle") else nil
    if title ~= nil and title:IsA("TextLabel") then
        title.TextWrapped = false
        title.TextScaled = true
        title.Size = UDim2.fromScale(0.86, 0.5)
        title.Position = UDim2.fromScale(0.07, 0.25)
    end

    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        local gui = panelGui
        if gui ~= nil and gui.Enabled and not processed then
            if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
                close()
            end
        end
    end)

    local discovered = remotes:WaitForChild(Remotes.Discovered) :: RemoteEvent
    discovered.OnClientEvent:Connect(function(id: unknown, xp: unknown, completed: unknown)
        if Discoveries.isDiscoveryId(id) and type(xp) == "number" then
            showFind(id :: Discoveries.DiscoveryId, xp, completed == true)
        end
    end)

    StateController.subscribe(function()
        applyPrompts()
        local gui = panelGui
        if gui ~= nil and gui.Enabled then
            render()
        end
    end)
    -- With streaming on, discoveries and their prompts can arrive after the state.
    CollectionService:GetInstanceAddedSignal("Discovery"):Connect(function(instance: Instance)
        applyPrompts()
        instance.ChildAdded:Connect(applyPrompts)
    end)
    for _, instance in CollectionService:GetTagged("Discovery") do
        instance.ChildAdded:Connect(applyPrompts)
    end
end

return JournalController
