--!strict

--[[
    A big menu: dark smoke inside a line of light, stone tabs on top of it, a list on the left
    and a page about the chosen thing on the right (Ui/MenuLayout fits it to the screen). The
    Journal is one. A menu only says what is in the list and what is on the page.

    It closes with its cross, a press beside it, or B on a gamepad. L1 and R1 change the tab.
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmourBody = require(Shared:WaitForChild("Dungeon"):WaitForChild("ArmourBody"))
local BladeColours = require(Shared:WaitForChild("Config"):WaitForChild("BladeColours"))
local MenuLayout = require(Shared:WaitForChild("Ui"):WaitForChild("MenuLayout"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local BladeView = require(script.Parent.BladeView)
local FigureView = require(script.Parent.FigureView)
local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)

export type Tab = { id: string, name: string, icon: UiArt.SpriteName }
-- One line of the list. Without an id it is a heading over the lines under it.
export type Row = {
    id: string?,
    name: string,
    icon: UiArt.SpriteName?,
    -- A small stone of this colour in place of an icon.
    swatch: Color3?,
    note: string?,
    noteColor: Color3?,
    -- A note that small screens can do without.
    isAside: boolean?,
    isDim: boolean?,
    -- The name of the whole list, over everything else.
    isTitle: boolean?,
}

-- What a page is written with, from the top down.
export type Paper = {
    title: (string) -> (),
    -- The big picture of a thing, with its name and a line under it.
    portrait: (UiArt.SpriteName, string, string) -> (),
    heading: (string) -> (),
    body: (string, Color3?) -> (),
    quiet: (string) -> (),
    rule: () -> (),
    -- Your own sword in this colour (BladeView).
    blade: (BladeColours.Colour) -> (),
    -- You, turning slowly, in these pieces of the dungeon's armour (FigureView).
    figure: (ArmourBody.Worn) -> (),
    -- A small mark or icon with words, and a note at the end of the line.
    line: (UiArt.SpriteName, string, string?, Color3?) -> (),
    button: (string, Look.KeyKind, (() -> ())?) -> (),
    -- How far along something is (0 to 1), with words over it at both ends.
    progress: (string, string, number) -> (),
}

export type Content = {
    rows: { Row },
    write: (string, Paper) -> (),
    -- What stays at the bottom of the page. Nil for nothing.
    foot: ((string, Paper) -> ())?,
}

export type Menu = {
    open: (string?) -> (),
    close: () -> (),
    toggle: () -> (),
    isOpen: () -> boolean,
    -- Fills the list and the page again, because something changed.
    refresh: () -> (),
}

local OPEN_SECONDS = 0.2
local CLOSE_SECONDS = 0.14
local BLUR = 14

local Menu = {}

local blur: BlurEffect? = nil

local function setBlur(size: number, seconds: number)
    local effect = blur
    if effect == nil then
        effect = Instance.new("BlurEffect")
        assert(effect ~= nil, "blur")
        effect.Name = "MenuBlur"
        effect.Size = 0
        effect.Parent = Lighting
        blur = effect
    end
    TweenService:Create(effect, TweenInfo.new(seconds), { Size = size }):Play()
end

local function put(target: GuiObject, box: MenuLayout.Box)
    target.Position = UDim2.fromOffset(box.x, box.y)
    target.Size = UDim2.fromOffset(box.width, box.height)
end

local function scroller(parent: Instance, name: string): ScrollingFrame
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = name
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.CanvasSize = UDim2.new()
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = Look.Brass
    scroll.ScrollBarImageTransparency = 0.35
    scroll.Selectable = false
    scroll.Parent = parent
    return scroll
end

-- The tools a page of this width is written with. `k` is how much bigger than usual its letters are.
local function paper(parent: Instance, isSmall: boolean, wide: number): Paper
    local order = 0
    local function nextOrder(): number
        order += 1
        return order
    end
    local k = if isSmall then 1.35 else 1
    local function words(value: string, kind: Look.TextKind, size: number, color: Color3?): TextLabel
        return Look.text(parent, value, kind, { size = size, color = color, order = nextOrder() })
    end
    return {
        title = function(value)
            words(value, "Title", if isSmall then 40 else 34)
        end,
        portrait = function(icon, name, under)
            local size = if isSmall then 118 else 104
            local holder = Look.holder("Portrait", parent)
            holder.LayoutOrder = nextOrder()
            holder.Size = UDim2.new(1, 0, 0, size)
            local stone = Look.icon(holder, "DiamondBig", size)
            local picture = Look.icon(stone, icon, 0)
            picture.AnchorPoint = Vector2.new(0.5, 0.5)
            picture.Position = UDim2.fromScale(0.5, 0.49)
            picture.Size = UDim2.fromScale(0.5, 0.5)
            picture.ZIndex = 2
            local beside = Look.holder("Beside", holder)
            beside.Position = UDim2.fromOffset(size + 18, 0)
            beside.Size = UDim2.new(1, -size - 18, 1, 0)
            Look.list(beside, 4).VerticalAlignment = Enum.VerticalAlignment.Center
            Look.text(beside, name, "Title", { size = if isSmall then 36 else 30, order = 1 })
            if under ~= "" then
                Look.text(beside, under, "Quiet", { size = 18 * k, order = 2 })
            end
        end,
        heading = function(value)
            words(value, "Name", 20 * k)
        end,
        body = function(value, color)
            words(value, "Body", 20 * k, color)
        end,
        quiet = function(value)
            words(value, "Quiet", 18 * k)
        end,
        rule = function()
            Look.rule(parent, nextOrder())
        end,
        blade = function(colour)
            local high = if isSmall then 96 else 124
            local holder = Look.holder("BladeView", parent)
            holder.LayoutOrder = nextOrder()
            holder.Size = UDim2.new(1, 0, 0, high)
            Look.smoke(holder, "Smoke", 0, 0)
            BladeView.fill(holder, wide, high, colour)
        end,
        figure = function(worn)
            local holder = Look.holder("FigureView", parent)
            holder.LayoutOrder = nextOrder()
            holder.Size = UDim2.new(1, 0, 0, if isSmall then 240 else 270)
            Look.smoke(holder, "Smoke", 0, 0)
            FigureView.fill(holder, worn)
        end,
        line = function(icon, value, note, color)
            local size = 26 * k
            local holder = Look.holder("Line", parent)
            holder.LayoutOrder = nextOrder()
            holder.Size = UDim2.new(1, 0, 0, size + 4)
            holder.AutomaticSize = Enum.AutomaticSize.Y
            local isMark = icon == "IconMark" or icon == "IconMarkOpen" or icon == "Gem"
            local picture = Look.icon(holder, icon, if isMark then size * 0.6 else size)
            picture.AnchorPoint = Vector2.new(0.5, 0)
            picture.Position = UDim2.fromOffset(size / 2, if isMark then size * 0.24 else 1)
            local room = if note ~= nil then 0.38 else 0
            local text = Look.text(holder, value, "Body", { size = 19 * k })
            text.Position = UDim2.fromOffset(size + 10, 1)
            text.Size = UDim2.new(1 - room, -size - 10, 0, size)
            if note ~= nil then
                local beside =
                    Look.text(holder, note, "Body", { size = 19 * k, color = color, align = Enum.TextXAlignment.Right })
                beside.AnchorPoint = Vector2.new(1, 0)
                beside.Position = UDim2.new(1, 0, 0, 1)
                beside.Size = UDim2.new(room, 0, 0, size)
            end
        end,
        button = function(value, kind, use)
            local button = Look.key("Button", value, kind, if isSmall then 32 else 24, k)
            button.LayoutOrder = nextOrder()
            button.Size = UDim2.new(1, 0, 0, if isSmall then 76 else 56)
            button.Active = use ~= nil
            button.Parent = parent
            if use ~= nil then
                button.Activated:Connect(use)
            end
        end,
        progress = function(left, right, share)
            local holder = Look.holder("Progress", parent)
            holder.LayoutOrder = nextOrder()
            holder.Size = UDim2.new(1, 0, 0, 40 * k)
            local name = Look.text(holder, left, "Name", { size = 20 * k })
            name.Size = UDim2.new(0.6, 0, 0, 24 * k)
            local beside = Look.text(holder, right, "Quiet", { size = 17 * k, align = Enum.TextXAlignment.Right })
            beside.AnchorPoint = Vector2.new(1, 0)
            beside.Position = UDim2.fromScale(1, 0)
            beside.Size = UDim2.new(0.5, 0, 0, 24 * k)
            local bar, fill = Look.bar(holder, "Bar", 7 * k, Look.Light)
            bar.AnchorPoint = Vector2.new(0, 1)
            bar.Position = UDim2.new(0, 1, 1, -2)
            bar.Size = UDim2.new(1, -2, 0, 7 * k)
            fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
        end,
    }
end

--[[
    Makes a menu. `tabs` and `contentOf` are asked again whenever it is drawn, so they can
    follow what the player has. A menu with one tab shows no tabs.
]]
function Menu.new(name: string, tabs: () -> { Tab }, contentOf: (string) -> Content): Menu
    local menu = {} :: Menu
    local screen: ScreenGui? = nil
    local layout: MenuLayout.MenuLayout? = nil
    local list: ScrollingFrame? = nil
    local page: ScrollingFrame? = nil
    local foot: Frame? = nil
    local tabBar: Frame? = nil
    local tab = ""
    local content: Content? = nil
    -- The chosen line of each tab, kept while the game runs.
    local chosen: { [string]: string } = {}
    local rowButtons: { [string]: ImageButton } = {}
    local generation = 0

    local function clear(parent: Instance)
        for _, child in parent:GetChildren() do
            if child:IsA("GuiObject") then
                child:Destroy()
            end
        end
    end

    local function drawPage()
        local scroll, bottom, fit, show = page, foot, layout, content
        local id = chosen[tab]
        if scroll == nil or bottom == nil or fit == nil or show == nil then
            return
        end
        clear(scroll)
        clear(bottom)
        scroll.CanvasPosition = Vector2.zero
        local footHeight = 0
        if id ~= nil then
            show.write(id, paper(scroll, fit.small, fit.page.width))
            local writeFoot = show.foot
            if writeFoot ~= nil then
                writeFoot(id, paper(bottom, fit.small, fit.page.width))
                footHeight = if #bottom:GetChildren() > 1 then (if fit.small then 84 else 64) else 0
            end
        end
        local box = fit.page
        put(scroll, { x = box.x, y = box.y, width = box.width, height = box.height - footHeight })
        put(bottom, { x = box.x, y = box.y + box.height - footHeight, width = box.width - 8, height = footHeight })
    end

    local function lightRows()
        for id, button in rowButtons do
            local glow = button:FindFirstChild("Chosen")
            if glow ~= nil and glow:IsA("Frame") then
                glow.Visible = id == chosen[tab]
            end
        end
    end

    local function choose(id: string)
        if chosen[tab] ~= id then
            chosen[tab] = id
            lightRows()
            drawPage()
        end
    end

    local function drawRow(parent: Instance, row: Row, order: number, isSmall: boolean)
        local k = if isSmall then 1.35 else 1
        local id = row.id
        if id == nil then
            if row.isTitle then
                Look.text(parent, row.name, "Title", { size = 28 * k, order = order, color = Look.Ink })
                return
            end
            local heading = Look.text(parent, row.name, "Name", { size = 19 * k, order = order, color = Look.Brass })
            heading.Size = UDim2.new(1, 0, 0, 32 * k)
            heading.TextYAlignment = Enum.TextYAlignment.Bottom
            Look.padding(heading, 4, 4)
            return
        end
        local button = Instance.new("ImageButton")
        button.Name = "Row"
        button.BackgroundTransparency = 1
        button.AutoButtonColor = false
        button.LayoutOrder = order
        button.Size = UDim2.new(1, -8, 0, if isSmall then 62 else 46)
        Look.glow(button)
        Look.hairline(button, Look.Ink, 0.72)

        local size = if row.icon == "IconMark" or row.icon == "IconMarkOpen" then 15 * k else 32 * k
        local start = 8
        if row.icon ~= nil then
            local icon = Look.icon(button, row.icon, size)
            icon.AnchorPoint = Vector2.new(0, 0.5)
            icon.Position = UDim2.new(0, start, 0.5, 0)
            icon.ZIndex = 2
            icon.ImageTransparency = if row.isDim then 0.45 else 0
            start += size + 11
        elseif row.swatch ~= nil then
            local stone = Instance.new("Frame")
            stone.Name = "Swatch"
            stone.AnchorPoint = Vector2.new(0.5, 0.5)
            stone.Position = UDim2.new(0, start + 9 * k, 0.5, 0)
            stone.Size = UDim2.fromOffset(12 * k, 12 * k)
            stone.Rotation = 45
            stone.BorderSizePixel = 0
            stone.BackgroundColor3 = row.swatch
            stone.ZIndex = 2
            local edge = Instance.new("UIStroke")
            edge.Color = Look.Brass
            edge.Thickness = 1
            edge.Parent = stone
            stone.Parent = button
            start += 18 * k + 11
        end
        local note = if isSmall and row.isAside then nil else row.note
        local label = Look.text(button, row.name, "Name", {
            size = 20 * k,
            color = if row.isDim then Look.Quiet else nil,
        })
        label.AutomaticSize = Enum.AutomaticSize.None
        label.TextWrapped = false
        label.Position = UDim2.fromOffset(start, 0)
        label.Size = UDim2.new(1, -start, 1, -2)
        label.ZIndex = 2
        if note ~= nil then
            local beside = Look.text(button, note, "Quiet", {
                size = 17 * k,
                color = row.noteColor,
                align = Enum.TextXAlignment.Right,
            })
            beside.AutomaticSize = Enum.AutomaticSize.None
            beside.TextWrapped = false
            beside.AnchorPoint = Vector2.new(1, 0)
            beside.Position = UDim2.new(1, -6, 0, 0)
            beside.Size = UDim2.new(0.5, 0, 1, -2)
            beside.ZIndex = 2
        end
        button.Activated:Connect(function()
            choose(id)
        end)
        button.SelectionGained:Connect(function()
            choose(id)
        end)
        rowButtons[id] = button
        button.Parent = parent
    end

    local function selectForGamepad()
        if InputKind.get() == "Gamepad" and chosen[tab] ~= nil then
            GuiService.SelectedObject = rowButtons[chosen[tab]]
        end
    end

    local function draw()
        local scroll, fit = list, layout
        if scroll == nil or fit == nil then
            return
        end
        local show = contentOf(tab)
        content = show
        local first: string? = nil
        local stillThere = false
        for _, row in show.rows do
            if row.id ~= nil then
                first = first or row.id
                stillThere = stillThere or row.id == chosen[tab]
            end
        end
        if not stillThere then
            chosen[tab] = first :: any
        end
        local at = scroll.CanvasPosition
        clear(scroll)
        rowButtons = {}
        for i, row in show.rows do
            drawRow(scroll, row, i, fit.small)
        end
        scroll.CanvasPosition = at
        lightRows()
        drawPage()
    end

    local setTab: (string) -> ()

    local function drawTabs()
        local bar, fit = tabBar, layout
        if bar == nil or fit == nil then
            return
        end
        clear(bar)
        local all = tabs()
        if #all < 2 then
            return
        end
        for i, entry in all do
            local isOpen = entry.id == tab
            local button = Look.key(entry.id, "", if isOpen then "Lit" else "Stone", 20, if fit.small then 1.1 else 1)
            button.LayoutOrder = i
            button.Selectable = false
            button.Size = UDim2.fromOffset(fit.tab.width, fit.tab.height)
            local inner = Look.holder("Inner", button)
            inner.Size = UDim2.new(1, 0, 1, -4)
            inner.ZIndex = 2
            Look.list(inner, 8, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
            if not fit.small then
                Look.icon(inner, entry.icon, 24, 1)
            end
            Look.text(inner, entry.name, "Name", {
                size = fit.tabLetters,
                order = 2,
                fits = true,
                color = if isOpen then Look.Ink else Look.Quiet,
            })
            button.Activated:Connect(function()
                setTab(entry.id)
            end)
            button.Parent = bar
        end
    end

    setTab = function(id: string)
        if id == tab then
            return
        end
        tab = id
        if list ~= nil then
            list.CanvasPosition = Vector2.zero
        end
        drawTabs()
        draw()
        selectForGamepad()
    end

    -- Draws the whole menu for the screen as it is now.
    local function build(gui: ScreenGui)
        clear(gui)
        local area = gui.AbsoluteSize
        local bar = GuiService.TopbarInset
        local barStart = bar.Min.X - gui.AbsolutePosition.X
        local all = tabs()
        local fit = MenuLayout.compute(area.X, area.Y, math.max(#all, 1), barStart, bar.Max.Y)
        layout = fit
        local scale = gui:FindFirstChildOfClass("UIScale")
        if scale ~= nil then
            scale.Scale = fit.scale
        end

        local dim = Instance.new("TextButton")
        dim.Name = "Dim"
        dim.Text = ""
        dim.AutoButtonColor = false
        dim.Selectable = false
        dim.Modal = true
        dim.BorderSizePixel = 0
        dim.BackgroundColor3 = Look.Smoke
        dim.BackgroundTransparency = 0.55
        dim.Position = UDim2.fromOffset(-400, -400)
        dim.Size = UDim2.new(1, 800, 1, 800)
        dim.Parent = gui
        dim.Activated:Connect(menu.close)

        -- A button, so that a press on the menu itself isn't a press beside it.
        local back = Instance.new("ImageButton")
        back.Name = "Frame"
        back.AutoButtonColor = false
        back.Selectable = false
        Look.paint(back, "Menu", fit.corner)
        put(back, fit.frame)
        back.ZIndex = 2
        back.Parent = gui
        local gemSize = 36 * fit.corner
        local function gem(y: number)
            local light = Look.icon(gui, "Gem", gemSize)
            light.AnchorPoint = Vector2.new(0.5, 0.5)
            light.Position = UDim2.fromOffset(fit.line.x + fit.line.width / 2, y)
            light.ZIndex = 3
        end
        gem(fit.line.y + fit.line.height)
        if #all < 2 then
            gem(fit.line.y)
        end

        local holder = Look.holder("Tabs", gui)
        holder.ZIndex = 4
        holder.Position = UDim2.fromOffset(fit.tab.x, fit.tab.y)
        holder.Size = UDim2.fromOffset((fit.tab.width + fit.tabGap) * #all, fit.tab.height)
        Look.list(holder, fit.tabGap, true)
        tabBar = holder

        local cross = Look.key("Close", "", "Stone", 20, if fit.small then 1.1 else 0.9)
        cross.AnchorPoint = Vector2.new(0.5, 0.5)
        cross.Position = UDim2.fromOffset(fit.closeX, fit.closeY)
        cross.Size = UDim2.fromOffset(fit.closeSize, fit.closeSize)
        cross.Selectable = false
        cross.ZIndex = 5
        local mark = Look.icon(cross, "IconClose", fit.closeSize * 0.46)
        mark.AnchorPoint = Vector2.new(0.5, 0.5)
        mark.Position = UDim2.fromScale(0.5, 0.47)
        mark.ZIndex = 2
        cross.Parent = gui
        cross.Activated:Connect(menu.close)

        local rows = scroller(gui, "List")
        rows.ZIndex = 3
        put(rows, fit.list)
        Look.list(rows, 2)
        list = rows
        local right = scroller(gui, "Page")
        right.ZIndex = 3
        Look.list(right, if fit.small then 10 else 9)
        local margin = Instance.new("UIPadding")
        margin.PaddingRight = UDim.new(0, 8)
        margin.Parent = right
        page = right
        local under = Look.holder("Foot", gui)
        under.ZIndex = 3
        Look.list(under, 6).VerticalAlignment = Enum.VerticalAlignment.Bottom
        foot = under
        drawTabs()
        draw()
    end

    function menu.isOpen(): boolean
        return screen ~= nil
    end

    function menu.refresh()
        if screen == nil or page == nil then
            return
        end
        local at = page.CanvasPosition
        local selected = GuiService.SelectedObject
        local onFoot = selected ~= nil and foot ~= nil and selected:IsDescendantOf(foot)
        drawTabs()
        draw()
        page.CanvasPosition = at
        local button = if onFoot and foot ~= nil then foot:FindFirstChildWhichIsA("ImageButton") else nil
        if button ~= nil then
            GuiService.SelectedObject = button
        else
            selectForGamepad()
        end
    end

    function menu.close()
        local gui = screen
        if gui == nil then
            return
        end
        screen, list, page, foot, tabBar, content = nil, nil, nil, nil, nil, nil
        generation += 1
        GuiService.SelectedObject = nil
        setBlur(0, CLOSE_SECONDS)
        for _, child in gui:GetChildren() do
            if child:IsA("GuiObject") then
                Look.fade(child, 0, CLOSE_SECONDS)
            end
        end
        Screens.cover(name, false)
        task.delay(CLOSE_SECONDS + 0.05, function()
            gui:Destroy()
        end)
    end

    function menu.open(want: string?)
        if screen ~= nil or Screens.isCovered() then
            return
        end
        local all = tabs()
        local isThere = false
        for _, entry in all do
            isThere = isThere or entry.id == (want or tab)
        end
        tab = if isThere then want or tab else all[1].id
        generation += 1
        local mine = generation
        local gui = Instance.new("ScreenGui")
        gui.Name = name
        gui.ResetOnSpawn = false
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
        gui.DisplayOrder = 20
        local scale = Instance.new("UIScale")
        scale.Parent = gui
        gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
        screen = gui
        Screens.cover(name, true)
        setBlur(BLUR, OPEN_SECONDS)
        build(gui)
        for _, child in gui:GetChildren() do
            if child:IsA("GuiObject") then
                Look.fade(child, 0, 0)
                Look.fade(child, 1, OPEN_SECONDS)
            end
        end
        selectForGamepad()
        gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            if generation == mine then
                build(gui)
            end
        end)
    end

    function menu.toggle()
        if screen ~= nil then
            menu.close()
        else
            menu.open()
        end
    end

    -- A scene that begins while the menu is open closes it.
    Screens.onCover(function(what)
        if what ~= name then
            menu.close()
        end
    end)
    UserInputService.InputBegan:Connect(function(input: InputObject)
        if screen == nil then
            return
        end
        if input.KeyCode == Enum.KeyCode.ButtonB then
            menu.close()
        elseif input.KeyCode == Enum.KeyCode.ButtonR1 or input.KeyCode == Enum.KeyCode.ButtonL1 then
            local all = tabs()
            for i, entry in all do
                if entry.id == tab then
                    local step = if input.KeyCode == Enum.KeyCode.ButtonR1 then 1 else -1
                    setTab(all[(i - 1 + step) % #all + 1].id)
                    break
                end
            end
        end
    end)

    return menu
end

return Menu
