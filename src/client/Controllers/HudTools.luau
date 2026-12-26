--!strict

--[[
    Your tools in the corner of the screen, each with its key: the blade (or bare hands), the
    pick, the scanner and the Journal. The one you hold is lit. A click works too. On a touch
    screen the touch buttons do this job, so the row isn't there.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ToolConfig = require(Shared:WaitForChild("Config"):WaitForChild("ToolConfig"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local InputKind = require(script.Parent.InputKind)
local JournalController = require(script.Parent.JournalController)
local Look = require(script.Parent.Look)
local ScannerController = require(script.Parent.ScannerController)
local StateController = require(script.Parent.StateController)
local ToolController = require(script.Parent.ToolController)
local TouchButtons = require(script.Parent.TouchButtons)

type ToolId = "Weapon" | "Pick" | "Scan" | "Journal"
type Tool = {
    id: ToolId,
    icon: UiArt.SpriteName,
    key: string,
    button: Enum.KeyCode,
    use: () -> (),
}

local STONE, GAP, CAP = 54, 8, 30

local HudTools = {}

local tools: { Tool } = {
    {
        id = "Weapon",
        icon = "IconBlade",
        key = "1",
        button = Enum.KeyCode.DPadRight,
        use = function()
            ToolController.hold("Weapon")
        end,
    },
    {
        id = "Pick",
        icon = "IconPick",
        key = "2",
        button = Enum.KeyCode.DPadRight,
        use = function()
            ToolController.hold("Pick")
        end,
    },
    {
        id = "Scan",
        icon = "IconScan",
        key = "Q",
        button = Enum.KeyCode.ButtonY,
        use = function()
            ScannerController.scan()
        end,
    },
    {
        id = "Journal",
        icon = "IconJournal",
        key = "J",
        button = Enum.KeyCode.DPadUp,
        use = function()
            JournalController.toggle()
        end,
    },
}

local row: Frame? = nil
local stones: { [ToolId]: ImageButton } = {}

-- The icon of what hits things: bare hands until the Groundskeeper gives you his blade.
function HudTools.weaponIcon(): UiArt.SpriteName
    local state = StateController.get()
    return if state ~= nil and state.gauntletTier >= 2 then "IconBlade" else "IconFist"
end

-- Lights the tool in the hand.
local function paint()
    local held = ToolController.held()
    TouchButtons.setIcon("Strike", HudTools.weaponIcon())
    TouchButtons.setIcon("Swap", if held == "Pick" then HudTools.weaponIcon() else "IconPick")
    if row == nil then
        return
    end
    for _, tool in tools do
        local stone = stones[tool.id]
        Look.light(stone, tool.id == held)
        if tool.id == "Weapon" then
            Look.setDiamondIcon(stone, HudTools.weaponIcon())
        end
    end
end

-- Draws the row again, for the keys or the gamepad's buttons.
local function fill(parent: Frame, kind: InputKind.Kind)
    for _, child in parent:GetChildren() do
        if child:IsA("GuiObject") then
            child:Destroy()
        end
    end
    parent.Visible = kind ~= "Touch"
    for i, tool in tools do
        local slot = Look.holder(tool.id, parent)
        slot.LayoutOrder = i
        slot.Size = UDim2.fromOffset(STONE, STONE + CAP - 8)
        local stone = Look.diamond("Stone", STONE, tool.icon)
        stone.Parent = slot
        stone.Activated:Connect(tool.use)
        stones[tool.id] = stone
        local cap: ImageLabel
        if kind == "Gamepad" then
            cap = Instance.new("ImageLabel")
            cap.BackgroundTransparency = 1
            cap.Size = UDim2.fromOffset(CAP - 4, CAP - 4)
            cap.Image = UserInputService:GetImageForKeyCode(tool.button)
            cap.Parent = slot
        else
            cap = Look.cap(slot, tool.key, CAP)
        end
        cap.AnchorPoint = Vector2.new(0.5, 1)
        cap.Position = UDim2.fromScale(0.5, 1)
        cap.ZIndex = 3
    end
    paint()
end

-- Puts the row in the bottom right corner of `gui`.
function HudTools.build(gui: ScreenGui)
    local holder = Look.holder("Tools", gui)
    holder.AnchorPoint = Vector2.new(1, 1)
    holder.Position = UDim2.new(1, -18, 1, -14)
    holder.Size = UDim2.fromOffset((STONE + GAP) * #tools - GAP, STONE + CAP - 8)
    Look.list(holder, GAP, true)
    row = holder
    fill(holder, InputKind.get())
end

function HudTools.start()
    InputKind.onChanged(function(kind)
        if row ~= nil then
            fill(row, kind)
        end
    end)
    StateController.subscribe(paint)
    local function watch(character: Model)
        character:GetAttributeChangedSignal(ToolConfig.Attribute):Connect(paint)
        paint()
    end
    Players.LocalPlayer.CharacterAdded:Connect(watch)
    if Players.LocalPlayer.Character ~= nil then
        watch(Players.LocalPlayer.Character)
    end
end

return HudTools
