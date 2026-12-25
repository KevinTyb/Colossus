--!strict

--[[
    The gauntlet strike and what fights look like on this screen.

    Strike: click, F on the keyboard, R2 on a gamepad, or the Strike
    button on touch screens. The client only says "I struck"; the server picks the
    target and deals the damage.

    With the sword, quick strikes chain into a combo (left swipe, right swipe, overhead
    slash, then round again; a pause starts it over), and a strike pressed during the
    swing is kept and swings as soon as it can. Holding the strike button sinks into
    the charging stance (with no swing first); letting go releases a charged sweep
    (SwordAnimation). Once the blade has awakened (its AuraFused attribute), the release
    is a leap and an angled plunging dive instead, flown here on the client (the
    character's movement is the client's) and judged by the server where it lands.

    Every enemy gets a small health bar that shows once it's hurt, a white flash when
    hit, and a floating damage number, all read from the model's attributes.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("Config"):WaitForChild("CombatConfig"))
local Enemies = require(Shared:WaitForChild("Config"):WaitForChild("Enemies"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Strike = require(Shared:WaitForChild("Combat"):WaitForChild("Strike"))
local SwordPoses = require(Shared:WaitForChild("Combat"):WaitForChild("SwordPoses"))
local WardenFight = require(Shared:WaitForChild("Config"):WaitForChild("WardenFight"))

local Cinematic = require(script.Parent.Cinematic)
local LockOnController = require(script.Parent.LockOnController)
local PlayerControls = require(script.Parent.PlayerControls)
local PunchAnimation = require(script.Parent.PunchAnimation)
local SprintController = require(script.Parent.SprintController)
local StateController = require(script.Parent.StateController)
local ToolController = require(script.Parent.ToolController)
local SwordAnimation = require(script.Parent.SwordAnimation)

local ACTION = "Strike"
local PARCHMENT = Color3.fromHex("#F4EBD8")
local INK = Color3.fromHex("#2B2A33")
local HURT = Color3.fromHex("#C9553F")

local CombatController = {}

local strikeRemote: RemoteEvent? = nil
local chargeRemote: RemoteEvent? = nil
local lastStrike = -math.huge
-- The sword combo: the step of the last swing, when the next may start, and a press
-- kept from during the swing.
local comboStep = 0
local nextSwingAt = 0
local buffered = false
-- The strike button is down (for charging), and which press it is.
local held = false
local pressCount = 0
local charging = false
local chargeStartedAt = 0

-- Aims a strike (LockOnController): turns the character to the locked enemy, else the
-- best one within `reach`, and returns its id for the server. Movement is the client's,
-- and the turn may reach the server after the strike, so the id goes with it.
local function aimAt(character: Model, reach: number): string?
    local target = LockOnController.target(reach)
    if target == nil or target.Parent == nil then
        return nil
    end
    LockOnController.face(target)
    local id = target:GetAttribute("EnemyId")
    return if type(id) == "string" and character.Parent ~= nil then id else nil
end

-- A little past the strike's reach, for an enemy that steps in as the swing lands.
local SWING_AIM = CombatConfig.StrikeRange + 2
local CHARGE_AIM = CombatConfig.StrikeRange + CombatConfig.ChargeRangeBonus + 2

-- In a scene, or held down: no blow starts.
local function busy(): boolean
    return Cinematic.isPlaying() or PlayerControls.isHeld()
end

local function aliveCharacter(): Model?
    local character = Players.LocalPlayer.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if humanoid == nil or humanoid.Health <= 0 then
        return nil
    end
    return character
end

local strike: () -> ()

-- One swing of the sword combo, or keeps the press for when the swing ends.
local function swordSwing(character: Model)
    local now = os.clock()
    if now < nextSwingAt then
        if not buffered then
            buffered = true
            task.delay(nextSwingAt - now, function()
                if buffered and not charging then
                    buffered = false
                    strike()
                end
            end)
        end
        return
    end
    local remote = strikeRemote
    if remote == nil then
        return
    end
    local step = Strike.nextComboStep(comboStep, lastStrike, now)
    comboStep = step
    lastStrike = now
    nextSwingAt = now
        + (
            if step >= CombatConfig.ComboLength
                then CombatConfig.ComboFinisherRecoverySeconds
                else CombatConfig.StrikeCooldownSeconds
        )
    remote:FireServer(false, aimAt(character, SWING_AIM))
    SwordAnimation.swing(character, step)
end

strike = function()
    -- No striking while a cutscene or a conversation has the camera.
    if busy() or charging then
        return
    end
    local character = aliveCharacter()
    if character == nil or strikeRemote == nil then
        return
    end
    if SwordAnimation.holdsSword(character) then
        swordSwing(character)
        return
    end
    local now = os.clock()
    -- Matches the server's cooldown, so spamming the button sends nothing extra.
    if now - lastStrike < CombatConfig.StrikeCooldownSeconds then
        return
    end
    lastStrike = now
    strikeRemote:FireServer(nil, aimAt(character, SWING_AIM))

    PunchAnimation.play(character)
end

local function awakened(character: Model): boolean
    local sword = character:FindFirstChild("EngineeringGauntlet")
    return sword ~= nil and sword:GetAttribute("AuraFused") == true
end

local diving = false

-- Head clearance the dive keeps under a ceiling (from the root's centre).
local CEILING_CLEARANCE = 4

local function diveParams(character: Model): RaycastParams
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character }
    params.RespectCanCollide = true
    return params
end

-- How far the root can rise from `from` (up to `up`) before its head meets a ceiling.
local function headroom(from: Vector3, up: number, params: RaycastParams): number
    local hit = workspace:Raycast(from, Vector3.new(0, up + CEILING_CLEARANCE, 0), params)
    if hit == nil then
        return up
    end
    return math.clamp(hit.Position.Y - from.Y - CEILING_CLEARANCE, 0, up)
end

-- Where the dive lands: on the enemy in front within reach, else straight ahead, on
-- the ground (or short of a wall).
local function diveTarget(character: Model, root: BasePart, look: Vector3, charge: number): Vector3
    local reach = CombatConfig.DiveReachMin + (CombatConfig.DiveReachMax - CombatConfig.DiveReachMin) * charge
    local target = root.Position + look * reach
    local bestDistance = math.huge
    for _, model in CollectionService:GetTagged("Enemy") do
        if model:IsA("Model") and model:GetAttribute("State") ~= "Defeated" then
            local enemyRoot = model.PrimaryPart
            if enemyRoot ~= nil then
                local offset = enemyRoot.Position - root.Position
                local flat = Vector3.new(offset.X, 0, offset.Z)
                local distance = flat.Magnitude
                if
                    distance > 1
                    and distance <= CombatConfig.DiveReachMax + 4
                    and flat.Unit:Dot(look) > 0.5
                    and distance < bestDistance
                then
                    bestDistance = distance
                    target = root.Position + flat.Unit * math.max(distance - 3, 2)
                end
            end
        end
    end
    local params = diveParams(character)
    -- Short of any wall on the way.
    local flatTo = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
    local wall = workspace:Raycast(root.Position + Vector3.new(0, 1, 0), flatTo, params)
    if wall ~= nil then
        target = wall.Position - flatTo.Unit * 2.5
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local stand = (if humanoid ~= nil then humanoid.HipHeight else 2) + root.Size.Y / 2
    -- Look for the floor from under any ceiling there, never from on top of it.
    local column = Vector3.new(target.X, root.Position.Y, target.Z)
    local top = column + Vector3.new(0, headroom(column, 30, params), 0)
    local ground = workspace:Raycast(top, Vector3.new(0, -90, 0), params)
    local y = if ground ~= nil then ground.Position.Y else root.Position.Y - stand
    return Vector3.new(target.X, y + stand, target.Z)
end

-- Flies the character up and down along the dive, then tells the server it landed.
local function dive(character: Model, charge: number)
    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if root == nil or not root:IsA("BasePart") or humanoid == nil then
        return
    end
    aimAt(character, CombatConfig.DiveReachMax + 4)
    local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
    local start = root.Position
    local landing = diveTarget(character, root, look, charge)
    local rise = CombatConfig.DiveHeight * (0.7 + 0.3 * charge) + math.max(landing.Y - start.Y, 0)
    -- Never up through a ceiling: the leap tops out under it, at the start and the apex.
    local params = diveParams(character)
    local apexFlat = start:Lerp(landing, 0.3)
    rise = math.min(headroom(start, rise, params), headroom(Vector3.new(apexFlat.X, start.Y, apexFlat.Z), rise, params))
    local apex = Vector3.new(apexFlat.X, start.Y + rise, apexFlat.Z)
    local riseSeconds, fall = SwordPoses.LeapSeconds, SwordPoses.DiveSeconds
    diving = true
    humanoid.PlatformStand = true
    if chargeRemote ~= nil then
        chargeRemote:FireServer("Leap")
    end
    SwordAnimation.dive(character, charge)
    local began = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.RenderStepped:Connect(function()
        local t = os.clock() - began
        local position: Vector3
        local finished = false
        if t < riseSeconds then
            local u = t / riseSeconds
            local flat = start:Lerp(apex, u)
            -- Up fast, slowing at the top.
            local height = start.Y + (apex.Y - start.Y) * (1 - (1 - u) * (1 - u))
            position = Vector3.new(flat.X, height, flat.Z)
        else
            local u = math.clamp((t - riseSeconds) / fall, 0, 1)
            -- Down at an angle, faster and faster, like a thrown spear.
            position = apex:Lerp(landing, u * u)
            finished = u >= 1
        end
        if character.Parent == nil or humanoid.Health <= 0 then
            finished = true
        end
        root.CFrame = CFrame.lookAt(position, position + look)
        root.AssemblyLinearVelocity = Vector3.zero
        if finished then
            connection:Disconnect()
            humanoid.PlatformStand = false
            humanoid:ChangeState(Enum.HumanoidStateType.Landed)
            diving = false
            local remote = strikeRemote
            if remote ~= nil and humanoid.Health > 0 then
                remote:FireServer("Dive", root.Position)
            end
        end
    end)
end

-- Stops charging: with `release`, the charged attack goes if it charged long enough.
local function endCharge(release: boolean)
    if not charging then
        return
    end
    charging = false
    SprintController.setSpeedScale(1)
    local character = aliveCharacter()
    local now = os.clock()
    local charge = if release then Strike.chargeFraction(chargeStartedAt, now) else 0
    if charge > 0 and character ~= nil and strikeRemote ~= nil and not busy() then
        comboStep = 0
        lastStrike = now
        nextSwingAt = now + SwordPoses.LeapSeconds + SwordPoses.DiveSeconds + 0.5
        if awakened(character) then
            dive(character, charge)
            return
        end
        strikeRemote:FireServer(true, aimAt(character, CHARGE_AIM))
        SwordAnimation.release(character, charge)
        comboStep = 0
        lastStrike = now
        nextSwingAt = now + CombatConfig.ComboFinisherRecoverySeconds
        return
    end
    if chargeRemote ~= nil then
        chargeRemote:FireServer(false)
    end
    if not PlayerControls.isHeld() then
        SwordAnimation.cancelCharge(character)
    end
end

local function beginCharge()
    local character = aliveCharacter()
    if charging or character == nil or busy() or not SwordAnimation.holdsSword(character) then
        return
    end
    charging = true
    buffered = false
    chargeStartedAt = os.clock()
    if chargeRemote ~= nil then
        chargeRemote:FireServer(true)
    end
    SwordAnimation.beginCharge(character)
    SprintController.setSpeedScale(CombatConfig.ChargeWalkScale)
    -- While charging, the character keeps turning to what it will hit.
    local turning = RunService.RenderStepped:Connect(function(dt: number)
        if not charging then
            return
        end
        LockOnController.face(LockOnController.target(CHARGE_AIM + 4), dt)
    end)
    task.spawn(function()
        while charging do
            task.wait(0.1)
        end
        turning:Disconnect()
    end)
    -- A cutscene, a conversation, being held down or falling cancels the charge.
    task.spawn(function()
        while charging do
            if busy() or aliveCharacter() ~= character then
                endCharge(false)
                return
            end
            task.wait(0.1)
        end
    end)
end

-- A sword press waiting to see whether it's a click (swing on release) or a hold (charge).
local pendingPress = false

local press: () -> ()

-- With the pick out, a strike draws the weapon first, then goes ahead: a swing if the
-- button was already let go, else the press carries on (and may become a charge).
local function drawThenPress()
    held = true
    task.spawn(function()
        ToolController.drawWeapon()
        if held then
            press()
        else
            strike()
        end
    end)
end

press = function()
    if diving then
        return
    end
    if ToolController.held() == "Pick" then
        drawThenPress()
        return
    end
    held = true
    pressCount += 1
    local thisPress = pressCount
    local character = aliveCharacter()
    if character == nil or not SwordAnimation.holdsSword(character) then
        -- Bare hands and the gauntlet punch straight away.
        strike()
        return
    end
    pendingPress = true
    task.delay(CombatConfig.ChargeHoldSeconds, function()
        if held and pressCount == thisPress and pendingPress then
            pendingPress = false
            beginCharge()
        end
    end)
end

local function letGo()
    held = false
    if pendingPress then
        -- A click: one swing of the combo.
        pendingPress = false
        strike()
        return
    end
    endCharge(true)
end

local function onAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if state == Enum.UserInputState.Begin then
        press()
    elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
        letGo()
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
    -- A boss has its bar at the bottom of the screen instead (BossController).
    if model:GetAttribute("Boss") == true then
        billboard.Enabled = false
    end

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
            -- The Warden's model is an unseen block: WardenActor shows his hits.
            if model:GetAttribute("BossId") ~= WardenFight.Id then
                flash(model)
            end
        end
        last = health
        track.Visible = health < maxHealth and health > 0
        fill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
    end)
end

function CombatController.start(remotes: Folder)
    strikeRemote = remotes:WaitForChild(Remotes.Strike) :: RemoteEvent
    chargeRemote = remotes:WaitForChild(Remotes.Charge) :: RemoteEvent
    -- The HUD draws its own health bar.
    pcall(function()
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
    end)

    -- Other players' punches, swings and charges play here too.
    local struck = remotes:WaitForChild(Remotes.PlayerStruck) :: RemoteEvent
    struck.OnClientEvent:Connect(function(player: any, step: any, charge: any, kind: any)
        if typeof(player) ~= "Instance" or not player:IsA("Player") or player == Players.LocalPlayer then
            return
        end
        -- A dive's landing: its animation started with the leap.
        if kind == "Dive" then
            return
        end
        local character = player.Character
        if SwordAnimation.holdsSword(character) then
            if type(charge) == "number" and charge > 0 then
                SwordAnimation.release(character, charge)
            else
                SwordAnimation.swing(character, if type(step) == "number" then step else 1)
            end
        else
            PunchAnimation.play(character)
        end
    end)
    local chargingRemote = remotes:WaitForChild(Remotes.PlayerCharging) :: RemoteEvent
    chargingRemote.OnClientEvent:Connect(function(player: any, isCharging: any)
        if typeof(player) ~= "Instance" or not player:IsA("Player") or player == Players.LocalPlayer then
            return
        end
        if isCharging == "Leap" then
            SwordAnimation.dive(player.Character, 1)
        elseif isCharging == true then
            SwordAnimation.beginCharge(player.Character)
        else
            SwordAnimation.cancelCharge(player.Character)
        end
    end)

    ContextActionService:BindAction(ACTION, onAction, true, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
    ContextActionService:SetTitle(ACTION, "Strike")
    ContextActionService:SetPosition(ACTION, UDim2.new(1, -95, 1, -230))

    -- Mouse clicks strike too, unless the click was on a button or other UI.
    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
            press()
        end
    end)
    UserInputService.InputEnded:Connect(function(input: InputObject)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            letGo()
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
