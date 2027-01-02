--!strict

--[[
    What you can do with the thing you stand by (mine, repair, talk): the key on a small stone,
    and the words beside it over soft smoke. Holding the key fills the stone with light. On a
    touch screen it is a button low in the middle, where either thumb reaches it, instead of
    words floating over the thing itself.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local UiArt = require(shared:WaitForChild("Config"):WaitForChild("UiArt"))
local TouchPlaces = require(shared:WaitForChild("Ui"):WaitForChild("TouchPlaces"))

local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)
local UiScale = require(script.Parent.UiScale)

type Shown = {
    root: BillboardGui | ImageButton,
    light: ImageLabel,
    connections: { RBXScriptConnection },
    filling: Tween?,
}

-- The icon of a touch button, by what the prompt does.
local ICONS: { [string]: UiArt.SpriteName } = {
    Mine = "IconPick",
    Craft = "IconAncientAlloy",
    Repair = "IconMechanicalActuator",
    Read = "IconJournal",
    Jobs = "IconJournal",
    Examine = "IconScan",
    Mend = "IconEnergyConduit",
    ["Pick up"] = "IconSatchel",
    Awaken = "IconGuardianCore",
    Accept = "IconGuardianCore",
    ["Place Energy Conduit"] = "IconEnergyConduit",
    ["Talk to it"] = "IconOwl",
    ["Go down"] = "IconBlade",
    ["Go now"] = "IconBlade",
    ["Go this way"] = "IconGuide",
    ["Help up"] = "IconGuardianCore",
    ["All runs"] = "IconGuide",
    ["Go back up"] = "IconGuardianCore",
}
local KEY_NAMES: { [Enum.KeyCode]: string } = {
    [Enum.KeyCode.Space] = "Space",
    [Enum.KeyCode.Return] = "Enter",
}

-- About half the width of the touch button with its words.
local HALF_WIDTH = 215

local PromptController = {}

-- The ones that float beside things have a screen of their own, which nothing scales.
local boards: ScreenGui? = nil
local column: Frame? = nil
local shown: { [ProximityPrompt]: Shown } = {}

local function keyName(code: Enum.KeyCode): string
    local known = KEY_NAMES[code]
    if known ~= nil then
        return known
    end
    local name = UserInputService:GetStringForKeyCode(code)
    return if name ~= "" then name else code.Name
end

-- Light that rises in a stone while the key is held. Nothing of it shows at first.
local function risingLight(stone: GuiObject): ImageLabel
    local light = Look.icon(stone, "DiamondOn", 0)
    light.Name = "Rising"
    light.Size = UDim2.fromScale(1, 1)
    light.ImageTransparency = 0
    light.ZIndex = 1
    local level = Instance.new("UIGradient")
    level.Rotation = 90
    -- Clear above the middle of the gradient and full below it: moving it up fills the stone.
    level.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.48, 1),
        NumberSequenceKeypoint.new(0.52, 0),
        NumberSequenceKeypoint.new(1, 0),
    })
    level.Offset = Vector2.new(0, 0.55)
    level.Parent = light
    return light
end

local function fill(prompt: ProximityPrompt)
    local entry = shown[prompt]
    local level = if entry ~= nil then entry.light:FindFirstChildOfClass("UIGradient") else nil
    if entry == nil or level == nil then
        return
    end
    local seconds = math.max(prompt.HoldDuration, 0.08)
    local tween =
        TweenService:Create(level, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Offset = Vector2.new(0, -0.55) })
    entry.filling = tween
    tween:Play()
end

local function empty(prompt: ProximityPrompt)
    local entry = shown[prompt]
    local level = if entry ~= nil then entry.light:FindFirstChildOfClass("UIGradient") else nil
    if entry == nil or level == nil then
        return
    end
    if entry.filling ~= nil then
        entry.filling:Cancel()
        entry.filling = nil
    end
    TweenService:Create(level, TweenInfo.new(0.2), { Offset = Vector2.new(0, 0.55) }):Play()
end

-- The words beside the stone: what it does, and what to.
local function words(parent: Instance, prompt: ProximityPrompt, k: number, hold: string): { RBXScriptConnection }
    local box = Look.holder("Words", parent)
    box.LayoutOrder = 2
    box.AutomaticSize = Enum.AutomaticSize.XY
    box.Size = UDim2.new()
    Look.list(box, -2)
    local action = Look.text(box, "", "Name", { size = 21 * k, order = 1, fits = true, edged = true })
    local thing = Look.text(box, "", "Quiet", { size = 17 * k, order = 2, fits = true, edged = true })
    local function write()
        action.Text = prompt.ActionText
        local parts: { string } = {}
        if prompt.ObjectText ~= "" then
            table.insert(parts, prompt.ObjectText)
        end
        if prompt.HoldDuration > 0 then
            table.insert(parts, hold)
        end
        thing.Text = table.concat(parts, "  ·  ")
        thing.Visible = #parts > 0
    end
    write()
    return {
        prompt:GetPropertyChangedSignal("ActionText"):Connect(write),
        prompt:GetPropertyChangedSignal("ObjectText"):Connect(write),
        prompt:GetPropertyChangedSignal("HoldDuration"):Connect(write),
    }
end

local function appear(row: GuiObject)
    Look.fade(row, 0, 0)
    Look.fade(row, 1, 0.18)
end

-- A finger or a mouse button down on this holds the prompt, until it lets go anywhere.
local function holdsWhilePressed(button: ImageButton, prompt: ProximityPrompt): RBXScriptConnection
    local press: InputObject? = nil
    return button.InputBegan:Connect(function(input: InputObject)
        local isPress = input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1
        if press ~= nil or not isPress then
            return
        end
        press = input
        prompt:InputHoldBegin()
        local changed: RBXScriptConnection
        changed = input.Changed:Connect(function()
            if
                input.UserInputState == Enum.UserInputState.End
                or input.UserInputState == Enum.UserInputState.Cancel
            then
                changed:Disconnect()
                press = nil
                prompt:InputHoldEnd()
            end
        end)
    end)
end

-- Beside the thing itself, for keys and gamepads. A click on it works too.
local function floating(prompt: ProximityPrompt, kind: InputKind.Kind): Shown?
    local parent = prompt.Parent
    if parent == nil or boards == nil then
        return nil
    end
    local at: Instance? = parent
    if parent:IsA("Model") then
        at = parent.PrimaryPart or parent:FindFirstChildWhichIsA("BasePart", true)
    end
    if at == nil then
        return nil
    end
    local board = Instance.new("BillboardGui")
    board.Name = "Prompt"
    board.ResetOnSpawn = false
    board.Adornee = at :: any
    board.AlwaysOnTop = true
    board.LightInfluence = 0
    board.Active = true
    board.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    board.Enabled = not Screens.isCovered()
    -- Made at its right size at once: a UIScale in here can make the words vanish.
    local k = UiScale.now()
    board.Size = UDim2.fromOffset(460 * k, 100 * k)
    -- The middle of the stone is where the prompt is, and the words run to the right of it.
    board.SizeOffset = Vector2.new(0.5 - 45 / 460 + prompt.UIOffset.X / 460, prompt.UIOffset.Y / 100)

    local row = Instance.new("ImageButton")
    row.Name = "Row"
    row.BackgroundTransparency = 1
    row.AutoButtonColor = false
    row.Selectable = false
    row.AnchorPoint = Vector2.new(0, 0.5)
    row.Position = UDim2.fromOffset(24 * k, 50 * k)
    row.Size = UDim2.fromOffset(0, 46 * k)
    Look.smoke(row, "Streak", 34 * k, 10 * k, k)
    local inner = Look.holder("Inner", row)
    inner.AutomaticSize = Enum.AutomaticSize.X
    inner.Size = UDim2.fromScale(0, 1)
    Look.list(inner, 11 * k, true)
    Look.follow(row, inner, "X")
    local stone: GuiObject
    if kind == "Gamepad" then
        local image = Instance.new("ImageLabel")
        image.BackgroundTransparency = 1
        image.Size = UDim2.fromOffset(42 * k, 42 * k)
        image.Image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
        stone = image
    else
        stone = Look.cap(nil, keyName(prompt.KeyboardKeyCode), 42 * k)
    end
    stone.LayoutOrder = 1
    stone.Parent = inner
    local light = risingLight(stone)
    local connections = words(inner, prompt, k, "Hold")
    table.insert(connections, holdsWhilePressed(row, prompt))
    row.Parent = board
    board.Parent = boards
    appear(row)
    return { root = board, light = light, connections = connections, filling = nil }
end

-- A button low in the middle, for touch screens. All of it can be pressed.
local function pressable(prompt: ProximityPrompt): Shown?
    local parent = column
    if parent == nil then
        return nil
    end
    local button = Instance.new("ImageButton")
    button.Name = "Prompt"
    button.BackgroundTransparency = 1
    button.AutoButtonColor = false
    button.Selectable = false
    button.Size = UDim2.fromOffset(0, 92)
    button.Parent = parent
    Look.smoke(button, "Streak", 50, 8, 1.35)
    local inner = Look.holder("Inner", button)
    inner.AutomaticSize = Enum.AutomaticSize.X
    inner.Size = UDim2.fromScale(0, 1)
    Look.list(inner, 14, true)
    Look.follow(button, inner, "X")
    local stone = Look.diamond("Stone", 88, ICONS[prompt.ActionText] or "IconMark")
    stone.LayoutOrder = 1
    -- The button around it takes the finger.
    stone.Active = false
    stone.Interactable = false
    stone.Parent = inner
    local light = risingLight(stone)
    local connections = words(inner, prompt, 1.35, "Press and hold")

    table.insert(connections, holdsWhilePressed(button, prompt))
    appear(button)
    return { root = button, light = light, connections = connections, filling = nil }
end

local function hide(prompt: ProximityPrompt)
    local entry = shown[prompt]
    if entry == nil then
        return
    end
    shown[prompt] = nil
    for _, connection in entry.connections do
        connection:Disconnect()
    end
    entry.root:Destroy()
end

local function show(prompt: ProximityPrompt)
    hide(prompt)
    local kind: InputKind.Kind = InputKind.get()
    local entry = if kind == "Touch" then pressable(prompt) else floating(prompt, kind)
    if entry == nil then
        return
    end
    shown[prompt] = entry
    table.insert(
        entry.connections,
        prompt.PromptButtonHoldBegan:Connect(function()
            fill(prompt)
        end)
    )
    table.insert(
        entry.connections,
        prompt.PromptButtonHoldEnded:Connect(function()
            empty(prompt)
        end)
    )
end

-- Puts the touch button where it covers none of the others.
local function settle()
    local frame, camera = column, workspace.CurrentCamera
    if frame == nil or camera == nil then
        return
    end
    local scale = UiScale.now()
    local view = camera.ViewportSize
    local x, up = TouchPlaces.promptOn(view.X, view.Y, HALF_WIDTH * scale)
    frame.Position = UDim2.new(0, x / scale, 1, -up / scale)
end

local function useOwnLook(instance: Instance)
    if instance:IsA("ProximityPrompt") then
        instance.Style = Enum.ProximityPromptStyle.Custom
    end
end

function PromptController.start()
    local screen = Instance.new("ScreenGui")
    screen.Name = "Prompts"
    screen.ResetOnSpawn = false
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.DisplayOrder = 3
    screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    Screens.add(screen)
    local floats = Instance.new("ScreenGui")
    floats.Name = "FloatingPrompts"
    floats.ResetOnSpawn = false
    floats.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    floats.Parent = Players.LocalPlayer.PlayerGui
    boards = floats

    local frame = Look.holder("Column", screen)
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Size = UDim2.fromOffset(600, 320)
    local layout = Look.list(frame, 14)
    layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    column = frame
    UiScale.attach(screen, settle)

    for _, descendant in workspace:GetDescendants() do
        useOwnLook(descendant)
    end
    workspace.DescendantAdded:Connect(useOwnLook)
    ProximityPromptService.PromptShown:Connect(show)
    ProximityPromptService.PromptHidden:Connect(hide)
    Screens.onChanged(function(isCovered)
        for _, entry in shown do
            if entry.root:IsA("BillboardGui") then
                entry.root.Enabled = not isCovered
            end
        end
    end)
    InputKind.onChanged(function()
        local open: { ProximityPrompt } = {}
        for prompt in shown do
            table.insert(open, prompt)
        end
        for _, prompt in open do
            show(prompt)
        end
    end)
end

return PromptController
