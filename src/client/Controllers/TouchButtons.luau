--!strict

--[[
    The buttons on a touch screen: diamond stones with icons, round Roblox's own jump button
    (Ui/TouchPlaces). Each controller adds its own button here and gets the same calls as for a
    key. They step aside with the rest of the screen (Screens), and when the player picks up a
    keyboard or a gamepad.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TouchPlaces = require(Shared:WaitForChild("Ui"):WaitForChild("TouchPlaces"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)

-- The same shape as a ContextActionService handler, so a controller can use one for both.
export type Handler = (string, Enum.UserInputState, InputObject) -> any

local ACTION = "Touch"

local TouchButtons = {}

local gui: ScreenGui? = nil
local buttons: { [TouchPlaces.ButtonId]: ImageButton } = {}

-- Roblox's jump button, once there is one.
local function jumpButton(): GuiObject?
    local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
    local touch = if playerGui ~= nil then playerGui:FindFirstChild("TouchGui") else nil
    local jump = if touch ~= nil then touch:FindFirstChild("JumpButton", true) else nil
    return if jump ~= nil and jump:IsA("GuiObject") then jump else nil
end

local function place()
    local screen = gui
    if screen == nil then
        return
    end
    local area = screen.AbsoluteSize
    local isPhone = math.min(area.X, area.Y) <= 500
    -- Where Roblox puts it, until it is there to be measured.
    local size = if isPhone then 70 else 120
    local middle = if isPhone then Vector2.new(area.X - 60, area.Y - 55) else Vector2.new(area.X - 110, area.Y - 150)
    local jump = jumpButton()
    if jump ~= nil and jump.AbsoluteSize.X > 0 then
        size = jump.AbsoluteSize.X
        middle = jump.AbsolutePosition + jump.AbsoluteSize / 2 - screen.AbsolutePosition
    end
    for id: TouchPlaces.ButtonId, button in buttons do
        local at = TouchPlaces.of(id, size)
        button.Position = UDim2.fromOffset(middle.X + at.x, middle.Y + at.y)
        button.Size = UDim2.fromOffset(at.size, at.size)
    end
end

local function build(): ScreenGui
    local screen = Instance.new("ScreenGui")
    screen.Name = "TouchButtons"
    screen.ResetOnSpawn = false
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.DisplayOrder = 2
    screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    Screens.add(screen)
    gui = screen
    screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
    local function show(kind: InputKind.Kind)
        for _, button in buttons do
            button.Visible = kind == "Touch"
        end
        if kind == "Touch" then
            place()
        end
    end
    InputKind.onChanged(show)
    -- The jump button comes a little later than this, and again after some deaths.
    task.spawn(function()
        for _ = 1, 10 do
            task.wait(1)
            place()
        end
    end)
    Players.LocalPlayer.CharacterAdded:Connect(function()
        task.delay(1, place)
    end)
    return screen
end

-- Adds a button. `handler` hears when a finger goes down on it and when it lets go.
function TouchButtons.add(id: TouchPlaces.ButtonId, icon: UiArt.SpriteName, handler: Handler)
    local screen = gui or build()
    local button = Look.diamond(id, 50, icon)
    button.AnchorPoint = Vector2.new(0.5, 0.5)
    button.Selectable = false
    button.Visible = InputKind.get() == "Touch"
    button.Parent = screen
    buttons[id] = button
    local finger: InputObject? = nil
    button.InputBegan:Connect(function(input: InputObject)
        if finger == nil and input.UserInputType == Enum.UserInputType.Touch then
            finger = input
            Look.light(button, true)
            handler(ACTION, Enum.UserInputState.Begin, input)
            -- The finger may let go anywhere, not only on the button.
            local changed: RBXScriptConnection
            changed = input.Changed:Connect(function()
                if
                    input.UserInputState == Enum.UserInputState.End
                    or input.UserInputState == Enum.UserInputState.Cancel
                then
                    changed:Disconnect()
                    finger = nil
                    Look.light(button, false)
                    handler(ACTION, Enum.UserInputState.End, input)
                end
            end)
        end
    end)
    place()
end

-- Shows another icon on a button.
function TouchButtons.setIcon(id: TouchPlaces.ButtonId, icon: UiArt.SpriteName)
    local button: ImageButton? = buttons[id]
    if button ~= nil then
        Look.setDiamondIcon(button, icon)
    end
end

return TouchButtons
