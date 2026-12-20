--!strict

--[[
    Minimal HUD: level and XP, storage counts, the Groundskeeper objective, and short notices.
    Placeholder styling with the art bible UI colours; final UI comes later.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Objectives = require(Shared:WaitForChild("Objectives"):WaitForChild("Objectives"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local QuestItems = require(Shared:WaitForChild("Config"):WaitForChild("QuestItems"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local HudLayout = require(Shared:WaitForChild("Ui"):WaitForChild("HudLayout"))
local PanelPeek = require(Shared:WaitForChild("Ui"):WaitForChild("PanelPeek"))

local StateController = require(script.Parent.StateController)
local XpSounds = require(script.Parent.XpSounds)

local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local TEAL = Color3.fromHex("#12A89A")
local WARNING = Color3.fromHex("#C9553F")
local BRASS = Color3.fromHex("#C8963E")
local NOTICE_SECONDS = 3.5
local MAX_NOTICES = 4

local HudController = {}

-- Storage shows every item when expanded; on small screens it starts collapsed to one line.
local storageExpanded = true
local lastState: Remotes.StateSnapshot? = nil
-- On small screens the objective opens for a few seconds, then folds to a small tab.
local objectivePeek = PanelPeek.new()
local OBJECTIVE_WIDTH = 340
local OBJECTIVE_COMPACT_WIDTH = 280
local OBJECTIVE_TAB_WIDTH = 170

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

-- A round brass badge with an arrow on the right of a panel's title, so it's clear
-- the panel opens and closes when tapped. `open` points it up, folded points it down.
local function setChevron(button: TextButton, open: boolean)
    local badge = button:FindFirstChild("Chevron") :: TextLabel?
    if badge == nil then
        local created = Instance.new("TextLabel")
        created.Name = "Chevron"
        created.AnchorPoint = Vector2.new(1, 0.5)
        created.Position = UDim2.fromScale(1, 0.5)
        created.Size = UDim2.fromOffset(22, 22)
        created.BackgroundColor3 = BRASS
        created.TextColor3 = PARCHMENT
        created.Font = Enum.Font.GothamBold
        created.TextSize = 14
        local round = Instance.new("UICorner")
        round.CornerRadius = UDim.new(1, 0)
        round.Parent = created
        created.Parent = button
        badge = created
    end
    assert(badge ~= nil, "chevron")
    badge.Text = if open then "▴" else "▾"
end

local function renderStorage(frame: Frame, state: Remotes.StateSnapshot)
    clearLines(frame)
    local header = frame:FindFirstChild("Header") :: TextButton?
    local shown = 0
    local order = 1
    for _, itemId: Items.ItemId in Items.order do
        local count = state.inventory[itemId]
        if count ~= nil and count > 0 then
            shown += 1
            if storageExpanded then
                textLine(frame, `{Items.get(itemId).displayName}  <b>{count}</b> / {state.capacity}`, order)
            end
            order += 1
        end
    end
    for questItemId: QuestItems.QuestItemId in QuestItems.definitions do
        if state.questItems[questItemId] == true then
            shown += 1
            if storageExpanded then
                textLine(frame, `◆ {QuestItems.get(questItemId).displayName}`, order, false, TEAL)
            end
            order += 1
        end
    end
    if shown == 0 and storageExpanded then
        textLine(frame, "Empty. Mine deposits in the Grove.", order)
    end
    if header ~= nil then
        header.Text = if storageExpanded then "Storage" else `Storage  <font size="15">{shown} items</font>`
        setChevron(header, storageExpanded)
    end
end

local function renderObjective(frame: Frame, state: Remotes.StateSnapshot, folded: boolean)
    clearLines(frame)
    if folded then
        return
    end
    -- The Groundskeeper's checklist first; once he's awake, the Guardian's (from the Ruins on).
    local colossusId: Colossi.ColossusId = "Groundskeeper"
    local keeper = state.restoration[colossusId]
    local guardianId: Colossi.ColossusId = "Guardian"
    local ruins: PlayerFlags.FlagId = "VisitedRuins"
    local showGuardian = keeper ~= nil
        and keeper.awakened
        and (state.flags[ruins] == true or state.restoration[guardianId] ~= nil)
    if showGuardian then
        colossusId = guardianId
    end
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
                        then " (craft at the Forge)"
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

type LevelBar = { title: TextButton, track: Frame, fill: Frame, detail: TextLabel }

local function buildLevelBar(parent: Instance): LevelBar
    local frame = panel("Level", parent, UDim2.new(0.5, 0, 0, 16), Vector2.new(0.5, 0), 240)
    -- The title is a button: tap it to show or hide the XP bar.
    local title = Instance.new("TextButton")
    title.Name = "Header"
    title.BackgroundTransparency = 1
    title.Size = UDim2.new(1, 0, 0, 22)
    title.Font = Enum.Font.FredokaOne
    title.TextSize = 20
    title.TextColor3 = INK
    title.RichText = true
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "Level 1"
    title.LayoutOrder = 0
    title.Parent = frame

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
    return { title = title, track = track, fill = fill, detail = detail }
end

-- On small screens the level shrinks to one slim line with the XP beside it.
local levelCompact = false
-- The level panel opens while the player earns XP, then folds to one line.
local levelPeek = PanelPeek.new(PanelPeek.DefaultHoldSeconds)

local function renderLevel(bar: LevelBar, state: Remotes.StateSnapshot)
    local progress = Progression.progress(state.xp)
    local open = levelPeek.expanded
    bar.track.Visible = open
    bar.detail.Visible = open and not levelCompact
    bar.title.TextSize = if levelCompact then 16 else 20
    setChevron(bar.title, open)
    if levelCompact and open then
        local xpText = if progress.xpForLevel == 0
            then `{state.xp} XP`
            else `{progress.xpIntoLevel} / {progress.xpForLevel} XP`
        bar.title.Text = `Level {progress.level}  <font size="13">{xpText}</font>`
    else
        bar.title.Text = `Level {progress.level}`
    end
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
    local levelFrame = levelBar.title.Parent :: Frame

    local function refreshLevel()
        if lastState ~= nil then
            renderLevel(levelBar, lastState)
        end
    end
    -- Fold the level panel once it has been open for the hold time; a stale timer
    -- does nothing because the panel only folds after a full hold.
    local function scheduleLevelFold()
        task.delay(levelPeek.holdSeconds + 0.05, function()
            if PanelPeek.update(levelPeek, os.clock()) then
                refreshLevel()
            end
        end)
    end
    levelBar.title.Activated:Connect(function()
        PanelPeek.toggle(levelPeek, os.clock())
        if levelPeek.expanded then
            scheduleLevelFold()
        end
        refreshLevel()
    end)
    textLine(storage, "Loading your data…", 1)

    -- The storage title is a button: tap or click it to show or hide the item list.
    local header = Instance.new("TextButton")
    header.Name = "Header"
    header.BackgroundTransparency = 1
    header.Size = UDim2.new(1, 0, 0, 22)
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.Font = Enum.Font.FredokaOne
    header.TextSize = 20
    header.TextColor3 = INK
    header.RichText = true
    header.Text = "Storage"
    header.LayoutOrder = 0
    header.Parent = storage
    setChevron(header, true)
    header.Activated:Connect(function()
        storageExpanded = not storageExpanded
        if lastState ~= nil then
            renderStorage(storage, lastState)
        end
    end)

    -- The objective title is a button on small screens: tap it to open or fold the panel.
    local objectiveHeader = Instance.new("TextButton")
    objectiveHeader.Name = "Header"
    objectiveHeader.BackgroundTransparency = 1
    objectiveHeader.Size = UDim2.new(1, 0, 0, 22)
    objectiveHeader.TextXAlignment = Enum.TextXAlignment.Left
    objectiveHeader.Font = Enum.Font.FredokaOne
    objectiveHeader.TextSize = 20
    objectiveHeader.TextColor3 = INK
    objectiveHeader.Text = "Objective  ▾"
    objectiveHeader.LayoutOrder = -10
    objectiveHeader.Visible = false
    objectiveHeader.Parent = objective

    local currentLayout: HudLayout.Layout = HudLayout.compute(1280, 720)
    local portraitWidth = OBJECTIVE_WIDTH

    local function refreshObjective()
        local folded = currentLayout.compact and not objectivePeek.expanded
        objectiveHeader.Visible = currentLayout.compact
        objectiveHeader.Text = if folded then "▶ Objective" else "Objective"
        setChevron(objectiveHeader, not folded)
        objectiveHeader.TextColor3 = if folded then TEAL else INK
        local width = if currentLayout.portrait
            then portraitWidth
            elseif folded then OBJECTIVE_TAB_WIDTH
            elseif currentLayout.compact then OBJECTIVE_COMPACT_WIDTH
            else OBJECTIVE_WIDTH
        objective.Size = UDim2.fromOffset(width, 0)
        if lastState ~= nil then
            renderObjective(objective, lastState, folded)
        end
    end

    -- Fold the objective once it has been open for the hold time. A stale timer does
    -- nothing, because the panel only folds if it has been open long enough.
    local function scheduleFold()
        task.delay(objectivePeek.holdSeconds + 0.05, function()
            if PanelPeek.update(objectivePeek, os.clock()) then
                refreshObjective()
            end
        end)
    end

    objectiveHeader.Activated:Connect(function()
        PanelPeek.toggle(objectivePeek, os.clock())
        if objectivePeek.expanded then
            scheduleFold()
        end
        refreshObjective()
    end)

    -- Fit the HUD to the screen: scale it down on small screens, and on portrait
    -- phones stack the panels in one column so they never overlap.
    local uiScale = Instance.new("UIScale")
    uiScale.Parent = gui
    local column = Instance.new("Frame")
    column.Name = "Column"
    column.BackgroundTransparency = 1
    column.Position = UDim2.fromOffset(16, 16)
    column.AutomaticSize = Enum.AutomaticSize.Y
    column.Visible = false
    column.Parent = gui
    local columnLayout = Instance.new("UIListLayout")
    columnLayout.Padding = UDim.new(0, 8)
    columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
    columnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    columnLayout.Parent = column
    levelFrame.LayoutOrder = 0
    objective.LayoutOrder = 1
    storage.LayoutOrder = 2

    local currentCompact: boolean? = nil
    local function applyLayout()
        local camera = workspace.CurrentCamera
        if camera == nil then
            return
        end
        local viewport = camera.ViewportSize
        local layout = HudLayout.compute(viewport.X, viewport.Y)
        currentLayout = layout
        uiScale.Scale = layout.scale
        if layout.portrait then
            local width = HudLayout.unscaledWidth(viewport.X, layout) - 32
            column.Size = UDim2.fromOffset(width, 0)
            column.Visible = true
            for _, frame in { levelFrame, objective, storage } do
                frame.AnchorPoint = Vector2.zero
                frame.Position = UDim2.new()
                frame.Parent = column
            end
            portraitWidth = width
            storage.Size = UDim2.fromOffset(width, 0)
            levelFrame.Size = UDim2.fromOffset(width, 0)
        elseif layout.compact then
            -- Small landscape screens: level and storage share the top-left corner,
            -- so the middle of the view stays clear.
            column.Size = UDim2.fromOffset(230, 0)
            column.Visible = true
            for _, frame in { levelFrame, storage } do
                frame.AnchorPoint = Vector2.zero
                frame.Position = UDim2.new()
                frame.Size = UDim2.fromOffset(230, 0)
                frame.Parent = column
            end
            objective.Parent = gui
            objective.AnchorPoint = Vector2.new(1, 0)
            objective.Position = UDim2.new(1, -16, 0, 16)
        else
            column.Visible = false
            levelFrame.Size = UDim2.fromOffset(240, 0)
            storage.Parent = gui
            storage.AnchorPoint = Vector2.zero
            storage.Position = UDim2.fromOffset(16, 16)
            storage.Size = UDim2.fromOffset(230, 0)
            objective.Parent = gui
            objective.AnchorPoint = Vector2.new(1, 0)
            objective.Position = UDim2.new(1, -16, 0, 16)
            levelFrame.Parent = gui
            levelFrame.AnchorPoint = Vector2.new(0.5, 0)
            -- Up in the row of Roblox's own top buttons, clear of the middle of the view.
            local inset = GuiService:GetGuiInset()
            levelFrame.Position = UDim2.new(0.5, 0, 0, 6 - inset.Y)
        end
        if levelCompact ~= layout.compact then
            levelCompact = layout.compact
            if lastState ~= nil then
                renderLevel(levelBar, lastState)
            end
        end
        -- Collapse the storage when switching to a small screen; the player can expand it.
        if currentCompact ~= layout.compact then
            currentCompact = layout.compact
            storageExpanded = not layout.compact
            if lastState ~= nil then
                renderStorage(storage, lastState)
            end
            -- Show the objective again when the layout changes, then let it fold.
            PanelPeek.open(objectivePeek, os.clock())
            scheduleFold()
        end
        refreshObjective()
    end
    applyLayout()
    local function watchCamera()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
        end
        applyLayout()
    end
    watchCamera()
    workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)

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

    -- Health: a slim bar above the notices, shown only while the player is hurt.
    local healthTrack = Instance.new("Frame")
    healthTrack.Name = "Health"
    healthTrack.AnchorPoint = Vector2.new(0.5, 1)
    healthTrack.Position = UDim2.new(0.5, 0, 1, -76)
    healthTrack.Size = UDim2.fromOffset(240, 14)
    healthTrack.BackgroundColor3 = INK
    healthTrack.BackgroundTransparency = 0.3
    healthTrack.Visible = false
    healthTrack.Parent = gui
    local healthCorner = Instance.new("UICorner")
    healthCorner.CornerRadius = UDim.new(1, 0)
    healthCorner.Parent = healthTrack
    local healthFill = Instance.new("Frame")
    healthFill.Name = "Fill"
    healthFill.Size = UDim2.fromScale(1, 1)
    healthFill.BackgroundColor3 = WARNING
    healthFill.Parent = healthTrack
    local healthFillCorner = Instance.new("UICorner")
    healthFillCorner.CornerRadius = UDim.new(1, 0)
    healthFillCorner.Parent = healthFill
    local healthText = Instance.new("TextLabel")
    healthText.BackgroundTransparency = 1
    healthText.Size = UDim2.fromScale(1, 1)
    healthText.Font = Enum.Font.GothamBold
    healthText.TextSize = 11
    healthText.TextColor3 = PARCHMENT
    healthText.ZIndex = 2
    healthText.Parent = healthTrack

    local function watchHealth(character: Model)
        local humanoid = character:WaitForChild("Humanoid", 10)
        if humanoid == nil or not humanoid:IsA("Humanoid") then
            return
        end
        local function update()
            local max = math.max(humanoid.MaxHealth, 1)
            local health = math.clamp(humanoid.Health, 0, max)
            healthTrack.Visible = health < max
            healthText.Text = `{math.ceil(health)} / {math.floor(max)}`
            TweenService:Create(healthFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(health / max, 1) }):Play()
        end
        humanoid.HealthChanged:Connect(update)
        humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
        update()
    end
    Players.LocalPlayer.CharacterAdded:Connect(watchHealth)
    if Players.LocalPlayer.Character ~= nil then
        task.spawn(watchHealth, Players.LocalPlayer.Character)
    end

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
        XpSounds.levelUp()
        -- A short brass flash on the level title.
        levelBar.title.TextColor3 = Color3.fromHex("#C8963E")
        TweenService:Create(levelBar.title, TweenInfo.new(1.2), { TextColor3 = INK }):Play()
    end)

    StateController.subscribe(function(state)
        local previous = lastState
        if previous ~= nil then
            XpSounds.xpChanged(previous.xp, state.xp)
        end
        lastState = state
        -- Earning XP opens the level panel for a few seconds.
        if PanelPeek.setKey(levelPeek, tostring(state.xp), os.clock()) then
            scheduleLevelFold()
        end
        renderLevel(levelBar, state)
        renderStorage(storage, state)
        -- A new next step opens the objective again for a few seconds.
        if PanelPeek.setKey(objectivePeek, Objectives.next(state).title, os.clock()) then
            scheduleFold()
        end
        refreshObjective()
    end)
end

return HudController
