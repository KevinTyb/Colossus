--!strict

--[[
    The gauntlet strike and what fights look like on this screen.

    Strike: click, F on the keyboard, R2 on a gamepad, or the Strike
    button on touch screens. The client only says "I struck"; the server picks the
    target and deals the damage.

    Every enemy gets a small health bar that shows once it's hurt, a white flash when
    hit, and a floating damage number, all read from the model's attributes.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("Config"):WaitForChild("CombatConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local ACTION = "Strike"
local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local HURT = Color3.fromHex("#C9553F")

local CombatController = {}

local strikeRemote: RemoteEvent? = nil
local lastStrike = -math.huge

local function strike()
    local now = os.clock()
    -- Matches the server's cooldown, so spamming the button sends nothing extra.
    if now - lastStrike < CombatConfig.StrikeCooldownSeconds or strikeRemote == nil then
        return
    end
    local character = Players.LocalPlayer.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if humanoid == nil or humanoid.Health <= 0 then
        return
    end
    lastStrike = now
    strikeRemote:FireServer()

    -- A quick punch: the camera nudges forward, so the strike is felt even on a miss.
    local camera = workspace.CurrentCamera
    if camera ~= nil then
        local fov = camera.FieldOfView
        local punch = TweenService:Create(camera, TweenInfo.new(0.06), { FieldOfView = fov - 3 })
        punch:Play()
        punch.Completed:Once(function()
            TweenService:Create(camera, TweenInfo.new(0.15), { FieldOfView = fov }):Play()
        end)
    end
end

local function onAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if state == Enum.UserInputState.Begin then
        strike()
    end
    return Enum.ContextActionResult.Pass
end

local function floatingNumber(adornee: BasePart, amount: number)
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.fromOffset(80, 30)
    billboard.StudsOffsetWorldSpace = Vector3.new(math.random(-10, 10) / 10, 3, 0)
    billboard.AlwaysOnTop = true
    billboard.Adornee = adornee
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.FredokaOne
    label.TextSize = 24
    label.TextColor3 = PARCHMENT
    label.TextStrokeColor3 = INK
    label.TextStrokeTransparency = 0
    label.Text = `-{amount}`
    label.Parent = billboard
    billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    TweenService:Create(
        billboard,
        TweenInfo.new(0.8),
        { StudsOffsetWorldSpace = billboard.StudsOffsetWorldSpace + Vector3.new(0, 3, 0) }
    ):Play()
    TweenService:Create(label, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
    task.delay(0.85, function()
        billboard:Destroy()
    end)
end

local function flash(model: Model)
    local highlight = Instance.new("Highlight")
    highlight.FillColor = PARCHMENT
    highlight.FillTransparency = 0.2
    highlight.OutlineTransparency = 1
    highlight.DepthMode = Enum.HighlightDepthMode.Occluded
    highlight.Parent = model
    TweenService:Create(highlight, TweenInfo.new(0.2), { FillTransparency = 1 }):Play()
    task.delay(0.25, function()
        highlight:Destroy()
    end)
end

local function setUpEnemy(instance: Instance)
    if not instance:IsA("Model") then
        return
    end
    local model = instance
    local root = model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 5)
    if root == nil or not root:IsA("BasePart") then
        return
    end
    local maxHealth = model:GetAttribute("MaxHealth")
    if type(maxHealth) ~= "number" or maxHealth <= 0 then
        return
    end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "HealthBar"
    billboard.Size = UDim2.fromOffset(70, 8)
    billboard.StudsOffsetWorldSpace = Vector3.new(0, root.Size.Y / 2 + 4, 0)
    billboard.MaxDistance = 80
    billboard.Adornee = root
    billboard.Enabled = false
    local track = Instance.new("Frame")
    track.Size = UDim2.fromScale(1, 1)
    track.BackgroundColor3 = INK
    track.BorderSizePixel = 0
    track.Parent = billboard
    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = HURT
    fill.BorderSizePixel = 0
    fill.Parent = track
    billboard.Parent = model

    local last = model:GetAttribute("Health")
    model:GetAttributeChangedSignal("Health"):Connect(function()
        local health = model:GetAttribute("Health")
        if type(health) ~= "number" then
            return
        end
        if type(last) == "number" and health < last then
            floatingNumber(root, last - health)
            flash(model)
        end
        last = health
        billboard.Enabled = health < maxHealth and health > 0
        fill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
    end)
end

function CombatController.start(remotes: Folder)
    strikeRemote = remotes:WaitForChild(Remotes.Strike) :: RemoteEvent
    -- The HUD draws its own health bar.
    pcall(function()
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
    end)

    ContextActionService:BindAction(ACTION, onAction, true, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
    ContextActionService:SetTitle(ACTION, "Strike")
    ContextActionService:SetPosition(ACTION, UDim2.new(1, -95, 1, -230))

    -- Mouse clicks strike too, unless the click was on a button or other UI.
    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
            strike()
        end
    end)

    for _, enemy in CollectionService:GetTagged("Enemy") do
        task.spawn(setUpEnemy, enemy)
    end
    CollectionService:GetInstanceAddedSignal("Enemy"):Connect(setUpEnemy)
end

return CombatController
