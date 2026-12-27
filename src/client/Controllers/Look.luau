--!strict

--[[
    How every menu looks: its colours, its letters, and the pieces the screens are built
    from. What speaks to you is light: letters, thin lines and whatever you have chosen, over
    dark smoke. What you press is stone. A screen says what it needs and never picks a colour
    or a font by itself, so a change here changes them all.

    The pieces are cut from one sheet (Config/UiArt). While it isn't uploaded they are plain
    boxes in the same colours.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiArt = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiArt"))

type SpriteName = UiArt.SpriteName
type Picture = ImageLabel | ImageButton

-- What a line of text is, which decides its letters and its colour.
export type TextKind = "Title" | "Name" | "Body" | "Quiet"
export type KeyKind = "Stone" | "Lit" | "Go"
export type TextOptions = {
    size: number?,
    color: Color3?,
    order: number?,
    -- One line that is as wide as its words, for rows. Otherwise it fills the width and wraps.
    fits: boolean?,
    align: Enum.TextXAlignment?,
    -- Dark edges round the letters, for words over the world.
    edged: boolean?,
}

local Look = {}

Look.Ink = Color3.fromHex("#F6EEDD")
Look.Quiet = Color3.fromHex("#B3AB9C")
Look.Brass = Color3.fromHex("#EDC97F")
Look.Light = Color3.fromHex("#7CF5DC")
Look.Bad = Color3.fromHex("#FF9D7D")
Look.Health = Color3.fromHex("#C4503A")
Look.Smoke = Color3.fromHex("#0A0B0C")

local TITLE = Font.new(UiArt.TitleFont)
local BODY = Font.fromEnum(Enum.Font.Garamond)
-- This Garamond draws small letters for its size, so its lines are asked for a little larger.
local BODY_SIZE = 1.2
local SIZES: { [TextKind]: number } = { Title = 24, Name = 20, Body = 18, Quiet = 16 }
local COLOURS: { [TextKind]: Color3 } = { Title = Look.Brass, Name = Look.Ink, Body = Look.Ink, Quiet = Look.Quiet }

-- A piece without its picture: a box in this colour, with this edge.
type Plain = { fill: Color3, edge: Color3, clear: number? }
local STONE = Color3.fromHex("#4A443C")
local PLAIN: { [string]: Plain } = {
    Menu = { fill = Look.Smoke, edge = Look.Brass, clear = 0.12 },
    Smoke = { fill = Look.Smoke, edge = Look.Smoke, clear = 0.4 },
    Streak = { fill = Look.Smoke, edge = Look.Smoke, clear = 0.4 },
    Key = { fill = STONE, edge = Color3.fromHex("#857C6B") },
    KeyOn = { fill = Color3.fromHex("#4A5A52"), edge = Look.Light },
    KeyGo = { fill = Color3.fromHex("#41584F"), edge = Look.Light },
    NamePlate = { fill = STONE, edge = Look.Brass },
    Diamond = { fill = STONE, edge = Look.Brass },
    DiamondOn = { fill = Color3.fromHex("#41584F"), edge = Look.Light },
    DiamondBig = { fill = STONE, edge = Look.Brass },
    Cap = { fill = STONE, edge = Look.Brass },
}
local KEYS: { [KeyKind]: SpriteName } = { Stone = "Key", Lit = "KeyOn", Go = "KeyGo" }
local LETTERS_ON_KEY: { [KeyKind]: Color3 } = {
    Stone = Color3.fromHex("#CFC4AB"),
    Lit = Color3.fromHex("#EAFFFA"),
    Go = Color3.fromHex("#EAFFFA"),
}

local function plainBox(target: any, plain: Plain)
    target.BackgroundTransparency = plain.clear or 0
    target.BackgroundColor3 = plain.fill
    local edge = target:FindFirstChildOfClass("UIStroke")
    if edge == nil then
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = target
        local made = Instance.new("UIStroke")
        made.Thickness = 1.5
        made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        made.Parent = target
        edge = made
    end
    assert(edge ~= nil, "edge")
    edge.Color = plain.edge
end

--[[
    Gives an image one piece of the sheet. `corner` is how big the corners of a stretching
    piece are drawn (1 = as big as on a 1280 x 720 screen).
]]
function Look.paint(picture: Picture, name: SpriteName, corner: number?)
    local target: any = picture
    target.BorderSizePixel = 0
    if UiArt.Sheet == "" then
        target.BackgroundTransparency = 1
        local plain = PLAIN[name]
        if plain ~= nil then
            plainBox(target, plain)
        end
        return
    end
    local sprite = UiArt.get(name)
    target.BackgroundTransparency = 1
    target.Image = UiArt.Sheet
    target.ImageRectOffset = Vector2.new(sprite.x, sprite.y)
    target.ImageRectSize = Vector2.new(sprite.width, sprite.height)
    local edge = sprite.corner
    if edge ~= nil then
        target.ScaleType = Enum.ScaleType.Slice
        local down = sprite.cornerDown or edge
        target.SliceCenter = Rect.new(edge, down, sprite.width - edge, sprite.height - down)
        target.SliceScale = (corner or 1) / UiArt.Detail
    else
        target.ScaleType = Enum.ScaleType.Fit
    end
end

function Look.padding(parent: Instance, x: number, y: number)
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, x)
    padding.PaddingRight = UDim.new(0, x)
    padding.PaddingTop = UDim.new(0, y)
    padding.PaddingBottom = UDim.new(0, y)
    padding.Parent = parent
end

function Look.list(parent: Instance, gap: number, sideways: boolean?): UIListLayout
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, gap)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    if sideways then
        layout.FillDirection = Enum.FillDirection.Horizontal
        layout.VerticalAlignment = Enum.VerticalAlignment.Center
    end
    layout.Parent = parent
    return layout
end

-- An empty holder.
function Look.holder(name: string, parent: Instance?): Frame
    local holder = Instance.new("Frame")
    holder.Name = name
    holder.BackgroundTransparency = 1
    holder.BorderSizePixel = 0
    holder.Parent = parent
    return holder
end

--[[
    Keeps `outer` as wide ("X") or as high ("Y") as the `words` in it. Used where there is also
    something in `outer` that is sized by it, like the smoke: AutomaticSize can't work out two
    sizes that wait for each other.
]]
function Look.follow(outer: GuiObject, words: GuiObject, axis: "X" | "Y")
    local function fit()
        local layer = outer:FindFirstAncestorWhichIsA("LayerCollector")
        local scale = if layer ~= nil then layer:FindFirstChildOfClass("UIScale") else nil
        local by = if scale ~= nil then math.max(scale.Scale, 0.01) else 1
        local size, now = words.AbsoluteSize / by, outer.Size
        outer.Size = if axis == "X"
            then UDim2.new(UDim.new(0, math.ceil(size.X)), now.Y)
            else UDim2.new(now.X, UDim.new(0, math.ceil(size.Y)))
    end
    words:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    fit()
end

-- Dark smoke with soft edges, behind words over the world: a cloud, or a streak behind a single
-- line. It reaches `x` and `y` past its parent.
function Look.smoke(parent: GuiObject, name: "Smoke" | "Streak", x: number, y: number, corner: number?): ImageLabel
    local smoke = Instance.new("ImageLabel")
    smoke.Name = "Smoke"
    smoke.ZIndex = -1
    smoke.Position = UDim2.fromOffset(-x, -y)
    smoke.Size = UDim2.new(1, x * 2, 1, y * 2)
    Look.paint(smoke, name, corner)
    smoke.Parent = parent
    return smoke
end

function Look.text(parent: Instance?, value: string, kind: TextKind, options: TextOptions?): TextLabel
    local want: TextOptions = options or {}
    local isTitle = kind == "Title" or kind == "Name"
    local size = math.round((want.size or SIZES[kind]) * (if isTitle then 1 else BODY_SIZE))
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.FontFace = if isTitle then TITLE else BODY
    label.TextSize = size
    label.TextColor3 = want.color or COLOURS[kind]
    -- Only where a word needs it: rich text can vanish where a UIScale makes it bigger.
    label.RichText = string.find(value, "</", 1, true) ~= nil
    label.Text = value
    label.LayoutOrder = want.order or 0
    if want.fits then
        label.Size = UDim2.fromOffset(0, size + 4)
        label.AutomaticSize = Enum.AutomaticSize.X
    else
        label.Size = UDim2.new(1, 0, 0, size + 4)
        label.AutomaticSize = Enum.AutomaticSize.Y
        label.TextWrapped = true
    end
    label.TextXAlignment = want.align or Enum.TextXAlignment.Left
    if want.edged then
        local edge = Instance.new("UIStroke")
        edge.Color = Look.Smoke
        edge.Thickness = 1.2
        edge.Transparency = 0.45
        edge.Parent = label
    end
    label.Parent = parent
    return label
end

-- A few big letters over the world (a number, a title), filling the billboard they are in.
function Look.floating(board: BillboardGui, value: string, size: number, color: Color3): TextLabel
    local label = Instance.new("TextLabel")
    label.Name = "Text"
    label.BackgroundTransparency = 1
    label.Size = UDim2.fromScale(1, 1)
    label.FontFace = TITLE
    label.TextSize = math.round(size)
    label.TextColor3 = color
    label.TextStrokeColor3 = Look.Smoke
    label.TextStrokeTransparency = 0.25
    label.Text = value
    label.Parent = board
    return label
end

-- A piece or an icon at its own shape. Without the sheet an icon keeps its room but shows nothing.
function Look.icon(parent: Instance?, name: SpriteName, size: number, order: number?): ImageLabel
    local icon = Instance.new("ImageLabel")
    icon.Name = name
    icon.Size = UDim2.fromOffset(size, size)
    icon.LayoutOrder = order or 0
    Look.paint(icon, name)
    icon.Parent = parent
    return icon
end

-- The thin line of light under a title, with a small gem where it starts.
function Look.rule(parent: Instance?, order: number): Frame
    local rule = Look.holder("Rule", parent)
    rule.Size = UDim2.new(1, 0, 0, 10)
    rule.LayoutOrder = order
    local line = Instance.new("Frame")
    line.Name = "Line"
    line.BorderSizePixel = 0
    line.BackgroundColor3 = Look.Brass
    line.AnchorPoint = Vector2.new(0, 0.5)
    line.Position = UDim2.new(0, 6, 0.5, 0)
    line.Size = UDim2.new(1, -6, 0, 1)
    local runsOut = Instance.new("UIGradient")
    runsOut.Transparency = NumberSequence.new(0, 1)
    runsOut.Parent = line
    line.Parent = rule
    local gem = Look.icon(rule, "Gem", 30)
    gem.AnchorPoint = Vector2.new(0.5, 0.5)
    gem.Position = UDim2.new(0, 6, 0.5, 0)
    return rule
end

-- A line that runs out to one side, like light on an edge.
function Look.hairline(parent: Instance, color: Color3, clear: number): Frame
    local line = Instance.new("Frame")
    line.Name = "Hairline"
    line.BorderSizePixel = 0
    line.BackgroundColor3 = color
    line.AnchorPoint = Vector2.new(0, 1)
    line.Position = UDim2.fromScale(0, 1)
    line.Size = UDim2.new(1, 0, 0, 1)
    local runsOut = Instance.new("UIGradient")
    runsOut.Transparency = NumberSequence.new(clear, 1)
    runsOut.Parent = line
    line.Parent = parent
    return line
end

-- The teal light behind a chosen line, brightest at its left edge. Hidden until it is chosen.
function Look.glow(parent: Instance): Frame
    local glow = Instance.new("Frame")
    glow.Name = "Chosen"
    glow.BorderSizePixel = 0
    glow.BackgroundColor3 = Look.Light
    glow.Size = UDim2.fromScale(1, 1)
    glow.Visible = false
    local runsOut = Instance.new("UIGradient")
    runsOut.Transparency = NumberSequence.new(0.7, 1)
    runsOut.Parent = glow
    local edge = Instance.new("Frame")
    edge.Name = "Edge"
    edge.BorderSizePixel = 0
    edge.BackgroundColor3 = Look.Light
    edge.Size = UDim2.new(0, 2, 1, 0)
    edge.Parent = glow
    glow.Parent = parent
    return glow
end

-- A gem in the middle with a line of light running out to both sides, under a big name.
function Look.divider(parent: Instance?, order: number, gem: ("Gem" | "GemOn")?, scale: number?): Frame
    local k = scale or 1
    local divider = Look.holder("Divider", parent)
    divider.Size = UDim2.new(1, 0, 0, 14 * k)
    divider.LayoutOrder = order
    local line = Instance.new("Frame")
    line.Name = "Line"
    line.BorderSizePixel = 0
    line.BackgroundColor3 = if gem == "GemOn" then Look.Light else Look.Brass
    line.AnchorPoint = Vector2.new(0, 0.5)
    line.Position = UDim2.fromScale(0, 0.5)
    line.Size = UDim2.new(1, 0, 0, 1)
    local runsOut = Instance.new("UIGradient")
    runsOut.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0),
        NumberSequenceKeypoint.new(1, 1),
    })
    runsOut.Parent = line
    line.Parent = divider
    local light = Look.icon(divider, gem or "Gem", 34 * k)
    light.AnchorPoint = Vector2.new(0.5, 0.5)
    light.Position = UDim2.fromScale(0.5, 0.5)
    return divider
end

-- `overColor`: of the word over the name, where it isn't the usual light.
export type BannerWords = { over: string?, overColor: Color3?, title: string, under: { string } }

--[[
    A big name in the middle of the screen: a word over it, the name, a line of light, and what
    is said of it, on a breath of smoke. Its place is the caller's. `k` makes it all bigger or
    smaller, where nothing else does.
]]
function Look.banner(parent: Instance?, words: BannerWords, k: number, gem: ("Gem" | "GemOn")?): Frame
    local banner = Look.holder("Banner", parent)
    local over = words.over
    banner.Size = UDim2.fromOffset(560 * k, (76 + #words.under * 28 + (if over ~= nil then 26 else 0)) * k)
    Look.smoke(banner, "Smoke", 70 * k, 34 * k, 1.4 * k)
    local holder = Look.holder("Words", banner)
    holder.Size = UDim2.fromScale(1, 1)
    Look.list(holder, 2 * k).HorizontalAlignment = Enum.HorizontalAlignment.Center
    local middle = Enum.TextXAlignment.Center
    if over ~= nil then
        local color = words.overColor or Look.Light
        Look.text(holder, over, "Body", { size = 19 * k, order = 1, align = middle, edged = true, color = color })
    end
    Look.text(holder, words.title, "Title", { size = 44 * k, order = 2, align = middle, edged = true })
    Look.divider(holder, 3, gem, k)
    for i, line in words.under do
        Look.text(holder, line, "Body", { size = 20 * k, order = 3 + i, align = middle, edged = true })
    end
    return banner
end

-- A thin bar with a fine brass edge. Returns the bar and what fills it.
function Look.bar(parent: Instance?, name: string, height: number, color: Color3): (Frame, Frame)
    local groove = Instance.new("Frame")
    groove.Name = name
    groove.BorderSizePixel = 0
    groove.BackgroundColor3 = Look.Smoke
    groove.BackgroundTransparency = 0.2
    groove.Size = UDim2.new(1, 0, 0, height)
    local edge = Instance.new("UIStroke")
    edge.Color = Look.Brass
    edge.Transparency = 0.4
    edge.Thickness = 1
    edge.Parent = groove
    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.BorderSizePixel = 0
    fill.BackgroundColor3 = color
    fill.Size = UDim2.fromScale(0, 1)
    fill.ZIndex = 2
    fill.Parent = groove
    groove.Parent = parent
    return groove, fill
end

-- Sets how full a bar is (0 to 1).
function Look.fill(fill: Frame, share: number, seconds: number?)
    local goal = { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) }
    TweenService:Create(fill, TweenInfo.new(seconds or 0.25), goal):Play()
end

-- A diamond stone to press, with an icon in it.
function Look.diamond(name: string, size: number, icon: SpriteName?): ImageButton
    local stone = Instance.new("ImageButton")
    stone.Name = name
    stone.AutoButtonColor = false
    stone.Size = UDim2.fromOffset(size, size)
    Look.paint(stone, "Diamond")
    if icon ~= nil then
        local picture = Look.icon(stone, icon, 0)
        picture.Name = "Icon"
        picture.AnchorPoint = Vector2.new(0.5, 0.5)
        picture.Position = UDim2.fromScale(0.5, 0.49)
        picture.Size = UDim2.fromScale(0.44, 0.44)
        picture.ZIndex = 2
    end
    return stone
end

-- Lights a diamond up, or lets it go dark again.
function Look.light(stone: ImageButton, isLit: boolean)
    Look.paint(stone, if isLit then "DiamondOn" else "Diamond")
end

function Look.setDiamondIcon(stone: ImageButton, icon: SpriteName)
    local picture = stone:FindFirstChild("Icon")
    if picture ~= nil and picture:IsA("ImageLabel") then
        Look.paint(picture, icon)
    end
end

-- The letter of a key, on a small stone.
function Look.cap(parent: Instance?, key: string, size: number, order: number?): ImageLabel
    local cap = Look.icon(parent, "Cap", size, order)
    cap.Name = "Cap"
    local letter = Look.text(cap, key, "Body", {
        size = if #key > 2 then size * 0.32 else size * 0.55,
        align = Enum.TextXAlignment.Center,
    })
    letter.Name = "Letter"
    letter.AutomaticSize = Enum.AutomaticSize.None
    letter.TextWrapped = false
    letter.Size = UDim2.fromScale(1, 0.94)
    letter.ZIndex = 2
    return cap
end

-- Makes a button plain stone or lit, or changes which it is.
function Look.setKey(button: ImageButton, kind: KeyKind, corner: number?)
    Look.paint(button, KEYS[kind], corner)
    local label = button:FindFirstChild("Label")
    if label ~= nil and label:IsA("TextLabel") then
        label.TextColor3 = LETTERS_ON_KEY[kind]
    end
end

-- A stone button with words on it.
function Look.key(name: string, words: string, kind: KeyKind, textSize: number, corner: number?): ImageButton
    local button = Instance.new("ImageButton")
    button.Name = name
    button.AutoButtonColor = false
    local label = Look.text(button, words, "Name", {
        size = textSize,
        align = Enum.TextXAlignment.Center,
    })
    label.Name = "Label"
    label.AutomaticSize = Enum.AutomaticSize.None
    label.TextWrapped = false
    label.Size = UDim2.new(1, -12, 1, -6)
    label.Position = UDim2.fromOffset(6, 0)
    label.ZIndex = 2
    Look.setKey(button, kind, corner)
    return button
end

--[[
    Fades something in or out with all that is in it. `shown` is 1 for as it was made and 0
    for gone.
]]
function Look.fade(root: GuiObject, shown: number, seconds: number)
    local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local function one(instance: Instance, property: string)
        local key = `Full{property}`
        local full = instance:GetAttribute(key)
        if type(full) ~= "number" then
            full = (instance :: any)[property]
            instance:SetAttribute(key, full)
        end
        local goal = 1 - (1 - full :: number) * shown
        if seconds <= 0 then
            (instance :: any)[property] = goal
        else
            TweenService:Create(instance, info, { [property] = goal }):Play()
        end
    end
    local all = root:GetDescendants()
    table.insert(all, root)
    for _, instance in all do
        if instance:IsA("GuiObject") then
            one(instance, "BackgroundTransparency")
        end
        if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
            one(instance, "ImageTransparency")
        elseif instance:IsA("TextLabel") or instance:IsA("TextButton") then
            one(instance, "TextTransparency")
        elseif instance:IsA("UIStroke") then
            one(instance, "Transparency")
        end
    end
end

return Look
