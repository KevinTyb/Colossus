--!strict

--[[
    "Remember" at the Restorer's Lodge in the Camp (Kevin's Lodge: "Rest, and remember"):
    a small list of the great moments this player has lived through, each played again
    on request. Purely local, and nothing in a replay changes the save or gives rewards.

    The prompt sits on the part tagged "LodgeMemories" (World/Greybox). It shows once
    there is something to remember: the Groundskeeper's awakening, the Guardian's, and
    the blade drinking the dark at level 10.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))

local BladeAwakening = require(script.Parent.BladeAwakening)
local Cinematic = require(script.Parent.Cinematic)
local ColossusController = require(script.Parent.ColossusController)
local StateController = require(script.Parent.StateController)

local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local BRASS = Color3.fromHex("#C8963E")
local MUTED = Color3.fromHex("#8A8377")

local TAG = "LodgeMemories"
local PROMPT_DISTANCE = 12
local CLOSE_DISTANCE = 22

type Memory = {
    title: string,
    line: string,
    -- Whether this player has lived it.
    lived: (state: any) -> boolean,
    play: () -> (),
}

local GK: Colossi.ColossusId = "Groundskeeper"
local GUARDIAN: Colossi.ColossusId = "Guardian"
local BLADE_FLAG: PlayerFlags.FlagId = "SeenBladeAwakening"

local MEMORIES: { Memory } = {
    {
        title = "The Groundskeeper wakes",
        line = "A lantern lit in the Grove, after a thousand years.",
        lived = function(state: any): boolean
            return Restoration.isAwakened(state.restoration, GK)
        end,
        play = function()
            ColossusController.replay(GK)
        end,
    },
    {
        title = "The blade drinks the dark",
        line = "It should have broken. It did not.",
        lived = function(state: any): boolean
            return state.flags[BLADE_FLAG] == true
        end,
        play = function()
            BladeAwakening.replay()
        end,
    },
    {
        title = "The Guardian wakes",
        line = "The first of them, and the strongest, looks north.",
        lived = function(state: any): boolean
            return Restoration.isAwakened(state.restoration, GUARDIAN)
        end,
        play = function()
            ColossusController.replay(GUARDIAN)
        end,
    },
}

local MemoriesController = {}

local gui: ScreenGui? = nil
local openAt: BasePart? = nil

local function livedMemories(): { Memory }
    local state = StateController.get()
    local lived: { Memory } = {}
    if state == nil then
        return lived
    end
    for _, memory in MEMORIES do
        if memory.lived(state) then
            table.insert(lived, memory)
        end
    end
    return lived
end

local function close()
    local existing = gui
    gui = nil
    openAt = nil
    if existing ~= nil then
        existing:Destroy()
    end
end

local function text(parent: Instance, value: string, size: number, font: Enum.Font, color: Color3): TextLabel
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, 0, 0, size + 4)
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = font
    label.TextSize = size
    label.TextColor3 = color
    label.Text = value
    label.Parent = parent
    return label
end

local function open(at: BasePart)
    close()
    local memories = livedMemories()
    if #memories == 0 then
        return
    end
    local player = Players.LocalPlayer
    local screen = Instance.new("ScreenGui")
    screen.Name = "LodgeMemories"
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.Parent = player:WaitForChild("PlayerGui")
    gui = screen
    openAt = at

    local panel = Instance.new("Frame")
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Size = UDim2.fromOffset(420, 0)
    panel.AutomaticSize = Enum.AutomaticSize.Y
    panel.BackgroundColor3 = PARCHMENT
    panel.Parent = screen
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = panel
    local stroke = Instance.new("UIStroke")
    stroke.Color = BRASS
    stroke.Thickness = 3
    stroke.Parent = panel
    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0, 16)
    padding.PaddingBottom = UDim.new(0, 16)
    padding.PaddingLeft = UDim.new(0, 18)
    padding.PaddingRight = UDim.new(0, 18)
    padding.Parent = panel
    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0, 8)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = panel
    local constraint = Instance.new("UISizeConstraint")
    constraint.MaxSize = Vector2.new(math.huge, math.huge)
    constraint.Parent = panel

    local title = text(panel, "Remember", 24, Enum.Font.FredokaOne, INK)
    title.LayoutOrder = 0
    local hint = text(panel, "Sit a while by the Lodge fire, and live it again.", 14, Enum.Font.GothamMedium, MUTED)
    hint.LayoutOrder = 1

    local first: GuiObject? = nil
    for index, memory in memories do
        local button = Instance.new("TextButton")
        button.LayoutOrder = 1 + index
        button.Size = UDim2.new(1, 0, 0, 56)
        button.BackgroundColor3 = Color3.fromHex("#E8DCC2")
        button.AutoButtonColor = true
        button.Text = ""
        button.Parent = panel
        local round = Instance.new("UICorner")
        round.CornerRadius = UDim.new(0, 10)
        round.Parent = button
        local inner = Instance.new("UIPadding")
        inner.PaddingLeft = UDim.new(0, 12)
        inner.PaddingTop = UDim.new(0, 6)
        inner.Parent = button
        text(button, memory.title, 18, Enum.Font.FredokaOne, INK)
        local line = text(button, memory.line, 13, Enum.Font.GothamMedium, MUTED)
        line.Position = UDim2.fromOffset(0, 24)
        button.Activated:Connect(function()
            close()
            if not Cinematic.isPlaying() then
                memory.play()
            end
        end)
        if first == nil then
            first = button
        end
    end

    local leave = Instance.new("TextButton")
    leave.LayoutOrder = 100
    leave.Size = UDim2.new(1, 0, 0, 34)
    leave.BackgroundTransparency = 1
    leave.Font = Enum.Font.GothamBold
    leave.TextSize = 16
    leave.TextColor3 = BRASS
    leave.Text = "Not now"
    leave.Parent = panel
    leave.Activated:Connect(close)

    local GuiService = game:GetService("GuiService")
    if first ~= nil and GuiService:IsTenFootInterface() then
        GuiService.SelectedObject = first
    end
end

local function setUp(instance: Instance)
    if not instance:IsA("BasePart") or instance:FindFirstChild("RememberPrompt") ~= nil then
        return
    end
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "RememberPrompt"
    prompt.ActionText = "Remember"
    prompt.ObjectText = "Restorer's Lodge"
    prompt.MaxActivationDistance = PROMPT_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.HoldDuration = 0
    prompt.Enabled = #livedMemories() > 0
    prompt.Parent = instance
    prompt.Triggered:Connect(function()
        open(instance)
    end)
end

local function refreshPrompts()
    local any = #livedMemories() > 0
    for _, instance in CollectionService:GetTagged(TAG) do
        local prompt = instance:FindFirstChild("RememberPrompt")
        if prompt ~= nil and prompt:IsA("ProximityPrompt") then
            prompt.Enabled = any
        end
    end
end

function MemoriesController.start()
    for _, instance in CollectionService:GetTagged(TAG) do
        setUp(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUp)
    StateController.subscribe(function()
        refreshPrompts()
    end)
    -- The list closes if the player walks away from the Lodge.
    RunService.Heartbeat:Connect(function()
        local at = openAt
        if at == nil then
            return
        end
        local character = Players.LocalPlayer.Character
        local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
        if root == nil or not root:IsA("BasePart") or (root.Position - at.Position).Magnitude > CLOSE_DISTANCE then
            close()
        end
    end)
end

return MemoriesController
