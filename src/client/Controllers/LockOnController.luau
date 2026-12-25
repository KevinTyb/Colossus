--!strict

--[[
    Lock-on targeting.

    Hard lock: middle mouse, Z, the right stick click (R3) or the Lock button on touch
    screens picks the enemy nearest the middle of the view (within LockOn.Range) and
    keeps the camera and the character turned towards it. Press again to let go. The
    lock lets go by itself when the target is defeated (it jumps to another enemy close
    by, if any), runs too far away or a cutscene starts.

    Soft lock: with no hard lock, strikes still aim at the best enemy in reach, and a
    charging character keeps turning to face it, so a charged attack lands on what it
    was charged at.

    The chosen enemy's id goes with each strike, so the server can trust the aim
    instead of a facing that may not have reached it yet. It still checks the reach.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Cinematic = require(script.Parent.Cinematic)

local ACTION = "ColossusLockOn"
local RETICLE_COLOUR = Color3.fromHex("#FF4A2E")

local LockOn = {
    -- How far away an enemy can be locked onto, and how far it may get before the lock breaks.
    Range = 45,
    BreakRange = 65,
    -- When a locked enemy falls, the lock jumps to another one this close.
    RetargetRange = 25,
    -- Height difference beyond which an enemy can't be locked (another floor).
    MaxHeight = 14,
    -- How quickly the character and camera turn to the target (per second, 0..).
    TurnRate = 14,
    CameraTurnRate = 8,
}

local LockOnController = {}

local locked: Model? = nil
local reticle: BillboardGui? = nil
local savedAutoRotate: boolean? = nil

local function characterRoot(): (Model?, BasePart?, Humanoid?)
    local character = Players.LocalPlayer.Character
    if character == nil then
        return nil, nil, nil
    end
    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
        return nil, nil, nil
    end
    return character, root, humanoid
end

local function alive(model: Model?): boolean
    return model ~= nil
        and model.Parent ~= nil
        and model.PrimaryPart ~= nil
        and model:GetAttribute("State") ~= "Defeated"
        -- The Warden, while he can't be seen.
        and model:GetAttribute("Gone") ~= true
end

-- What to look at on a target: its root, or the part this screen moves smoothly for a
-- boss whose root is moved in steps by the server (WardenActor's Aim).
local function aimPart(model: Model): BasePart?
    local aim = model:FindFirstChild("Aim")
    return if aim ~= nil and aim:IsA("BasePart") then aim else model.PrimaryPart
end

-- Distance from the player to the enemy's edge (big enemies reach past their root).
local function edgeDistance(root: BasePart, enemyRoot: BasePart): number
    local offset = enemyRoot.Position - root.Position
    local flat = Vector3.new(offset.X, 0, offset.Z)
    local reach = math.max(enemyRoot.Size.X, enemyRoot.Size.Z) * 0.8
    return math.max(0, flat.Magnitude - reach)
end

--[[
    The best enemy within `range`: near, and near the way `look` points. `exclude`
    skips one model (the one just defeated).
]]
local function best(root: BasePart, look: Vector3, range: number, exclude: Model?): Model?
    local flatLook = Vector3.new(look.X, 0, look.Z)
    flatLook = if flatLook.Magnitude > 0.01 then flatLook.Unit else Vector3.zAxis
    local chosen: Model? = nil
    local bestScore = math.huge
    for _, instance in CollectionService:GetTagged("Enemy") do
        if instance:IsA("Model") and instance ~= exclude and alive(instance) then
            local enemyRoot = instance.PrimaryPart :: BasePart
            local offset = enemyRoot.Position - root.Position
            local flat = Vector3.new(offset.X, 0, offset.Z)
            local distance = edgeDistance(root, enemyRoot)
            if distance <= range and math.abs(offset.Y) < LockOn.MaxHeight then
                local facing = if flat.Magnitude > 0.01 then flatLook:Dot(flat.Unit) else 1
                -- Straight ahead counts as half the distance; behind counts as double.
                local score = distance * (1.5 - facing * 0.5) + (1 - facing) * 4
                if score < bestScore then
                    bestScore = score
                    chosen = instance
                end
            end
        end
    end
    return chosen
end

local function showReticle(target: Model?)
    if reticle ~= nil then
        reticle:Destroy()
        reticle = nil
    end
    if target == nil or target.PrimaryPart == nil then
        return
    end
    local gui = Instance.new("BillboardGui")
    gui.Name = "LockOnReticle"
    gui.AlwaysOnTop = true
    gui.LightInfluence = 0
    gui.Size = UDim2.fromOffset(30, 30)
    gui.Adornee = aimPart(target) :: BasePart
    local diamond = Instance.new("Frame")
    diamond.AnchorPoint = Vector2.new(0.5, 0.5)
    diamond.Position = UDim2.fromScale(0.5, 0.5)
    diamond.Size = UDim2.fromOffset(16, 16)
    diamond.Rotation = 45
    diamond.BackgroundTransparency = 1
    diamond.Parent = gui
    local stroke = Instance.new("UIStroke")
    stroke.Color = RETICLE_COLOUR
    stroke.Thickness = 2.5
    stroke.Parent = diamond
    local dot = Instance.new("Frame")
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.Position = UDim2.fromScale(0.5, 0.5)
    dot.Size = UDim2.fromOffset(5, 5)
    dot.BackgroundColor3 = RETICLE_COLOUR
    dot.BorderSizePixel = 0
    dot.Parent = diamond
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    reticle = gui
end

local function setLocked(target: Model?)
    locked = target
    showReticle(target)
    local _, _, humanoid = characterRoot()
    if target ~= nil then
        if humanoid ~= nil and savedAutoRotate == nil then
            savedAutoRotate = humanoid.AutoRotate
            humanoid.AutoRotate = false
        end
    elseif savedAutoRotate ~= nil then
        if humanoid ~= nil then
            humanoid.AutoRotate = savedAutoRotate
        end
        savedAutoRotate = nil
    end
end

-- Locks onto the enemy nearest the middle of the view, or lets go of the lock.
function LockOnController.toggle()
    if locked ~= nil then
        setLocked(nil)
        return
    end
    local _, root = characterRoot()
    local camera = workspace.CurrentCamera
    if root == nil or camera == nil or Cinematic.isPlaying() then
        return
    end
    setLocked(best(root, camera.CFrame.LookVector, LockOn.Range))
end

function LockOnController.isLocked(): boolean
    return locked ~= nil
end

--[[
    The enemy a strike should aim at: the locked one, else the best one within `reach`
    of where the character faces. nil if none.
]]
function LockOnController.target(reach: number): Model?
    if alive(locked) then
        return locked
    end
    local _, root = characterRoot()
    if root == nil then
        return nil
    end
    return best(root, root.CFrame.LookVector, reach)
end

-- The target's id, as the server knows it, to send with a strike.
function LockOnController.targetId(reach: number): string?
    local target = LockOnController.target(reach)
    local id = if target ~= nil then target:GetAttribute("EnemyId") else nil
    return if type(id) == "string" then id else nil
end

-- Turns the character to face `target` (or snaps, with `instant`), keeping its position.
function LockOnController.face(target: Model?, dt: number?)
    local _, root, humanoid = characterRoot()
    if root == nil or humanoid == nil or humanoid.PlatformStand or target == nil or target.PrimaryPart == nil then
        return
    end
    local aim = (aimPart(target) or target.PrimaryPart).Position
    local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
    if flat.Magnitude < 0.1 then
        return
    end
    local goal = CFrame.lookAt(root.Position, root.Position + flat)
    if dt == nil then
        root.CFrame = goal
    else
        local alpha = 1 - math.exp(-LockOn.TurnRate * dt)
        root.CFrame = root.CFrame:Lerp(goal, alpha)
    end
end

local function step(dt: number)
    local target = locked
    if target == nil then
        return
    end
    local _, root = characterRoot()
    if root == nil or Cinematic.isPlaying() then
        setLocked(nil)
        return
    end
    if not alive(target) then
        -- The target fell: move on to another close by, if there is one.
        setLocked(best(root, root.CFrame.LookVector, LockOn.RetargetRange, target))
        return
    end
    local enemyRoot = aimPart(target) :: BasePart
    if edgeDistance(root, enemyRoot) > LockOn.BreakRange then
        setLocked(nil)
        return
    end
    LockOnController.face(target, dt)

    -- Swing the camera round behind the player, towards the target, keeping its distance.
    local camera = workspace.CurrentCamera
    if camera == nil or camera.CameraType ~= Enum.CameraType.Custom then
        return
    end
    local focus = root.Position + Vector3.new(0, 2, 0)
    local distance = (camera.CFrame.Position - focus).Magnitude
    local toward = enemyRoot.Position - focus
    local flat = Vector3.new(toward.X, 0, toward.Z)
    if flat.Magnitude < 1 then
        return
    end
    -- Looking a little down at the target, from behind the player.
    local direction = Vector3.new(flat.X, toward.Y * 0.4 - flat.Magnitude * 0.3, flat.Z).Unit
    local eye = focus - direction * distance
    local goal = CFrame.lookAt(eye, focus + direction * 4)
    local alpha = 1 - math.exp(-LockOn.CameraTurnRate * dt)
    camera.CFrame = camera.CFrame:Lerp(goal, alpha)
end

local function onAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if state == Enum.UserInputState.Begin then
        LockOnController.toggle()
    end
    return Enum.ContextActionResult.Pass
end

function LockOnController.start()
    ContextActionService:BindAction(ACTION, onAction, true, Enum.KeyCode.Z, Enum.KeyCode.ButtonR3)
    ContextActionService:SetTitle(ACTION, "Lock")
    ContextActionService:SetPosition(ACTION, UDim2.new(1, -165, 1, -250))
    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if not processed and input.UserInputType == Enum.UserInputType.MouseButton3 then
            LockOnController.toggle()
        end
    end)
    -- After the default camera has moved, so the turn towards the target sticks.
    RunService:BindToRenderStep("ColossusLockOn", Enum.RenderPriority.Camera.Value + 1, step)
    Players.LocalPlayer.CharacterAdded:Connect(function()
        savedAutoRotate = nil
        setLocked(nil)
    end)
end

return LockOnController
