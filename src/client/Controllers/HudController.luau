--!strict

--[[
    Minimal HUD: level and XP, storage counts, the Groundskeeper objective, and short notices.
    Placeholder styling with the art bible UI colours; final UI comes later.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Objectives = require(Shared:WaitForChild("Objectives"):WaitForChild("Objectives"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local QuestItems = require(Shared:WaitForChild("Config"):WaitForChild("QuestItems"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local StateController = require(script.Parent.StateController)

local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local TEAL = Color3.fromHex("#12A89A")
local WARNING = Color3.fromHex("#C9553F")
local NOTICE_SECONDS = 3.5
local MAX_NOTICES = 4

local HudController = {}

local function panel(name: string, parent: Instance, position: UDim2, anchor: Vector2, width: number): Frame
    local frame = Instance.new("Frame")
    frame.Name = name
    frame.AnchorPoint = anchor
    frame.Position = position
    frame.Size = UDim2.fromOffset(width, 0)
    frame.AutomaticSize = Enum.AutomaticSize.Y
    frame.BackgroundColor3 = PARCHMENT
    frame.BackgroundTransparency = 0.08
    frame.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = frame
    local stroke = Instance.new("UIStroke")
    stroke.Color = INK
    stroke.Thickness = 2
    stroke.Parent = frame
    local padding = Instance.new("UIPadding")
    for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
        (padding :: any)[side] = UDim.new(0, 10)
    end
    padding.Parent = frame
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 4)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = frame
    return frame
end

local function textLine(parent: Instance, text: string, order: number, bold: boolean?, color: Color3?): TextLabel
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, 0, 0, if bold then 22 else 18)
    label.AutomaticSize = Enum.AutomaticSize.Y
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = if bold then Enum.Font.FredokaOne else Enum.Font.GothamMedium
    label.TextSize = if bold then 20 else 15
    label.TextColor3 = color or INK
    label.RichText = true
    label.Text = text
    label.LayoutOrder = order
    label.Parent = parent
    return label
end

local function clearLines(frame: Frame)
    for _, child in frame:GetChildren() do
        if child:IsA("TextLabel") then
            child:Destroy()
        end
    end
end

local function renderStorage(frame: Frame, state: Remotes.StateSnapshot)
    clearLines(frame)
    textLine(frame, "Storage", 0, true)
    local order = 1
    for _, itemId: Items.ItemId in Items.order do
        local count = state.inventory[itemId]
        if count ~= nil and count > 0 then
            textLine(frame, `{Items.get(itemId).displayName}  <b>{count}</b> / {state.capacity}`, order)
            order += 1
        end
    end
    for questItemId: QuestItems.QuestItemId in QuestItems.definitions do
        if state.questItems[questItemId] == true then
            textLine(frame, `◆ {QuestItems.get(questItemId).displayName}`, order, false, TEAL)
            order += 1
        end
    end
    if order == 1 then
        textLine(frame, "Empty. Mine deposits in the Grove.", order)
    end
end

local function renderObjective(frame: Frame, state: Remotes.StateSnapshot)
    clearLines(frame)
    local colossusId: Colossi.ColossusId = "Groundskeeper"
    local colossus = Colossi.get(colossusId)
    local progress = state.restoration[colossusId]

    -- The one next step, always at the top, so a new player never has to work it out.
    local nextStep = Objectives.next(state)
    textLine(frame, `▶ {nextStep.title}`, -3, true, TEAL)
    if nextStep.detail ~= "" then
        textLine(frame, nextStep.detail, -2)
    end

    if progress ~= nil and progress.awakened then
        return
    end

    local heading = textLine(frame, `Restore {colossus.displayName}`, 0, true)
    heading.TextSize = 16
    for i, component in colossus.components do
        local restored = progress ~= nil and progress.restored[component.id] == true
        if restored then
            textLine(frame, `✓ {component.displayName}`, i, false, TEAL)
        else
            local needs: { string } = {}
            for _, itemId: Items.ItemId in Items.order do
                local amount = component.cost[itemId]
                if amount ~= nil then
                    local have = math.min(state.inventory[itemId] or 0, amount)
                    local where = if have < amount and Items.get(itemId).category == "Component"
                        then " (craft at the Camp workbench)"
                        else ""
                    table.insert(needs, `{Items.get(itemId).displayName} {have}/{amount}{where}`)
                end
            end
            local questItem: QuestItems.QuestItemId? = component.questItem
            if questItem ~= nil then
                local held = state.questItems[questItem] == true
                table.insert(needs, `{QuestItems.get(questItem).displayName} {if held then "✓" else "(find it)"}`)
            end
            textLine(frame, `○ {component.displayName}: {table.concat(needs, ", ")}`, i)
        end
    end
end

type LevelBar = { title: TextLabel, fill: Frame, detail: TextLabel }

local function buildLevelBar(parent: Instance): LevelBar
    local frame = panel("Level", parent, UDim2.new(0.5, 0, 0, 16), Vector2.new(0.5, 0), 240)
    local title = textLine(frame, "Level 1", 0, true)
    title.TextXAlignment = Enum.TextXAlignment.Center

    local track = Instance.new("Frame")
    track.Name = "XpTrack"
    track.LayoutOrder = 1
    track.Size = UDim2.new(1, 0, 0, 10)
    track.BackgroundColor3 = INK
    track.BackgroundTransparency = 0.75
    track.Parent = frame
    local trackCorner = Instance.new("UICorner")
    trackCorner.CornerRadius = UDim.new(1, 0)
    trackCorner.Parent = track
    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = TEAL
    fill.Parent = track
    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = fill

    local detail = textLine(frame, "", 2)
    detail.TextXAlignment = Enum.TextXAlignment.Center
    detail.TextSize = 13
    return { title = title, fill = fill, detail = detail }
end

local function renderLevel(bar: LevelBar, state: Remotes.StateSnapshot)
    local progress = Progression.progress(state.xp)
    bar.title.Text = `Level {progress.level}`
    if progress.xpForLevel == 0 then
        bar.fill.Size = UDim2.fromScale(1, 1)
        bar.detail.Text = `Master Restorer · {state.xp} XP`
    else
        local ratio = progress.xpIntoLevel / progress.xpForLevel
        TweenService:Create(bar.fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(ratio, 1) }):Play()
        bar.detail.Text = `{progress.xpIntoLevel} / {progress.xpForLevel} XP`
    end
end

function HudController.start(remotes: Folder)
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    local gui = Instance.new("ScreenGui")
    gui.Name = "ColossusHud"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    gui.Parent = playerGui

    local storage = panel("Storage", gui, UDim2.fromOffset(16, 16), Vector2.new(0, 0), 230)
    local objective = panel("Objective", gui, UDim2.new(1, -16, 0, 16), Vector2.new(1, 0), 340)
    local levelBar = buildLevelBar(gui)
    textLine(storage, "Loading your data…", 0)

    local notices = Instance.new("Frame")
    notices.Name = "Notices"
    notices.BackgroundTransparency = 1
    notices.AnchorPoint = Vector2.new(0.5, 1)
    notices.Position = UDim2.new(0.5, 0, 1, -110)
    notices.Size = UDim2.fromOffset(460, 200)
    notices.Parent = gui
    local noticeLayout = Instance.new("UIListLayout")
    noticeLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    noticeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    noticeLayout.Padding = UDim.new(0, 6)
    noticeLayout.SortOrder = Enum.SortOrder.LayoutOrder
    noticeLayout.Parent = notices

    local noticeCount = 0
    local function showNotice(text: string, kind: string)
        noticeCount += 1
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromOffset(0, 32)
        label.AutomaticSize = Enum.AutomaticSize.X
        label.BackgroundColor3 = if kind == "Warning" then WARNING elseif kind == "Success" then TEAL else INK
        label.TextColor3 = PARCHMENT
        label.Font = Enum.Font.GothamBold
        label.TextSize = 17
        label.Text = `  {text}  `
        label.LayoutOrder = noticeCount
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = label
        label.Parent = notices

        local labels: { TextLabel } = {}
        for _, child in notices:GetChildren() do
            if child:IsA("TextLabel") then
                table.insert(labels, child)
            end
        end
        if #labels > MAX_NOTICES then
            table.sort(labels, function(a, b)
                return a.LayoutOrder < b.LayoutOrder
            end)
            labels[1]:Destroy()
        end

        task.delay(NOTICE_SECONDS, function()
            if label.Parent == nil then
                return
            end
            local fade = TweenService:Create(label, TweenInfo.new(0.4), {
                BackgroundTransparency = 1,
                TextTransparency = 1,
            })
            fade:Play()
            fade.Completed:Wait()
            label:Destroy()
        end)
    end

    local noticeEvent = remotes:WaitForChild(Remotes.Notice) :: RemoteEvent
    noticeEvent.OnClientEvent:Connect(function(text: any, kind: any)
        if type(text) == "string" then
            showNotice(text, if type(kind) == "string" then kind else "Info")
        end
    end)

    local levelUpEvent = remotes:WaitForChild(Remotes.LevelUp) :: RemoteEvent
    levelUpEvent.OnClientEvent:Connect(function()
        -- A short brass flash on the level title.
        levelBar.title.TextColor3 = Color3.fromHex("#C8963E")
        TweenService:Create(levelBar.title, TweenInfo.new(1.2), { TextColor3 = INK }):Play()
    end)

    StateController.subscribe(function(state)
        renderLevel(levelBar, state)
        renderStorage(storage, state)
        renderObjective(objective, state)
    end)
end

return HudController
