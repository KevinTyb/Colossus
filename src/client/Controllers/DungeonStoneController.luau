--!strict

--[[
    The stone in the Camp: writes the ten best runs of the week on it (server DungeonBoards reads
    them, Shared/Dungeon/DungeonBoard). "All runs" opens Roblox's own list of players, which has
    the best of everybody and of your friends. The game hides that list otherwise (HudController),
    so it closes again when you walk away.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dungeon = require(Shared:WaitForChild("Dungeon"):WaitForChild("Dungeon"))
local DungeonBoard = require(Shared:WaitForChild("Dungeon"):WaitForChild("DungeonBoard"))

local Look = require(script.Parent.Look)

local TAG = "DungeonStone"
local DETAIL = 44
-- In its own pixels: the edge, the first line of the ten, and from one to the next.
local EDGE, FIRST, STEP = 26, 134, 38

-- How near you must stand to open the list, and how far away it closes.
local NEAR, AWAY = 12, 24

local DungeonStoneController = {}

local isListOpen = false

local function put(label: TextLabel, x: number, y: number, width: number, height: number)
    label.AutomaticSize = Enum.AutomaticSize.None
    label.Position = UDim2.fromOffset(x, y)
    label.Size = UDim2.fromOffset(width, height)
end

local function draw(slab: BasePart)
    local before = slab:FindFirstChild("Board")
    if before ~= nil then
        before:Destroy()
    end
    local gui = Instance.new("SurfaceGui")
    gui.Name = "Board"
    gui.Face = Enum.NormalId.Front
    gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    gui.PixelsPerStud = DETAIL
    gui.LightInfluence = 0.25
    gui.MaxDistance = 120
    local wide = slab.Size.X * DETAIL
    local inner = wide - EDGE * 2
    local middle = Enum.TextXAlignment.Center
    put(Look.text(gui, Dungeon.Name, "Title", { size = 36, align = middle }), EDGE, 24, inner, 42)
    put(Look.text(gui, "The ten best of this week", "Quiet", { size = 22, align = middle }), EDGE, 70, inner, 28)
    local advice = `The Restorer's Blade, and best from level {Dungeon.levelAt(1)}`
    put(Look.text(gui, advice, "Quiet", { size = 17, align = middle }), EDGE, FIRST + STEP * 10 + 3, inner, 22)

    local entries = DungeonBoard.parse(slab:GetAttribute(DungeonBoard.Attribute))
    if #entries == 0 then
        local text = "Nobody yet. Every Monday the stone is clean again."
        put(Look.text(gui, text, "Body", { size = 24, align = middle }), EDGE, FIRST + STEP, inner, STEP * 3)
    end
    local me = Players.LocalPlayer.DisplayName
    for i, entry in entries do
        local y = FIRST + (i - 1) * STEP
        local color = if entry.name == me then Look.Light elseif i <= 3 then Look.Brass else Look.Ink
        local name = Look.text(gui, entry.name, "Body", { size = 24, color = color })
        put(Look.text(gui, `{i}`, "Body", { size = 24, color = color }), EDGE, y, 30, STEP)
        put(name, EDGE + 34, y, inner - 34 - 148, STEP)
        name.TextWrapped = false
        name.TextTruncate = Enum.TextTruncate.AtEnd
        local right = Enum.TextXAlignment.Right
        local far = Look.text(gui, `{entry.rooms}`, "Body", { size = 24, color = color, align = right })
        put(far, wide - EDGE - 144, y, 50, STEP)
        local time = Look.text(gui, Dungeon.time(entry.seconds), "Quiet", { size = 21, align = right })
        put(time, wide - EDGE - 88, y, 88, STEP)
    end
    if #entries > 0 then
        local right = Enum.TextXAlignment.Right
        put(Look.text(gui, "rooms", "Quiet", { size = 18, align = right }), wide - EDGE - 154, FIRST - 26, 60, 24)
        put(Look.text(gui, "time", "Quiet", { size = 18, align = right }), wide - EDGE - 88, FIRST - 26, 88, 24)
    end
    gui.Parent = slab
end

local function showList(isOpen: boolean)
    isListOpen = isOpen
    pcall(function()
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, isOpen)
    end)
end

local function offerList(slab: BasePart)
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "AllRunsPrompt"
    prompt.ActionText = "All runs"
    prompt.ObjectText = "Everybody and your friends"
    prompt.KeyboardKeyCode = Enum.KeyCode.T
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
    prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
    prompt.MaxActivationDistance = NEAR
    prompt.RequiresLineOfSight = false
    prompt.UIOffset = Vector2.new(0, 70)
    prompt.Parent = slab
    prompt.Triggered:Connect(function()
        showList(not isListOpen)
        while isListOpen do
            task.wait(0.3)
            if slab.Parent == nil or Players.LocalPlayer:DistanceFromCharacter(slab.Position) > AWAY then
                showList(false)
            end
        end
    end)
end

local function setUp(slab: Instance)
    if slab:IsA("BasePart") then
        offerList(slab)
        slab:GetAttributeChangedSignal(DungeonBoard.Attribute):Connect(function()
            draw(slab)
        end)
        draw(slab)
    end
end

function DungeonStoneController.start()
    for _, slab in CollectionService:GetTagged(TAG) do
        setUp(slab)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUp)
end

return DungeonStoneController
