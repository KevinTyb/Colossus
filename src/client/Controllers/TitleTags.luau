--!strict

--[[
    The titles other players wear (Progression/Titles), in gold over their names. The server
    sets the attribute "Title" on a player who wears one. Your own is in your Journal.
]]

local Players = game:GetService("Players")

local GOLD = Color3.fromHex("#E8C27A")
local INK = Color3.fromHex("#2B2A33")
local ATTRIBUTE = "Title"
local TAG_NAME = "TitleTag"
-- Seen from this near (studs), and this high over the head.
local SEEN, HIGH = 70, 2.9

local TitleTags = {}

local function refresh(player: Player)
    local character = player.Character
    local head = if character ~= nil then character:FindFirstChild("Head") else nil
    if head == nil or not head:IsA("BasePart") then
        return
    end
    local title = player:GetAttribute(ATTRIBUTE)
    local existing = head:FindFirstChild(TAG_NAME)
    if type(title) ~= "string" then
        if existing ~= nil then
            existing:Destroy()
        end
        return
    end
    local gui: Instance
    if existing ~= nil then
        gui = existing
    else
        local made = Instance.new("BillboardGui")
        made.Name = TAG_NAME
        made.Size = UDim2.fromOffset(260, 20)
        made.StudsOffsetWorldSpace = Vector3.new(0, HIGH, 0)
        made.MaxDistance = SEEN
        made.LightInfluence = 0
        local label = Instance.new("TextLabel")
        label.Name = "Text"
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 1)
        label.Font = Enum.Font.GothamBold
        label.TextSize = 14
        label.TextColor3 = GOLD
        label.TextStrokeColor3 = INK
        label.TextStrokeTransparency = 0.35
        label.Parent = made
        made.Parent = head
        gui = made
    end
    local label = gui:FindFirstChild("Text")
    if label ~= nil and label:IsA("TextLabel") then
        label.Text = title
    end
end

local function watch(player: Player)
    if player == Players.LocalPlayer then
        return
    end
    player:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
        refresh(player)
    end)
    local function onCharacter(character: Model)
        if character:WaitForChild("Head", 10) ~= nil then
            refresh(player)
        end
    end
    player.CharacterAdded:Connect(onCharacter)
    local character = player.Character
    if character ~= nil then
        task.spawn(onCharacter, character)
    end
end

function TitleTags.start()
    for _, player in Players:GetPlayers() do
        watch(player)
    end
    Players.PlayerAdded:Connect(watch)
end

return TitleTags
