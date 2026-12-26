--!strict

--[[
    The short lines low in the middle of the screen: what you just gained ("Iron +3, 312 of
    500"), and what the valley has to say. They wait while a scene or a menu covers the screen,
    so nothing is missed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local PickupFeed = require(Shared:WaitForChild("Ui"):WaitForChild("PickupFeed"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)

type Notice = { text: string, kind: string, ends: number, label: Frame? }

local NOTICE_SECONDS = 4
local MAX_NOTICES = 3
local FADE_SECONDS = 0.35

local HudFeed = {}

-- Where the lines are over a boss's bar, from the bottom of the screen.
local OVER_BOSS = 96

local holder: Frame? = nil
local base = 34
local bossBar = false
local letters = 1
local capacity = 0
local feed = PickupFeed.new()
local pickupRows: { [Items.ItemId]: Frame } = {}
local notices: { Notice } = {}
local noticeCount = 0

-- One line over soft smoke.
local function line(parent: Frame, name: string, order: number, height: number): (Frame, Frame)
    local outer = Look.holder(name, parent)
    outer.LayoutOrder = order
    outer.Size = UDim2.fromOffset(0, height * letters)
    outer.AutomaticSize = Enum.AutomaticSize.X
    local inner = Look.holder("Words", outer)
    inner.Size = UDim2.fromScale(0, 1)
    inner.AutomaticSize = Enum.AutomaticSize.X
    Look.list(inner, 9 * letters, true)
    Look.smoke(outer, "Streak", 56 * letters, 7 * letters, letters)
    return outer, inner
end

local function appear(row: Frame)
    Look.fade(row, 0, 0)
    Look.fade(row, 1, FADE_SECONDS)
end

local function leave(row: Frame)
    Look.fade(row, 0, FADE_SECONDS)
    task.delay(FADE_SECONDS + 0.05, function()
        row:Destroy()
    end)
end

local function drawPickup(parent: Frame, entry: PickupFeed.Line, order: number)
    local old: Frame? = pickupRows[entry.id]
    local outer, inner = line(parent, "Gained", order, 42)
    local icon: UiArt.SpriteName? = UiArt.iconOf(entry.id)
    if icon ~= nil then
        Look.icon(inner, icon, 32 * letters, 1)
    end
    Look.text(inner, Items.get(entry.id).displayName, "Name", {
        size = 20 * letters,
        order = 2,
        fits = true,
        edged = true,
    })
    Look.text(inner, `+{entry.gained}`, "Body", {
        size = 20 * letters,
        order = 3,
        color = Look.Light,
        fits = true,
        edged = true,
    })
    Look.text(inner, if capacity > 0 then `{entry.total} / {capacity}` else tostring(entry.total), "Quiet", {
        size = 17 * letters,
        order = 4,
        fits = true,
        edged = true,
    })
    pickupRows[entry.id] = outer
    if old ~= nil then
        old:Destroy()
    else
        appear(outer)
    end
end

local function drawPickups()
    local parent = holder
    if parent == nil then
        return
    end
    local up: { [Items.ItemId]: boolean } = {}
    for i, entry in feed.lines do
        up[entry.id] = true
        drawPickup(parent, entry, 1000 + i)
    end
    for id: Items.ItemId, row in pickupRows do
        if not up[id] then
            pickupRows[id] = nil
            leave(row)
        end
    end
end

local function drawNotice(notice: Notice)
    local parent = holder
    if parent == nil then
        return
    end
    noticeCount += 1
    local outer, inner = line(parent, "Notice", noticeCount, 34)
    local gem: UiArt.SpriteName = if notice.kind == "Success" then "GemOn" else "Gem"
    Look.icon(inner, gem, 34 * letters, 1)
    Look.text(inner, notice.text, "Body", {
        size = 20 * letters,
        order = 2,
        color = if notice.kind == "Warning" then Look.Bad else Look.Ink,
        fits = true,
        edged = true,
    })
    notice.label = outer
    appear(outer)
end

local function settle()
    if holder ~= nil then
        holder.Position = UDim2.new(0.5, 0, 1, -(if bossBar then math.max(base, OVER_BOSS) else base))
    end
end

-- Shows a short message for a few seconds.
function HudFeed.say(text: string, kind: string)
    local notice: Notice = { text = text, kind = kind, ends = math.huge, label = nil }
    table.insert(notices, notice)
end

-- What the player holds now. Anything new gets a line.
function HudFeed.hold(state: Remotes.StateSnapshot)
    capacity = state.capacity
    if PickupFeed.update(feed, state.inventory, os.clock()) then
        drawPickups()
    end
end

-- Puts the lines `up` pixels from the bottom of `gui`, with letters this much bigger.
function HudFeed.build(gui: ScreenGui, up: number, letterScale: number)
    letters = letterScale
    base = up
    pickupRows = {}
    local frame = Look.holder("Feed", gui)
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Size = UDim2.new(1, 0, 0, 260)
    local layout = Look.list(frame, 8)
    layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    holder = frame
    settle()
    for _, notice in notices do
        if notice.label ~= nil then
            drawNotice(notice)
        end
    end
    drawPickups()
end

-- A boss's bar is on the screen, or gone: the lines make room for it.
function HudFeed.setBossBar(on: boolean)
    bossBar = on
    settle()
end

function HudFeed.start()
    task.spawn(function()
        while true do
            task.wait(0.1)
            local now = os.clock()
            if Screens.isCovered() then
                -- Nobody can see them now: they keep their time.
                for _, entry in feed.lines do
                    entry.at = now
                end
                for _, notice in notices do
                    if notice.label ~= nil then
                        notice.ends = now + NOTICE_SECONDS
                    end
                end
                continue
            end
            if PickupFeed.expire(feed, now) then
                drawPickups()
            end
            local shown = 0
            for i = #notices, 1, -1 do
                local notice = notices[i]
                if now >= notice.ends then
                    table.remove(notices, i)
                    if notice.label ~= nil then
                        leave(notice.label)
                    end
                elseif notice.label ~= nil then
                    shown += 1
                end
            end
            -- The next ones wait for room, in the order they came.
            for _, notice in notices do
                if notice.label == nil and shown < MAX_NOTICES then
                    shown += 1
                    notice.ends = now + NOTICE_SECONDS
                    drawNotice(notice)
                end
            end
        end
    end)
end

return HudFeed
