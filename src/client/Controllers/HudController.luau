--!strict

--[[
    What you see while you play: your health and level in one corner, the next thing to do in
    the other, your tools with their keys (HudTools) and short lines when something is gained or
    said (HudFeed). It all steps aside for scenes, talks and menus (Screens).

    Your things are in the Journal, on the Satchel page.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local Expeditions = require(Shared:WaitForChild("Config"):WaitForChild("Expeditions"))
local HudLayout = require(Shared:WaitForChild("Ui"):WaitForChild("HudLayout"))
local Objectives = require(Shared:WaitForChild("Objectives"):WaitForChild("Objectives"))
local PanelPeek = require(Shared:WaitForChild("Ui"):WaitForChild("PanelPeek"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local TouchPlaces = require(Shared:WaitForChild("Ui"):WaitForChild("TouchPlaces"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local HudFeed = require(script.Parent.HudFeed)
local HudTools = require(script.Parent.HudTools)
local InputKind = require(script.Parent.InputKind)
local JournalController = require(script.Parent.JournalController)
local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)
local StateController = require(script.Parent.StateController)
local XpSounds = require(script.Parent.XpSounds)

type Vitals = { stone: ImageButton, level: TextLabel, health: Frame, trail: Frame, xp: Frame, words: TextLabel? }

local HudController = {}

local gui: ScreenGui? = nil
local vitals: Vitals? = nil
local nextStep: ImageButton? = nil
local layout: HudLayout.Layout = HudLayout.compute(1280, 720)
local lastState: Remotes.StateSnapshot? = nil
local health, maxHealth = 100, 100
local litUntil = 0
-- On small screens the next step opens for a few seconds, then folds to its title.
local peek = PanelPeek.new()

-- How much bigger letters and icons are drawn on a small screen, where everything is scaled down.
local function grow(): number
    return if layout.compact then 1.35 else 1
end

local function paintVitals(seconds: number?)
    local show = vitals
    if show == nil then
        return
    end
    local share = health / maxHealth
    Look.fill(show.health, share, seconds or 0.15)
    -- What you just lost stays a moment longer.
    TweenService:Create(
        show.trail,
        TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.35),
        { Size = UDim2.fromScale(share, 1) }
    ):Play()
    local state = lastState
    if state == nil then
        return
    end
    local progress = Progression.progress(state.xp)
    show.level.Text = tostring(progress.level)
    local atTheTop = progress.xpForLevel == 0
    Look.fill(show.xp, if atTheTop then 1 else progress.xpIntoLevel / progress.xpForLevel, 0.4)
    local words = show.words
    if words ~= nil then
        local xp = if atTheTop then "Master Restorer" else `{progress.xpIntoLevel} / {progress.xpForLevel} XP`
        words.Text = `Health {math.ceil(health)}  ·  {xp}`
    end
    Look.light(show.stone, os.clock() < litUntil)
end

local function buildVitals(parent: ScreenGui)
    local small = layout.compact
    local stoneSize = if small then 74 else 58
    local barWidth = if small then 172 else 188
    local holder = Look.holder("Vitals", parent)
    holder.Position = if small then UDim2.fromOffset(14, 2) else UDim2.fromOffset(16, 6)
    holder.Size = UDim2.fromOffset(stoneSize + 14 + barWidth, stoneSize)
    Look.smoke(holder, "Smoke", 60, 34, 1)

    local stone = Look.diamond("Level", stoneSize)
    stone.Active = false
    stone.Selectable = false
    stone.Parent = holder
    local level = Look.text(stone, "1", "Title", {
        size = if small then 32 else 26,
        align = Enum.TextXAlignment.Center,
    })
    level.AutomaticSize = Enum.AutomaticSize.None
    level.Size = UDim2.fromScale(1, 0.98)
    level.ZIndex = 2

    local bars = Look.holder("Bars", holder)
    bars.AnchorPoint = Vector2.new(0, 0.5)
    bars.Position = UDim2.new(0, stoneSize + 14, 0.5, 0)
    bars.Size = UDim2.fromOffset(barWidth, if small then 34 else 46)
    Look.list(bars, if small then 9 else 7)
    local healthBar, healthFill = Look.bar(bars, "Health", if small then 15 else 9, Look.Health)
    healthBar.LayoutOrder = 1
    local trail = healthFill:Clone()
    trail.Name = "Trail"
    trail.ZIndex = 1
    trail.BackgroundColor3 = Look.Ink
    trail.BackgroundTransparency = 0.35
    trail.Parent = healthBar
    local xpBar, xpFill = Look.bar(bars, "Xp", if small then 10 else 6, Look.Light)
    xpBar.LayoutOrder = 2
    local words: TextLabel? = nil
    if not small then
        words = Look.text(bars, "", "Quiet", { size = 16, order = 3, edged = true })
    end
    vitals = { stone = stone, level = level, health = healthFill, trail = trail, xp = xpFill, words = words }

    -- With a touch screen the Journal's button sits beside them, away from the fighting thumb.
    if InputKind.get() == "Touch" then
        local size = if small then 82 else 66
        local journal = Look.diamond("Journal", size, "IconJournal")
        journal.AnchorPoint = Vector2.new(0, 0.5)
        journal.Position = UDim2.new(1, 18, 0.5, 0)
        journal.Parent = holder
        journal.Activated:Connect(function()
            JournalController.toggle()
        end)
    end
    paintVitals(0)
end

-- The Colossus you are mending now, or nil when there is none.
local function mending(state: Remotes.StateSnapshot): Colossi.ColossusId?
    local keeper: Colossi.ColossusId = "Groundskeeper"
    local guardian: Colossi.ColossusId = "Guardian"
    local ruins: PlayerFlags.FlagId = "VisitedRuins"
    local kept = state.restoration[keeper]
    if kept == nil or not kept.awakened then
        return keeper
    end
    local mended = state.restoration[guardian]
    if mended ~= nil and mended.awakened then
        return nil
    end
    return if state.flags[ruins] == true or mended ~= nil then guardian else nil
end

-- The expeditions you are on: how far each is and where, or that its pay waits.
local function paintExpeditions(words: Frame, k: number)
    local running = ExpeditionDay.running()
    if #running == 0 then
        return
    end
    local list = Look.holder("Expeditions", words)
    list.LayoutOrder = 5
    list.Size = UDim2.fromScale(1, 0)
    list.AutomaticSize = Enum.AutomaticSize.Y
    Look.list(list, 1)
    Look.text(list, "Expeditions", "Quiet", { size = 17 * k, order = 0, edged = true })
    for i, view in running do
        local isDone = view.status == "Ready"
        local row = Look.holder("Job", list)
        row.LayoutOrder = i
        row.Size = UDim2.new(1, 0, 0, 23 * k)
        Look.list(row, 7, true)
        Look.icon(row, ExpeditionDay.icon(view.job.template), 20 * k, 1)
        local area = Areas.get(view.job.area).displayName
        local text = if isDone
            then `{Expeditions.counted(view.job)}: done, back to the Salvager`
            else `{Expeditions.counted(view.job)} {view.count}/{view.job.amount}, {area}`
        Look.text(row, text, "Body", {
            size = 17 * k,
            order = 2,
            color = if isDone then Look.Light else Look.Ink,
            fits = true,
            edged = true,
        })
    end
end

-- What makes the next step open again on a small screen: another step, or another job.
local function stepKey(state: Remotes.StateSnapshot): string
    local key = Objectives.next(state).title
    for _, view in ExpeditionDay.running() do
        key ..= ` {view.job.id}{view.status}`
    end
    return key
end

local function paintNextStep()
    local holder = nextStep
    local state = lastState
    if holder == nil or state == nil then
        return
    end
    for _, child in holder:GetChildren() do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
    local k = grow()
    local open = not layout.compact or peek.expanded
    local words = Look.holder("Words", holder)
    words.Size = UDim2.fromScale(1, 0)
    words.AutomaticSize = Enum.AutomaticSize.Y
    Look.list(words, 5)
    Look.follow(holder, words, "Y")
    Look.smoke(holder, "Smoke", 52, 36, 1)

    local objective = Objectives.next(state)
    Look.text(words, objective.title, "Title", { size = 23 * k, order = 1, edged = true })
    if not open then
        return
    end
    if not layout.compact then
        Look.rule(words, 2)
    end
    if objective.detail ~= "" then
        Look.text(words, objective.detail, "Body", { size = 18 * k, order = 3, edged = true })
    end
    paintExpeditions(words, k)
    local id: Colossi.ColossusId? = mending(state)
    if id == nil or layout.compact then
        return
    end
    -- What is still broken, and what you have mended.
    local colossus = Colossi.get(id)
    local progress = state.restoration[id]
    local list = Look.holder("Mending", words)
    list.LayoutOrder = 4
    list.Size = UDim2.fromScale(1, 0)
    list.AutomaticSize = Enum.AutomaticSize.Y
    Look.list(list, 1)
    Look.text(list, colossus.displayName, "Quiet", { size = 17, order = 0, edged = true })
    for i, component in colossus.components do
        local isMended = progress ~= nil and progress.restored[component.id] == true
        local row = Look.holder("Part", list)
        row.LayoutOrder = i
        row.Size = UDim2.new(1, 0, 0, 21)
        Look.list(row, 7, true)
        Look.icon(row, if isMended then "IconMark" else "IconMarkOpen", 14, 1)
        Look.text(row, component.displayName, "Body", {
            size = 17,
            order = 2,
            color = if isMended then Look.Light else Look.Quiet,
            fits = true,
            edged = true,
        })
    end
end

-- On small screens the next step folds to its title after a while.
local function foldLater()
    task.delay(peek.holdSeconds + 0.05, function()
        if PanelPeek.update(peek, os.clock()) then
            paintNextStep()
        end
    end)
end

local function buildNextStep(parent: ScreenGui)
    local holder = Instance.new("ImageButton")
    holder.Name = "NextStep"
    holder.BackgroundTransparency = 1
    holder.AutoButtonColor = false
    holder.Selectable = false
    holder.Active = layout.compact
    holder.AnchorPoint = Vector2.new(1, 0)
    if layout.portrait then
        holder.Position = UDim2.new(1, -24, 0, 104)
        holder.Size = UDim2.new(1, -48, 0, 0)
    elseif layout.compact then
        -- Up in the strip of Roblox's own buttons, which is free on this side.
        holder.Position = UDim2.new(1, -20, 0, 12 - GuiService:GetGuiInset().Y / layout.scale)
        holder.Size = UDim2.fromOffset(430, 0)
    else
        holder.Position = UDim2.new(1, -24, 0, 6)
        holder.Size = UDim2.fromOffset(320, 0)
    end
    holder.Parent = parent
    holder.Activated:Connect(function()
        if layout.compact then
            PanelPeek.toggle(peek, os.clock())
            if peek.expanded then
                foldLater()
            end
            paintNextStep()
        end
    end)
    nextStep = holder
    paintNextStep()
end

-- How far from the bottom the short lines are.
local function feedUp(): number
    if InputKind.get() == "Touch" then
        -- Over the button for the thing you stand by.
        local camera = workspace.CurrentCamera
        local view = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
        local _, up = TouchPlaces.promptOn(view.X, view.Y, 0)
        return up / layout.scale + 126
    end
    return 34
end

local function build()
    local screen = gui
    if screen == nil then
        return
    end
    for _, child in screen:GetChildren() do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
    buildVitals(screen)
    buildNextStep(screen)
    HudFeed.build(screen, feedUp(), grow())
    HudTools.build(screen)
end

local function watchHealth(character: Model)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid == nil or not humanoid:IsA("Humanoid") then
        return
    end
    local function update()
        maxHealth = math.max(humanoid.MaxHealth, 1)
        health = math.clamp(humanoid.Health, 0, maxHealth)
        paintVitals()
    end
    humanoid.HealthChanged:Connect(update)
    humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
    update()
end

function HudController.start(remotes: Folder)
    -- Roblox's list of players lies over the next step. It is still in the Escape menu.
    pcall(function()
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
    end)
    local screen = Instance.new("ScreenGui")
    screen.Name = "ColossusHud"
    screen.ResetOnSpawn = false
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    Screens.add(screen)
    gui = screen
    local scale = Instance.new("UIScale")
    scale.Parent = screen

    local function fit()
        local camera = workspace.CurrentCamera
        if camera == nil then
            return
        end
        local view = camera.ViewportSize
        layout = HudLayout.compute(view.X, view.Y)
        scale.Scale = layout.scale
        PanelPeek.open(peek, os.clock())
        foldLater()
        build()
    end
    local function watchCamera()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
        end
        fit()
    end
    watchCamera()
    workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
    InputKind.onChanged(build)

    HudFeed.start()
    HudTools.start()
    Players.LocalPlayer.CharacterAdded:Connect(watchHealth)
    if Players.LocalPlayer.Character ~= nil then
        task.spawn(watchHealth, Players.LocalPlayer.Character)
    end

    local noticeEvent = remotes:WaitForChild(Remotes.Notice) :: RemoteEvent
    noticeEvent.OnClientEvent:Connect(function(text: any, kind: any)
        if type(text) == "string" then
            HudFeed.say(text, if type(kind) == "string" then kind else "Info")
        end
    end)

    local levelUp = remotes:WaitForChild(Remotes.LevelUp) :: RemoteEvent
    levelUp.OnClientEvent:Connect(function()
        XpSounds.levelUp()
        -- The stone with your level lights up for a moment.
        litUntil = os.clock() + 3
        paintVitals()
        task.delay(3.1, paintVitals)
    end)

    StateController.subscribe(function(state)
        local previous = lastState
        if previous ~= nil then
            XpSounds.xpChanged(previous.xp, state.xp)
        end
        lastState = state
        HudFeed.hold(state)
        paintVitals()
        if PanelPeek.setKey(peek, stepKey(state), os.clock()) then
            foldLater()
        end
        paintNextStep()
    end)
end

return HudController
