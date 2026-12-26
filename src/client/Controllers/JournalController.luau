--!strict

--[[
    The Journal: the player's hidden discoveries.

    Press J (keyboard), D-pad up (gamepad) or the Journal button (touch) to open it.
    It lists all ten discoveries: found ones with their entry, missing ones as "???"
    with where to look and a hint. A find shows a short card, and once a discovery is
    in the Journal its Examine prompt is hidden for this player.

    Once Echo is awake it has a second page: the titles you have earned and the looks of your
    sword (tap the one you want to wear), what Echo does for you, and the old writing that only Echo can read, with the
    last Restorer's letter at the end of it.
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
local EchoGifts = require(Shared:WaitForChild("Config"):WaitForChild("EchoGifts"))
local Journal = require(Shared:WaitForChild("Discoveries"):WaitForChild("Journal"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local SwordLooks = require(Shared:WaitForChild("Config"):WaitForChild("SwordLooks"))
local Titles = require(Shared:WaitForChild("Progression"):WaitForChild("Titles"))
local Writings = require(Shared:WaitForChild("Config"):WaitForChild("Writings"))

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
local OWL_FLAG: PlayerFlags.FlagId = "EchoAwake"
-- Where the entries begin (pixels down the panel), without the page buttons and with them.
local ENTRIES_AT, ENTRIES_UNDER_PAGES = 60, 98

type Page = "Discoveries" | "Echo"
local PAGES: { Page } = { "Discoveries", "Echo" }

local JournalController = {}

local panelGui: ScreenGui? = nil
local list: ScrollingFrame? = nil
local header: TextLabel? = nil
local cardGui: ScreenGui? = nil
local cardGeneration = 0
local page: Page = "Discoveries"
local pageBar: Frame? = nil
local pageButtons: { [string]: TextButton } = {}
local wearTitle: RemoteEvent? = nil
local wearBlade: RemoteEvent? = nil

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

-- One box in the list, bright once what is in it is found.
local function box(order: number, isFound: boolean, gap: number?): Frame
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
    layout.Padding = UDim.new(0, gap or 3)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = entry
    return entry
end

-- Something to wear, such as a title: what you wear is filled in.
local function choiceButton(parent: Instance, order: number, label: string, isWorn: boolean, choose: () -> ())
    local button = Instance.new("TextButton")
    button.LayoutOrder = order
    button.Size = UDim2.new(1, 0, 0, 34)
    button.BackgroundColor3 = if isWorn then BRASS else PARCHMENT
    button.TextColor3 = if isWorn then PARCHMENT else INK
    button.Font = Enum.Font.GothamBold
    button.TextSize = 15
    button.Text = label
    corner(button, 8)
    local edge = Instance.new("UIStroke")
    edge.Color = BRASS
    edge.Thickness = 1.5
    edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    edge.Parent = button
    button.Parent = parent
    button.Activated:Connect(function()
        if not isWorn then
            choose()
        end
    end)
end

local function chooseTitle(choice: Titles.Choice)
    if wearTitle ~= nil then
        wearTitle:FireServer(choice)
    end
end

local function chooseBlade(choice: SwordLooks.LookId)
    if wearBlade ~= nil then
        wearBlade:FireServer(choice)
    end
end

-- The page about Echo.
local function renderEcho(content: Instance, state: Remotes.StateSnapshot)
    local worn = Titles.worn(state.wearing.title, state.flags, state.discoveries)
    local titles = box(1, true, 7)
    text(titles, "Your titles", 17, true, INK, 1)
    text(titles, "Other players see the one you wear over your name.", 13, false, BRASS, 2)
    for i, title in Titles.earned(state.flags, state.discoveries) do
        local isWorn = worn ~= nil and worn.id == title.id
        choiceButton(titles, 2 + i, if isWorn then `{title.name}  ·  worn` else title.name, isWorn, function()
            chooseTitle(title.id)
        end)
    end
    choiceButton(titles, 90, "No title", worn == nil, function()
        chooseTitle("None")
    end)
    titles.Parent = content

    local blade = SwordLooks.worn(state.wearing.blade, state.flags)
    local blades = box(2, true, 7)
    text(blades, "Your sword", 17, true, INK, 1)
    text(blades, blade.line, 13, false, BRASS, 2)
    for i, look in SwordLooks.all do
        if SwordLooks.isEarned(look.id, state.flags) then
            local isWorn = look.id == blade.id
            choiceButton(blades, 2 + i, if isWorn then `{look.name}  ·  worn` else look.name, isWorn, function()
                chooseBlade(look.id)
            end)
        end
    end
    blades.Parent = content

    local gifts = box(3, true)
    text(gifts, "What Echo gives you", 17, true, INK, 1)
    for i, gift in EchoGifts.all do
        text(gifts, gift.name, 14, true, BRASS, i * 2)
        text(gifts, gift.line, 14, false, INK, i * 2 + 1)
    end
    gifts.Parent = content

    for i, writing in Writings.all do
        local isRead = Writings.isRead(state.flags, writing.id)
        local entry = box(10 + i, isRead)
        text(entry, if isRead then writing.title else "???", 17, true, if isRead then INK else MUTED, 1)
        text(entry, writing.place, 13, false, BRASS, 2)
        if isRead then
            for j, line in writing.lines do
                text(entry, `<i>{line}</i>`, 14, false, INK, 2 + j)
            end
        else
            text(entry, `<i>{writing.hint}</i>`, 14, false, MUTED, 3)
        end
        entry.Parent = content
    end
end

-- Shows the page buttons once there is a second page, and which one is open.
local function renderPages(hasEcho: boolean)
    local bar, content = pageBar, list
    if bar == nil or content == nil then
        return
    end
    bar.Visible = hasEcho
    local top = if hasEcho then ENTRIES_UNDER_PAGES else ENTRIES_AT
    content.Position = UDim2.fromOffset(0, top)
    content.Size = UDim2.new(1, 0, 1, -top)
    for name, button in pageButtons do
        button.BackgroundColor3 = if name == page then BRASS else PARCHMENT
        button.TextColor3 = if name == page then PARCHMENT else INK
    end
end

-- Fills the list with the open page.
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
    local hasEcho = state ~= nil and state.flags[OWL_FLAG] == true
    if not hasEcho then
        page = "Discoveries"
    end
    renderPages(hasEcho)
    if state ~= nil and page == "Echo" then
        title.Text = `Old writing  {Writings.count(state.flags)} / {Writings.total}`
        renderEcho(content, state)
        return
    end
    local earned = Journal.title(found)
    title.Text = `Discoveries  {Journal.count(found)} / {Journal.total()}`
        .. (if earned ~= nil then `   <font color="#C8963E">Title: {earned}</font>` else "")
    for order, id: Discoveries.DiscoveryId in Discoveries.order do
        local definition = Discoveries.get(id)
        local isFound = Journal.has(found, id)
        local entry = box(order, isFound)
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

    -- The pages, side by side under the title.
    local bar = Instance.new("Frame")
    bar.Name = "Pages"
    bar.BackgroundTransparency = 1
    bar.Position = UDim2.fromOffset(0, 56)
    bar.Size = UDim2.new(1, 0, 0, 34)
    bar.Visible = false
    bar.Parent = panel
    local barLayout = Instance.new("UIListLayout")
    barLayout.FillDirection = Enum.FillDirection.Horizontal
    barLayout.Padding = UDim.new(0, 6)
    barLayout.SortOrder = Enum.SortOrder.LayoutOrder
    barLayout.Parent = bar
    for i, name: Page in PAGES do
        local button = Instance.new("TextButton")
        button.Name = name
        button.LayoutOrder = i
        button.Size = UDim2.new(1 / #PAGES, -6 * (#PAGES - 1) / #PAGES, 1, 0)
        button.Font = Enum.Font.GothamBold
        button.TextSize = 15
        button.Text = name
        corner(button, 8)
        local edge = Instance.new("UIStroke")
        edge.Color = BRASS
        edge.Thickness = 1.5
        edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        edge.Parent = button
        button.Parent = bar
        button.Activated:Connect(function()
            page = name
            render()
            if list ~= nil then
                list.CanvasPosition = Vector2.zero
            end
        end)
        pageButtons[name] = button
    end
    pageBar = bar

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Entries"
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.Position = UDim2.fromOffset(0, ENTRIES_AT)
    scroll.Size = UDim2.new(1, 0, 1, -ENTRIES_AT)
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

    wearTitle = remotes:WaitForChild(Remotes.WearTitle) :: RemoteEvent
    wearBlade = remotes:WaitForChild(Remotes.WearBlade) :: RemoteEvent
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
