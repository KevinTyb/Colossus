--!strict

--[[
    The mining swing. While the server sees a player holding a Mine prompt (their
    character has a MiningAt attribute, the node's position) and the pick is in their
    hand, the right arm swings it overhead and down onto the rock again and again, the
    body leaning into each blow (ToolConfig.Swing). Each blow strikes sparks and rock
    chips off the node with a clink. Runs for every player this client sees.

    Swapping between the weapon and the pick plays a short reach behind the back: over
    the right shoulder for the sword's hilt, down to the right hip for the pick's
    handle (ToolConfig.Reach).

    Like the punch and the sword, the pose adds to each joint's Transform after the
    Animator has written it (Stepped), so it layers over walking and idling.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local ToolConfig = require(Shared:WaitForChild("Config"):WaitForChild("ToolConfig"))

local SoundPlayer = require(script.Parent.SoundPlayer)

local PICK_NAME = "RestorersPick"
local SPARK = Color3.fromHex("#FFD27A")
local CHIP = Color3.fromHex("#8A8378")

local PickAnimation = {}

type Joint = any
type Swinger = {
    shoulder: Joint?,
    elbow: Joint?,
    waist: Joint?,
    started: number,
    lastSwing: number,
    -- Eases the pose in and out so starting and stopping don't snap.
    weight: number,
}

local swingers: { [Model]: Swinger } = {}
-- Characters reaching for a tool: when it started and where to.
local reaches: { [Model]: { started: number, toShoulder: boolean } } = {}
local lastHeld: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
local applied: { [Joint]: { set: CFrame, extra: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

local function findJoint(character: Model, name: string): Joint?
    local found = character:FindFirstChild(name, true)
    if found ~= nil and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
        return found
    end
    return nil
end

-- What the Animator wrote this frame, without what this module added last frame.
local function base(joint: Joint): CFrame
    local current: CFrame = joint.Transform
    local last = applied[joint]
    if last ~= nil and current:FuzzyEq(last.set, 1e-4) then
        return current * last.extra:Inverse()
    end
    return current
end

local function add(joint: Joint?, extra: CFrame)
    if joint == nil then
        return
    end
    local set = base(joint) * extra
    joint.Transform = set
    applied[joint] = { set = set, extra = extra }
end

type Joints = { shoulder: Joint?, elbow: Joint?, waist: Joint? }

local function pose(joints: Joints, arm: number, out: number, elbow: number, lean: number)
    add(joints.shoulder, CFrame.Angles(0, 0, math.rad(out)) * CFrame.Angles(math.rad(arm), 0, 0))
    add(joints.elbow, CFrame.Angles(math.rad(elbow), 0, 0))
    add(joints.waist, CFrame.Angles(math.rad(-lean), 0, 0))
end

local function jointsOf(character: Model): Joints
    return {
        shoulder = findJoint(character, "RightShoulder"),
        elbow = findJoint(character, "RightElbow"),
        waist = findJoint(character, "Waist"),
    }
end

local function pickInHand(character: Model): boolean
    local pick = character:FindFirstChild(PICK_NAME)
    return pick ~= nil and pick:GetAttribute("Holstered") == false
end

-- Sparks and a few rock chips flying off the node, and a clink.
local function impact(character: Model, at: Vector3)
    local root = character:FindFirstChild("HumanoidRootPart")
    if root == nil or not root:IsA("BasePart") then
        return
    end
    -- The face of the rock nearest the miner.
    local toward = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
    local hit = at
        + (if toward.Magnitude > 0.1 then toward.Unit * math.min(toward.Magnitude * 0.5, 2.5) else Vector3.zero)
    SoundPlayer.play(Sfx.pickHit, hit)

    local anchor = Instance.new("Part")
    anchor.Name = "PickSparks"
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanQuery = false
    anchor.CanTouch = false
    anchor.Transparency = 1
    anchor.Size = Vector3.one * 0.2
    anchor.CFrame = CFrame.new(hit)
    anchor.Parent = workspace
    local sparks = Instance.new("ParticleEmitter")
    sparks.Color = ColorSequence.new(SPARK)
    sparks.LightEmission = 1
    sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 0) })
    sparks.Lifetime = NumberRange.new(0.15, 0.35)
    sparks.Speed = NumberRange.new(8, 16)
    sparks.SpreadAngle = Vector2.new(70, 70)
    sparks.Acceleration = Vector3.new(0, -40, 0)
    sparks.Enabled = false
    sparks.Parent = anchor
    sparks:Emit(10)
    Debris:AddItem(anchor, 0.6)

    for _ = 1, 3 do
        local chip = Instance.new("Part")
        chip.Name = "RockChip"
        chip.Size = Vector3.one * (0.15 + math.random() * 0.15)
        chip.Color = CHIP
        chip.Material = Enum.Material.Slate
        chip.Anchored = true
        chip.CanCollide = false
        chip.CanQuery = false
        chip.CanTouch = false
        chip.CFrame = CFrame.new(hit) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
        chip.Parent = workspace
        local fly = Vector3.new(math.random() - 0.5, 0.6 + math.random() * 0.6, math.random() - 0.5) * 2.4
        local tween = TweenService:Create(chip, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            CFrame = CFrame.new(hit + fly) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
            Transparency = 1,
        })
        tween:Play()
        Debris:AddItem(chip, 0.4)
    end
end

local function step(dt: number)
    local now = os.clock()
    for _, player in Players:GetPlayers() do
        local character = player.Character
        if character == nil then
            continue
        end
        -- A swap (the HeldTool attribute changed): reach behind the back for it.
        local held = ToolConfig.held(character:GetAttribute(ToolConfig.Attribute))
        local before = lastHeld[character]
        lastHeld[character] = held
        if before ~= nil and before ~= held then
            -- The sword's hilt is over the right shoulder; the pick's handle at the right hip.
            local sword = character:FindFirstChild("EngineeringGauntlet")
            local hasSword = sword ~= nil and sword:GetAttribute("Style") == "Sword"
            reaches[character] = { started = now, toShoulder = held == "Weapon" and hasSword }
        end
        if swingers[character] == nil then
            local at = character:GetAttribute(ToolConfig.MiningAttribute)
            if typeof(at) == "Vector3" and pickInHand(character) then
                local joints = jointsOf(character)
                swingers[character] = {
                    shoulder = joints.shoulder,
                    elbow = joints.elbow,
                    waist = joints.waist,
                    started = now,
                    lastSwing = -1,
                    weight = 0,
                }
            end
        end
    end

    local length = ToolConfig.swingSeconds()
    local posed: { [Model]: boolean } = {}
    for character, swinger in swingers do
        local at = character:GetAttribute(ToolConfig.MiningAttribute)
        local active = character.Parent ~= nil and typeof(at) == "Vector3" and pickInHand(character)
        swinger.weight = math.clamp(swinger.weight + (if active then dt else -dt) * 6, 0, 1)
        if not active and swinger.weight <= 0 then
            swingers[character] = nil
            if reaches[character] == nil then
                pose(swinger, 0, 0, 0, 0)
            end
            continue
        end
        local elapsed = now - swinger.started
        local swing = math.floor(elapsed / length)
        local t = elapsed - swing * length
        local arm, elbow, lean = ToolConfig.sampleSwing(t)
        local w = swinger.weight
        arm, elbow, lean = arm * w, elbow * w, lean * w
        local out = 0
        -- A reach under way takes over the arm for its moment.
        local reach = reaches[character]
        if reach ~= nil then
            local rArm, rOut, rElbow, weight = ToolConfig.sampleReach(now - reach.started, reach.toShoulder)
            arm += (rArm - arm) * weight
            out = rOut * weight
            elbow += (rElbow - elbow) * weight
        end
        pose(swinger, arm, out, elbow, lean)
        posed[character] = true
        if active and swing > swinger.lastSwing and t >= ToolConfig.SwingImpactAt then
            swinger.lastSwing = swing
            impact(character, at :: Vector3)
        end
    end
    for character, reach in reaches do
        local t = now - reach.started
        local finished = t >= ToolConfig.reachSeconds() or character.Parent == nil
        if posed[character] then
            if finished then
                reaches[character] = nil
            end
            continue
        end
        local joints = jointsOf(character)
        if finished then
            reaches[character] = nil
            pose(joints, 0, 0, 0, 0)
            continue
        end
        local arm, out, elbow, weight = ToolConfig.sampleReach(t, reach.toShoulder)
        pose(joints, arm * weight, out * weight, elbow * weight, 0)
    end
end

function PickAnimation.start()
    RunService.Stepped:Connect(function(_time: number, dt: number)
        step(dt)
    end)
end

return PickAnimation
