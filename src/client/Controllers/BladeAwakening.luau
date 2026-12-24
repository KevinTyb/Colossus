--!strict

--[[
    The blade awakening: the cutscene the first time a player holds the Restorer's
    Blade at the top level. Fighting stops (it waits until no enemy is near), the player
    raises the sword, the camera closes in on it, the red aura surges, and a dark spiral
    seeps in and fuses with it. Then the flag SeenBladeAwakening is saved, which keeps the
    fused aura and opens new words from the Tinker and the Groundskeeper.

    A player who skips still gets the flag: the moment is seen, the aura stays fused.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local SwordConfig = require(Shared:WaitForChild("Config"):WaitForChild("SwordConfig"))
local SwordPoses = require(Shared:WaitForChild("Combat"):WaitForChild("SwordPoses"))

local Cinematic = require(script.Parent.Cinematic)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)
local SwordAnimation = require(script.Parent.SwordAnimation)
local SwordAuraController = require(script.Parent.SwordAuraController)
local ToolController = require(script.Parent.ToolController)

local FLAG = "SeenBladeAwakening"
-- No enemy may be closer than this when it starts, so nothing hits you while it plays.
local CLEAR_RADIUS = 70

local BladeAwakening = {}

local markSeen: RemoteEvent? = nil
local done = false
local playing = false

local function enemyNear(position: Vector3): boolean
    for _, model in CollectionService:GetTagged("Enemy") do
        if model:IsA("Model") and model:GetAttribute("State") ~= "Defeated" then
            local root = model.PrimaryPart
            if root ~= nil and (root.Position - position).Magnitude < CLEAR_RADIUS then
                return true
            end
        end
    end
    return false
end

local function bladeCentre(character: Model): Vector3?
    local sword = character:FindFirstChild("EngineeringGauntlet")
    local blade = if sword ~= nil then sword:FindFirstChild("Blade") else nil
    if blade ~= nil and blade:IsA("BasePart") then
        return blade.Position
    end
    return nil
end

local function flash(gui: ScreenGui)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundColor3 = Color3.fromHex(SwordConfig.AuraColorHex)
    frame.BackgroundTransparency = 0.15
    frame.BorderSizePixel = 0
    frame.ZIndex = 5
    frame.Parent = gui
    TweenService:Create(frame, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
end

local function fadeIn(sword: Instance)
    local parts: { BasePart } = {}
    for _, descendant in sword:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.LocalTransparencyModifier = 1
            table.insert(parts, descendant)
        end
    end
    local started = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.RenderStepped:Connect(function()
        local alpha = math.clamp((os.clock() - started) / 1.1, 0, 1)
        for _, part in parts do
            part.LocalTransparencyModifier = 1 - alpha
        end
        if alpha >= 1 then
            connection:Disconnect()
        end
    end)
end

-- Eases a value from `from` to `to` over `seconds`, calling `set` each frame.
local function ramp(seconds: number, from: number, to: number, set: (number) -> ())
    local started = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.RenderStepped:Connect(function()
        local alpha = math.clamp((os.clock() - started) / seconds, 0, 1)
        set(from + (to - from) * (0.5 - math.cos(alpha * math.pi) * 0.5))
        if alpha >= 1 then
            connection:Disconnect()
        end
    end)
end

local function play(character: Model, root: BasePart)
    -- The blade has to be in the hand, not on the back.
    ToolController.drawWeapon()
    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    playing = true
    local saved = false
    local function save()
        if saved then
            return
        end
        saved = true
        done = true
        local remote = markSeen
        if remote ~= nil then
            remote:FireServer(FLAG)
        end
    end
    -- The awakened sword arrives from the server: fade it in rather than pop.
    local swapWatch = character.ChildAdded:Connect(function(child: Instance)
        if child.Name == "EngineeringGauntlet" then
            task.defer(fadeIn, child)
        end
    end)
    SwordAnimation.perform(character, SwordPoses.Behold)
    SwordAuraController.setFuse(0)

    -- In front of the player, looking back at the raised blade, slowly closing in.
    local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
    local right = Vector3.new(-look.Z, 0, look.X)
    shot:follow(function(elapsed: number): CFrame
        local centre = bladeCentre(character) or (root.Position + Vector3.new(0, 2, 0))
        local distance = math.max(9 - elapsed * 0.38, 4)
        local eye = centre + look * distance + right * (1.2 + math.sin(elapsed * 0.3) * 0.6) + Vector3.new(0, 0.6, 0)
        return CFrame.lookAt(eye, centre)
    end)

    shot:caption("Something stirs in the blade.")
    if shot:wait(3) then
        ramp(3, 0, 1, SwordAuraController.setSurge)
        SoundPlayer.play(Sfx.swordChargeReady, root, 1.2, 0.8)
        shot:caption("The light inside it pulses, harder, and harder...")
    end
    if shot:wait(3.5) then
        ramp(4, 0, 1, function(value: number)
            SwordAuraController.setFuse(value)
        end)
        SoundPlayer.play(Sfx.swordCharged, root, 1, 0.6)
        shot:caption("A darkness seeps into it: the same dark that stilled the giants.")
    end
    if shot:wait(4.5) then
        shot:caption("The blade does not break. It drinks the darkness in.")
        flash(shot.gui)
        SoundPlayer.play(Sfx.levelUp, root, 1, 0.75)
        -- Saved now, so the server swaps in the awakened sword under the flash; it fades in.
        save()
    end
    if shot:wait(3.5) then
        ramp(1.5, 1, 0, SwordAuraController.setSurge)
        shot:caption("The Restorer's Blade has awakened. Someone in the valley will want to see this.")
    end
    shot:wait(3)

    -- Seen, even if skipped: saved, and the aura stays fused.
    save()
    swapWatch:Disconnect()
    SwordAuraController.setSurge(0)
    SwordAuraController.setFuse(1)
    SwordAnimation.stop(character)
    shot:caption(nil)
    shot:finish()
    -- Hand back to the saved flag once the server has it.
    task.delay(3, function()
        SwordAuraController.setFuse(nil)
    end)
    playing = false
end

local function check()
    -- For testing: set the Workspace attribute ReplayBladeAwakening (true) to see it again.
    local replay = workspace:GetAttribute("ReplayBladeAwakening") == true
    if (done and not replay) or playing or Cinematic.isPlaying() then
        return
    end
    local state = StateController.get()
    if state == nil then
        return
    end
    if state.flags["SeenBladeAwakening" :: PlayerFlags.FlagId] == true and not replay then
        done = true
        return
    end
    if Progression.levelForXp(state.xp) < Levels.MaxLevel then
        return
    end
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if
        character == nil
        or root == nil
        or not root:IsA("BasePart")
        or humanoid == nil
        or humanoid.Health <= 0
        or not SwordAnimation.holdsSword(character)
        or enemyNear(root.Position)
    then
        return
    end
    if replay then
        workspace:SetAttribute("ReplayBladeAwakening", false)
    end
    task.spawn(play, character, root)
end

-- Plays it again from the Restorer's Lodge, for a player who has seen it. Changes nothing.
function BladeAwakening.replay()
    if playing or Cinematic.isPlaying() then
        return
    end
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if character ~= nil and root ~= nil and root:IsA("BasePart") then
        task.spawn(play, character, root)
    end
end

function BladeAwakening.start(remotes: Folder)
    markSeen = remotes:WaitForChild(Remotes.MarkSeen) :: RemoteEvent
    -- Checked now and then, so it waits for a quiet moment (no fight, no other cutscene).
    task.spawn(function()
        while true do
            task.wait(2)
            check()
        end
    end)
end

return BladeAwakening
