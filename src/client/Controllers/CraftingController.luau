--!strict

--[[
    The crafting panel, opened from a workbench's "Craft" prompt.

    The panel only shows what the server last sent and asks the server to craft.
    The server checks the recipe, the player's level, their items and that they are
    at a workbench, then replies with a notice and new state.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Crafting = require(Shared:WaitForChild("Crafting"):WaitForChild("Crafting"))
local Items = require(Config:WaitForChild("Items"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local StateController = require(script.Parent.StateController)

local UiScale = require(script.Parent.UiScale)

local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local TEAL = Color3.fromHex("#12A89A")
local BRASS = Color3.fromHex("#C8963E")
local MUTED = Color3.fromHex("#8A8377")
local WARNING = Color3.fromHex("#C9553F")

local PROMPT_NAME = "CraftPrompt"
-- The panel closes when the player walks further than this from the bench.
local CLOSE_DISTANCE = 22
local CLICK_COOLDOWN = 0.25

local CraftingController = {}

local gui: ScreenGui? = nil
local list: Frame? = nil
local openBench: BasePart? = nil
local craftRequest: RemoteEvent? = nil
local lastClick = 0

local function corner(parent: Instance, radius: number)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
end

local function label(parent: Instance, text: string, size: number, bold: boolean, color: Color3): TextLabel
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
    l.Parent = parent
    return l
end

local function costText(recipe: Recipes.RecipeDefinition, inventory: { [Items.ItemId]: number }): string
    local parts: { string } = {}
    for _, itemId: Items.ItemId in Items.order do
        local amount = recipe.cost[itemId]
        if amount ~= nil then
            local have = inventory[itemId] or 0
            local colour = if have >= amount then "#12A89A" else "#C9553F"
            table.insert(
                parts,
                `{Items.get(itemId).displayName} <font color="{colour}"><b>{math.min(have, amount)}/{amount}</b></font>`
            )
        end
    end
    return table.concat(parts, "  ·  ")
end

local currentTab: Recipes.RecipeTab = "Parts"
local tabButtons: { [string]: TextButton? } = {}

local function canCraftNow(recipe: Recipes.RecipeDefinition, state: Remotes.StateSnapshot, level: number): boolean
    local ok = Crafting.canCraft(state.inventory, level, recipe.id, state.capacity, state.gauntletTier)
    return ok
end

-- One recipe: its name, what it needs and a note on the left, the button on the right.
local function recipeRow(recipe: Recipes.RecipeDefinition, index: number, state: Remotes.StateSnapshot, level: number)
    local container = list :: Frame
    local unlocked = level >= recipe.unlockLevel
    local canCraft, why = Crafting.canCraft(state.inventory, level, recipe.id, state.capacity, state.gauntletTier)
    local owned = why == "AlreadyOwned"
    local output: Items.ItemId? = recipe.output
    local have = if output ~= nil then state.inventory[output] or 0 else 0

    local row = Instance.new("Frame")
    row.Name = recipe.id
    row.LayoutOrder = index
    row.Size = UDim2.new(1, -8, 0, 0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    row.BackgroundColor3 = Color3.new(1, 1, 1)
    row.BackgroundTransparency = if unlocked then 0.55 else 0.8
    corner(row, 8)

    local text = Instance.new("Frame")
    text.Name = "Text"
    text.BackgroundTransparency = 1
    text.Position = UDim2.fromOffset(10, 0)
    text.Size = UDim2.new(1, -120, 0, 0)
    text.AutomaticSize = Enum.AutomaticSize.Y
    text.Parent = row
    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 8)
    padding.PaddingBottom = UDim.new(0, 8)
    padding.Parent = text
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 2)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = text

    local title = label(text, recipe.displayName, 18, true, if unlocked then INK else MUTED)
    title.LayoutOrder = 1
    if have > 0 then
        title.Text ..= `  <font size="14" color="#8A8377">(have {have})</font>`
    end
    local cost = label(text, costText(recipe, state.inventory), 14, false, if unlocked then INK else MUTED)
    cost.LayoutOrder = 2
    if recipe.note ~= nil then
        local note = label(text, recipe.note, 13, false, MUTED)
        note.LayoutOrder = 3
    end

    local button = Instance.new("TextButton")
    button.Name = "Craft"
    button.AnchorPoint = Vector2.new(1, 0.5)
    button.Position = UDim2.new(1, -10, 0.5, 0)
    button.Size = UDim2.fromOffset(92, 36)
    button.Font = Enum.Font.GothamBold
    button.TextSize = 15
    button.AutoButtonColor = canCraft
    corner(button, 8)
    if owned then
        button.Text = "Owned"
        button.BackgroundColor3 = PARCHMENT
        button.TextColor3 = MUTED
    elseif not unlocked then
        -- Visible from the start, so players know what's coming, but locked.
        button.Text = `Level {recipe.unlockLevel}`
        button.BackgroundColor3 = MUTED
        button.TextColor3 = PARCHMENT
    elseif canCraft then
        button.Text = if recipe.weaponTier ~= nil then "Reforge" else "Craft"
        button.BackgroundColor3 = TEAL
        button.TextColor3 = PARCHMENT
    else
        button.Text = if recipe.weaponTier ~= nil then "Reforge" else "Craft"
        button.BackgroundColor3 = PARCHMENT
        button.TextColor3 = MUTED
    end
    button.Activated:Connect(function()
        local now = os.clock()
        if now - lastClick < CLICK_COOLDOWN or craftRequest == nil then
            return
        end
        lastClick = now
        -- Ask even when the panel thinks it won't work: the server's notice explains why.
        craftRequest:FireServer(recipe.id)
    end)
    button.Parent = row
    row.Parent = container
    return button, canCraft
end

local function render(state: Remotes.StateSnapshot)
    local container = list
    if container == nil then
        return
    end
    for _, child in container:GetChildren() do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end

    local level = Progression.levelForXp(state.xp)
    -- Tabs: the open one highlighted, and a dot on any tab with something to craft now.
    for _, tab in Recipes.tabs do
        local button = tabButtons[tab.id]
        if button ~= nil then
            local ready = false
            for _, recipe in Recipes.onTab(tab.id) do
                ready = ready or canCraftNow(recipe, state, level)
            end
            local open = tab.id == currentTab
            button.Text = tab.title .. (if ready then "  •" else "")
            button.BackgroundColor3 = if open then BRASS else PARCHMENT
            button.TextColor3 = if open then PARCHMENT else INK
        end
    end

    local firstButton: TextButton? = nil
    for index, recipe in Recipes.onTab(currentTab) do
        local button, canCraft = recipeRow(recipe, index, state, level)
        if firstButton == nil and canCraft then
            firstButton = button
        end
    end

    if gui ~= nil and gui.Enabled and UserInputService.GamepadEnabled and GuiService.SelectedObject == nil then
        GuiService.SelectedObject = firstButton
    end
end

local function showTab(tab: Recipes.RecipeTab)
    currentTab = tab
    local state = StateController.get()
    if state ~= nil then
        render(state)
    end
    local container = list
    if container ~= nil and container.Parent ~= nil and container.Parent:IsA("ScrollingFrame") then
        container.Parent.CanvasPosition = Vector2.zero
    end
end

local function close()
    openBench = nil
    if gui ~= nil then
        gui.Enabled = false
    end
    GuiService.SelectedObject = nil
end

local function open(bench: BasePart)
    openBench = bench
    if gui ~= nil then
        gui.Enabled = true
    end
    GuiService.SelectedObject = nil
    local state = StateController.get()
    if state ~= nil then
        render(state)
    end
end

local function build(playerGui: Instance)
    local screen = Instance.new("ScreenGui")
    screen.Name = "CraftingPanel"
    UiScale.attach(screen)
    screen.ResetOnSpawn = false
    screen.Enabled = false
    screen.DisplayOrder = 5
    screen.Parent = playerGui

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Size = UDim2.fromOffset(480, 470)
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

    local title = label(panel, "Workbench", 24, true, INK)
    title.Position = UDim2.fromOffset(0, 0)
    local hint = label(panel, "Turn raw materials into parts for repairs.", 14, false, MUTED)
    hint.Position = UDim2.fromOffset(0, 32)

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

    -- The tabs.
    local tabBar = Instance.new("Frame")
    tabBar.Name = "Tabs"
    tabBar.BackgroundTransparency = 1
    tabBar.Position = UDim2.fromOffset(0, 58)
    tabBar.Size = UDim2.new(1, 0, 0, 34)
    tabBar.Parent = panel
    local tabLayout = Instance.new("UIListLayout")
    tabLayout.FillDirection = Enum.FillDirection.Horizontal
    tabLayout.Padding = UDim.new(0, 6)
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabLayout.Parent = tabBar
    local tabCount = #Recipes.tabs
    for i, tab in Recipes.tabs do
        local button = Instance.new("TextButton")
        button.Name = tab.id
        button.LayoutOrder = i
        button.Size = UDim2.new(1 / tabCount, -6 * (tabCount - 1) / tabCount, 1, 0)
        button.Font = Enum.Font.GothamBold
        button.TextSize = 15
        button.Text = tab.title
        button.BackgroundColor3 = PARCHMENT
        button.TextColor3 = INK
        corner(button, 8)
        local edge = Instance.new("UIStroke")
        edge.Color = BRASS
        edge.Thickness = 1.5
        edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        edge.Parent = button
        button.Parent = tabBar
        button.Activated:Connect(function()
            showTab(tab.id)
        end)
        tabButtons[tab.id] = button
    end

    -- The recipes, scrolling when a tab has more than fit.
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Scroll"
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.Position = UDim2.fromOffset(0, 102)
    scroll.Size = UDim2.new(1, 0, 1, -102)
    scroll.CanvasSize = UDim2.new()
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.ScrollBarThickness = 6
    scroll.ScrollBarImageColor3 = BRASS
    scroll.Parent = panel

    local rows = Instance.new("Frame")
    rows.Name = "Recipes"
    rows.BackgroundTransparency = 1
    rows.Size = UDim2.fromScale(1, 0)
    rows.AutomaticSize = Enum.AutomaticSize.Y
    rows.Parent = scroll
    local rowLayout = Instance.new("UIListLayout")
    rowLayout.Padding = UDim.new(0, 6)
    rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rowLayout.Parent = rows

    gui = screen
    list = rows
end

local function characterDistance(part: BasePart): number
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root == nil or not root:IsA("BasePart") then
        return math.huge
    end
    return (part:GetClosestPointOnSurface(root.Position) - root.Position).Magnitude
end

function CraftingController.start(remotes: Folder)
    build(Players.LocalPlayer:WaitForChild("PlayerGui"))
    craftRequest = remotes:WaitForChild(Remotes.CraftRequest) :: RemoteEvent

    ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
        local bench = prompt.Parent
        if prompt.Name == PROMPT_NAME and bench ~= nil and bench:IsA("BasePart") then
            open(bench)
        end
    end)

    StateController.subscribe(function(state)
        if openBench ~= nil then
            render(state)
        end
    end)

    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if openBench ~= nil and not processed then
            if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
                close()
            end
        end
    end)

    -- Close when the player walks away or the bench disappears.
    local elapsed = 0
    RunService.Heartbeat:Connect(function(dt: number)
        elapsed += dt
        local bench = openBench
        if bench == nil or elapsed < 0.25 then
            return
        end
        elapsed = 0
        if bench.Parent == nil or characterDistance(bench) > CLOSE_DISTANCE then
            close()
        end
    end)
end

return CraftingController
