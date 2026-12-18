--!strict

--[[
    The gauntlet punch, done in code so no animation upload is needed: the right arm
    winds back, snaps forward, holds a moment and recovers, with a twist of the upper
    body, then a small burst at the fist and a whoosh. Works on R15 and R6 characters.

    The pose is layered on top of the walk and idle animations by adding to each
    joint's Transform after the Animator has written it (in Stepped), so punching
    while running still looks right. Characters may use Motor6D joints or the newer
    AnimationConstraint joints; both have a Transform, so both work.
    Each client plays it for every player it sees.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Sfx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

local PunchAnimation = {}

-- Seconds and degrees: wind back, thrust, hold, recover.
local KEYS = {
    { t = 0, arm = 0, twist = 0 },
    { t = 0.05, arm = -25, twist = 8 },
    { t = 0.11, arm = 95, twist = -18 },
    { t = 0.17, arm = 95, twist = -18 },
    { t = 0.32, arm = 0, twist = 0 },
}
local DURATION = KEYS[#KEYS].t
local BURST_COLOR = Color3.fromHex("#F4EBD8")

-- A character joint: a Motor6D or an AnimationConstraint, both of which have Transform.
type Joint = any
type Joints = { shoulder: Joint?, waist: Joint?, r15: boolean }

local playing: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function findJoint(character: Model, names: { string }): Joint?
    for _, name in names do
        local found = character:FindFirstChild(name, true)
        if found ~= nil and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
            return found
        end
    end
    return nil
end

local function findJoints(character: Model): Joints
    local r15 = character:FindFirstChild("RightUpperArm") ~= nil
    return {
        shoulder = findJoint(character, if r15 then { "RightShoulder" } else { "Right Shoulder" }),
        waist = if r15 then findJoint(character, { "Waist" }) else nil,
        r15 = r15,
    }
end

local function sample(t: number): (number, number)
    for i = 2, #KEYS do
        local a, b = KEYS[i - 1], KEYS[i]
        if t <= b.t then
            local alpha = (t - a.t) / (b.t - a.t)
            -- Ease out, so the thrust snaps and the recovery settles.
            alpha = 1 - (1 - alpha) * (1 - alpha)
            return a.arm + (b.arm - a.arm) * alpha, a.twist + (b.twist - a.twist) * alpha
        end
    end
    return 0, 0
end

local function burst(character: Model)
    local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
    local root = character:FindFirstChild("HumanoidRootPart")
    if hand == nil or not hand:IsA("BasePart") or root == nil or not root:IsA("BasePart") then
        return
    end
    local ring = Instance.new("Part")
    ring.Name = "PunchBurst"
    ring.Shape = Enum.PartType.Ball
    ring.Material = Enum.Material.Neon
    ring.Color = BURST_COLOR
    ring.Size = Vector3.one * 0.6
    ring.Transparency = 0.25
    ring.Anchored = true
    ring.CanCollide = false
    ring.CanQuery = false
    ring.CanTouch = false
    ring.CastShadow = false
    ring.CFrame = CFrame.new(hand.Position + root.CFrame.LookVector * 1.5)
    ring.Parent = workspace
    TweenService:Create(ring, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = Vector3.one * 3.2,
        Transparency = 1,
    }):Play()
    task.delay(0.2, function()
        ring:Destroy()
    end)
end

-- What this module last added to each joint, so it can be taken off again when the
-- Animator didn't rewrite that joint this frame (otherwise the pose would pile up).
local applied: { [Joint]: { set: CFrame, extra: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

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

local function pose(joints: Joints, arm: number, twist: number)
    add(joints.shoulder, if joints.r15 then CFrame.Angles(math.rad(arm), 0, 0) else CFrame.Angles(0, 0, math.rad(arm)))
    add(joints.waist, CFrame.Angles(0, math.rad(twist), 0))
end

local warned = false

function PunchAnimation.play(character: Model?)
    if character == nil then
        return
    end
    local joints = findJoints(character)
    if joints.shoulder == nil then
        if not warned then
            warned = true
            warn(`[PunchAnimation] No right shoulder joint found on {character.Name}`)
        end
        return
    end
    -- The whoosh of the fist going out.
    local root = character:FindFirstChild("HumanoidRootPart")
    if root ~= nil and root:IsA("BasePart") then
        SoundPlayer.play(Sfx.punch, root)
    end
    -- A new punch takes over from one still playing.
    local token = (playing[character] or 0) + 1
    playing[character] = token
    local started = os.clock()
    local burstDone = false
    local connection: RBXScriptConnection
    -- Stepped runs after the Animator, so the pose adds to this frame's animation.
    connection = RunService.Stepped:Connect(function()
        if playing[character] ~= token or character.Parent == nil then
            connection:Disconnect()
            return
        end
        local t = os.clock() - started
        if t >= DURATION then
            pose(joints, 0, 0)
            playing[character] = nil
            connection:Disconnect()
            return
        end
        local arm, twist = sample(t)
        pose(joints, arm, twist)
        if not burstDone and t >= KEYS[3].t then
            burstDone = true
            burst(character)
        end
    end)
end

return PunchAnimation
