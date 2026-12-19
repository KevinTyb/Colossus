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
local Enemies = require(Shared:WaitForChild("Config"):WaitForChild("Enemies"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Cinematic = require(script.Parent.Cinematic)
local PunchAnimation = require(script.Parent.PunchAnimation)
local StateController = require(script.Parent.StateController)

local ACTION = "Strike"
local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local HURT = Color3.fromHex("#C9553F")

local CombatController = {}

local strikeRemote: RemoteEvent? = nil
local lastStrike = -math.huge

-- Soft lock-on: turn the character to the closest enemy in reach before punching, so a
-- punch thrown while running past or standing side-on still lands. Movement is the
-- client's, so this turn reaches the server before the strike does.
local function faceNearestEnemy(character: Model)
    local root = character:FindFirstChild("HumanoidRootPart")
    if root == nil or not root:IsA("BasePart") then
        return
    end
    local best: Vector3? = nil
    local bestDistance = math.huge
    for _, model in CollectionService:GetTagged("Enemy") do
        if model:IsA("Model") and model:GetAttribute("State") ~= "Defeated" then
            local enemyRoot = model.PrimaryPart
            if enemyRoot ~= nil then
                local offset = enemyRoot.Position - root.Position
                local flat = Vector3.new(offset.X, 0, offset.Z)
                local reach = math.max(enemyRoot.Size.X, enemyRoot.Size.Z) * 0.8
                local distance = flat.Magnitude - reach
                if distance <= CombatConfig.StrikeRange and math.abs(offset.Y) < 12 and distance < bestDistance then
                    best = enemyRoot.Position
                    bestDistance = distance
                end
            end
        end
    end
    if best ~= nil then
        local look = Vector3.new(best.X, root.Position.Y, best.Z)
        if (look - root.Position).Magnitude > 0.1 then
            root.CFrame = CFrame.lookAt(root.Position, look)
        end
    end
end

local function strike()
    -- No punching while a cutscene or a conversation has the camera.
    if Cinematic.isPlaying() then
        return
    end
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
    faceNearestEnemy(character :: Model)
    strikeRemote:FireServer()

    PunchAnimation.play(character)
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

type Nameplate = { label: TextLabel, level: number, name: string }

local THREAT_COLORS: { [string]: Color3 } = {
    Easy = Color3.fromHex("#8CCB5E"),
    Even = PARCHMENT,
    Hard = Color3.fromHex("#FF6B57"),
}

local nameplates: { [Model]: Nameplate } = {}

local function playerLevel(): number
    local state = StateController.get()
    return if state ~= nil then Progression.levelForXp(state.xp) else 1
end

local function paintNameplate(plate: Nameplate)
    local threat = Enemies.threat(plate.level, playerLevel())
    plate.label.Text = `Lv {plate.level}  {plate.name}`
    plate.label.TextColor3 = THREAT_COLORS[threat]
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

    -- Nameplate: level and name, coloured by how hard the fight is for this player,
    -- with the health bar underneath once the enemy is hurt.
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "Nameplate"
    billboard.Size = UDim2.fromOffset(150, 34)
    -- Just above the top of the body, and drawn over it, so big enemies never hide it.
    local top = model:GetAttribute("TopOffset")
    local above = if type(top) == "number" then math.max(top, root.Size.Y / 2) else root.Size.Y / 2 + 4
    billboard.StudsOffsetWorldSpace = Vector3.new(0, above + 1.2, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 70
    billboard.Adornee = root
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Name = "Name"
    nameLabel.BackgroundTransparency = 1
    nameLabel.Size = UDim2.new(1, 0, 0, 20)
    nameLabel.Font = Enum.Font.FredokaOne
    nameLabel.TextSize = 16
    nameLabel.TextStrokeColor3 = INK
    nameLabel.TextStrokeTransparency = 0.2
    nameLabel.Parent = billboard
    local track = Instance.new("Frame")
    track.AnchorPoint = Vector2.new(0.5, 0)
    track.Position = UDim2.new(0.5, 0, 0, 24)
    track.Size = UDim2.fromOffset(70, 8)
    track.BackgroundColor3 = INK
    track.BorderSizePixel = 0
    track.Visible = false
    track.Parent = billboard
    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = HURT
    fill.BorderSizePixel = 0
    fill.Parent = track
    billboard.Parent = model

    local level = model:GetAttribute("Level")
    local displayName = model:GetAttribute("DisplayName")
    local plate: Nameplate = {
        label = nameLabel,
        level = if type(level) == "number" then level else 1,
        name = if type(displayName) == "string" then displayName else model.Name,
    }
    nameplates[model] = plate
    paintNameplate(plate)
    model:GetAttributeChangedSignal("State"):Connect(function()
        if model:GetAttribute("State") == "Defeated" then
            billboard.Enabled = false
        end
    end)
    model.Destroying:Connect(function()
        nameplates[model] = nil
    end)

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
        track.Visible = health < maxHealth and health > 0
        fill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
    end)
end

function CombatController.start(remotes: Folder)
    strikeRemote = remotes:WaitForChild(Remotes.Strike) :: RemoteEvent
    -- The HUD draws its own health bar.
    pcall(function()
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
    end)

    -- Other players' punches play here too.
    local struck = remotes:WaitForChild(Remotes.PlayerStruck) :: RemoteEvent
    struck.OnClientEvent:Connect(function(player: any)
        if typeof(player) == "Instance" and player:IsA("Player") and player ~= Players.LocalPlayer then
            PunchAnimation.play(player.Character)
        end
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

    -- Levelling up recolours every nameplate.
    local shownLevel = 0
    StateController.subscribe(function(state)
        local level = Progression.levelForXp(state.xp)
        if level ~= shownLevel then
            shownLevel = level
            for _, plate in nameplates do
                paintNameplate(plate)
            end
        end
    end)

    for _, enemy in CollectionService:GetTagged("Enemy") do
        task.spawn(setUpEnemy, enemy)
    end
    CollectionService:GetInstanceAddedSignal("Enemy"):Connect(setUpEnemy)
end

return CombatController
