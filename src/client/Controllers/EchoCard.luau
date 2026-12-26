--!strict

--[[
    The card that Echo's things are read on: a piece of the old writing
    (WritingController), and what it does for you, once, after it has woken (EchoGiftsCard).
    Its lines are written out one after another. It closes by its button, Esc or B, and by
    itself after a while. One at a time: a new one takes the place of the old one.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("Ui"):WaitForChild("HudLayout"))
local MenuLayout = require(Shared:WaitForChild("Ui"):WaitForChild("MenuLayout"))

local Look = require(script.Parent.Look)
local UiScale = require(script.Parent.UiScale)

-- The frame's corners, next to those of a big menu, and how far inside it the line of light runs.
local CORNER = 0.8
local LINE = MenuLayout.Line * CORNER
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

local open: { gui: ScreenGui, card: Frame, running: RBXScriptConnection, closed: (() -> ())? }? = nil

-- Her own hand.
local function slanted(): Font
    return Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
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
    Look.fade(now.card, 0, FADE)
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
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(gui)

    local camera = workspace.CurrentCamera
    local view = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
    local longest = 0
    for _, line in what.lines do
        longest = math.max(longest, utf8.len(line.text) or #line.text)
    end
    -- Smoke inside one line of light, as high as what is written in it.
    local card = Look.holder("Card", gui)
    card.AnchorPoint = Vector2.new(0.5, 1)
    card.Position = UDim2.new(0.5, 0, 1, -above())
    card.Size = UDim2.fromOffset(HudLayout.cardWidth(view.X, view.Y, longest), 0)
    local back = Instance.new("ImageLabel")
    back.Name = "Back"
    back.Size = UDim2.fromScale(1, 1)
    Look.paint(back, "Menu", CORNER)
    back.Parent = card
    local gem = Look.icon(card, "Gem", 30)
    gem.AnchorPoint = Vector2.new(0.5, 0.5)
    gem.Position = UDim2.new(0.5, 0, 0, LINE)
    gem.ZIndex = 2
    local words = Look.holder("Words", card)
    words.ZIndex = 3
    words.Size = UDim2.fromScale(1, 0)
    words.AutomaticSize = Enum.AutomaticSize.Y
    Look.padding(words, LINE + 26, LINE + 17)
    Look.list(words, 7)
    Look.follow(card, words, "Y")

    Look.text(words, what.heading, "Quiet", { size = 17, order = 1, color = Look.Light })
    Look.text(words, what.title, "Title", { size = 30, order = 2 })
    Look.rule(words, 3)

    -- What is written out, in order, and when each of it begins.
    type Written = { label: TextLabel, from: number, long: number }
    local written: { Written } = {}
    local at = FADE
    for i, line in what.lines do
        local under: Instance = words
        local name = line.name
        if name ~= nil then
            -- The name and what it says stand close together.
            local pair = Look.holder("Pair", words)
            pair.LayoutOrder = 10 * i
            pair.Size = UDim2.fromScale(1, 0)
            pair.AutomaticSize = Enum.AutomaticSize.Y
            Look.list(pair, 0)
            under = pair
            Look.text(under, name, "Name", { size = 19, order = 1, color = Look.Brass })
        end
        local made = Look.text(under, line.text, "Body", { size = 20, order = 10 * i + 1 })
        if what.handwritten then
            made.FontFace = slanted()
        end
        made.MaxVisibleGraphemes = 0
        local long = utf8.len(line.text) or #line.text
        table.insert(written, { label = made, from = at, long = long })
        at += long / WRITES + PAUSE
    end
    -- The last line has the button at its end.
    local foot = Look.holder("Foot", words)
    foot.LayoutOrder = 900
    foot.Size = UDim2.new(1, 0, 0, 44)
    if what.footer ~= nil then
        local last = Look.text(foot, what.footer, "Quiet", { size = 17 })
        last.AutomaticSize = Enum.AutomaticSize.None
        last.Size = UDim2.new(1, -140, 1, 0)
    end
    local button = Look.key("Close", "Go on", "Stone", 19, 0.8)
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.fromScale(1, 0)
    button.Size = UDim2.fromOffset(120, 44)
    button.Selectable = false
    button.Parent = foot
    button.Activated:Connect(EchoCard.close)

    Look.fade(card, 0, 0)
    Look.fade(card, 1, FADE)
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
    open = { gui = gui, card = card, running = running, closed = what.closed }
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
