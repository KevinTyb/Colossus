--!strict

--[[
    The dark card that Echo's things are read on: a piece of the old writing
    (WritingController), and what it does for you, once, after it has woken (EchoGiftsCard).
    Its lines are written out one after another. It closes by its button, Esc or B, and by
    itself after a while. One at a time: a new one takes the place of the old one.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"):WaitForChild("HudLayout"))

local UiScale = require(script.Parent.UiScale)

local INK = Color3.fromHex("#1D2027")
local PARCHMENT = Color3.fromHex("#F4EBD8")
local GOLD = Color3.fromHex("#E8C27A")
local PALE = Color3.fromHex("#9FF5E6")
local WIDTH = 600
-- Above the bottom of the screen by this much, and where the screen is lower than that (phones,
-- in the card's own pixels), by less, so that a long card fits.
local ABOVE, LOW_SCREEN, ABOVE_LOW = 96, 640, 28
-- Letters written out in a second, and the pause between two lines (seconds).
local WRITES, PAUSE = 46, 0.35
local FADE = 0.35

export type Line = {
    text: string,
    -- A name above it, for a list of things.
    name: string?,
}

export type Card = {
    heading: string,
    title: string,
    lines: { Line },
    footer: string?,
    -- In her own hand (slanted), or plain.
    handwritten: boolean,
    -- How long it stays after all of it is written (seconds).
    stays: number,
    closed: (() -> ())?,
}

local EchoCard = {}

-- One thing that fades with the card: which of its properties, and what it is when it shows.
type Fading = { thing: Instance, property: string, shown: number }

local open: { gui: ScreenGui, running: RBXScriptConnection, fading: { Fading }, closed: (() -> ())? }? = nil

local function fade(fading: { Fading }, shows: boolean)
    for _, each in fading do
        TweenService:Create(each.thing, TweenInfo.new(FADE), {
            [each.property] = if shows then each.shown else 1,
        }):Play()
    end
end

local function label(parent: Instance, order: number, text: string, font: Font, size: number, color: Color3): TextLabel
    local made = Instance.new("TextLabel")
    made.BackgroundTransparency = 1
    made.Size = UDim2.fromScale(1, 0)
    made.AutomaticSize = Enum.AutomaticSize.Y
    made.TextWrapped = true
    made.TextXAlignment = Enum.TextXAlignment.Left
    made.FontFace = font
    made.TextSize = size
    made.TextColor3 = color
    made.LineHeight = 1.08
    made.Text = text
    made.LayoutOrder = order
    made.Parent = parent
    return made
end

local function garamond(italic: boolean): Font
    local base = Font.fromEnum(Enum.Font.Garamond)
    return Font.new(
        base.Family,
        Enum.FontWeight.Regular,
        if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal
    )
end

local function above(): number
    local camera = workspace.CurrentCamera
    if camera == nil then
        return ABOVE
    end
    local view = camera.ViewportSize
    local high = view.Y / HudLayout.compute(view.X, view.Y).scale
    return if high < LOW_SCREEN then ABOVE_LOW else ABOVE
end

function EchoCard.close()
    local now = open
    if now == nil then
        return
    end
    open = nil
    now.running:Disconnect()
    local gui = now.gui
    fade(now.fading, false)
    task.delay(FADE + 0.05, function()
        gui:Destroy()
    end)
    if now.closed ~= nil then
        now.closed()
    end
end

function EchoCard.isOpen(): boolean
    return open ~= nil
end

function EchoCard.show(what: Card)
    EchoCard.close()
    local gui = Instance.new("ScreenGui")
    gui.Name = "EchoCard"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 16
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(gui)

    local card = Instance.new("Frame")
    card.Name = "Card"
    card.AnchorPoint = Vector2.new(0.5, 1)
    card.Position = UDim2.new(0.5, 0, 1, -above())
    card.Size = UDim2.fromOffset(WIDTH, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = INK
    card.BackgroundTransparency = 1
    card.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = card
    local stroke = Instance.new("UIStroke")
    stroke.Color = GOLD
    stroke.Thickness = 1.5
    stroke.Transparency = 1
    stroke.Parent = card
    local padding = Instance.new("UIPadding")
    padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 16), UDim.new(0, 16)
    padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 22), UDim.new(0, 22)
    padding.Parent = card
    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0, 9)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = card

    local bold = Font.fromEnum(Enum.Font.GothamBold)
    label(card, 1, string.upper(what.heading), bold, 12, PALE)
    label(card, 2, what.title, Font.fromEnum(Enum.Font.FredokaOne), 24, PARCHMENT)

    -- What is written out, in order, and when each of it begins.
    type Written = { label: TextLabel, from: number, long: number }
    local written: { Written } = {}
    local at = FADE
    for i, line in what.lines do
        local under: Instance = card
        local name = line.name
        if name ~= nil then
            -- The name and what it says stand close together.
            local pair = Instance.new("Frame")
            pair.LayoutOrder = 10 * i
            pair.BackgroundTransparency = 1
            pair.Size = UDim2.fromScale(1, 0)
            pair.AutomaticSize = Enum.AutomaticSize.Y
            pair.Parent = card
            local pairList = Instance.new("UIListLayout")
            pairList.Padding = UDim.new(0, 2)
            pairList.SortOrder = Enum.SortOrder.LayoutOrder
            pairList.Parent = pair
            under = pair
            label(under, 1, name, bold, 16, GOLD)
        end
        local made = label(under, 10 * i + 1, line.text, garamond(what.handwritten), 21, PARCHMENT)
        made.MaxVisibleGraphemes = 0
        local long = utf8.len(line.text) or #line.text
        table.insert(written, { label = made, from = at, long = long })
        at += long / WRITES + PAUSE
    end
    if what.footer ~= nil then
        label(card, 900, what.footer, Font.fromEnum(Enum.Font.GothamMedium), 13, GOLD)
    end

    local button = Instance.new("TextButton")
    button.Name = "Close"
    button.LayoutOrder = 1000
    button.Size = UDim2.new(1, 0, 0, 34)
    button.BackgroundColor3 = PARCHMENT
    button.BackgroundTransparency = 1
    button.TextTransparency = 1
    button.FontFace = bold
    button.TextSize = 15
    button.TextColor3 = PARCHMENT
    button.Text = "Go on"
    button.Parent = card
    local round = Instance.new("UICorner")
    round.CornerRadius = UDim.new(0, 8)
    round.Parent = button
    button.Activated:Connect(EchoCard.close)

    local fading: { Fading } = {
        { thing = card, property = "BackgroundTransparency", shown = 0.12 },
        { thing = stroke, property = "Transparency", shown = 0.25 },
        { thing = button, property = "BackgroundTransparency", shown = 0.88 },
        { thing = button, property = "TextTransparency", shown = 0 },
    }
    for _, child in card:GetDescendants() do
        if child:IsA("TextLabel") then
            child.TextTransparency = 1
            table.insert(fading, { thing = child :: Instance, property = "TextTransparency", shown = 0 })
        end
    end
    fade(fading, true)
    local began, ends = os.clock(), at + what.stays
    local running = RunService.Heartbeat:Connect(function()
        local since = os.clock() - began
        for _, piece in written do
            local seen = math.floor((since - piece.from) * WRITES)
            piece.label.MaxVisibleGraphemes = if seen >= piece.long then -1 else math.max(seen, 0)
        end
        if since > ends then
            EchoCard.close()
        end
    end)
    open = { gui = gui, running = running, fading = fading, closed = what.closed }
end

function EchoCard.start()
    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if open == nil or processed then
            return
        end
        if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
            EchoCard.close()
        end
    end)
end

return EchoCard
