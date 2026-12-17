--!strict

--[[
    The gauntlet punch, done in code so no animation upload is needed: the right arm
    winds back, snaps forward, holds a moment and recovers, with a twist of the upper
    body, then a small burst at the fist. Works on R15 and R6 characters.

    Joint offsets (C0) are layered on top of the walking animation, so punching while
    running still looks right. Each client plays it for every player it sees.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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

type Joints = { shoulder: Motor6D?, waist: Motor6D?, r15: boolean }

-- The unposed offsets, kept so overlapping punches never drift.
local baseC0: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local playing: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function findJoints(character: Model): Joints
    local upperArm = character:FindFirstChild("RightUpperArm")
    if upperArm ~= nil then
        local upperTorso = character:FindFirstChild("UpperTorso")
        local shoulder = upperArm:FindFirstChild("RightShoulder")
        local waist = if upperTorso ~= nil then upperTorso:FindFirstChild("Waist") else nil
        return {
            shoulder = if shoulder ~= nil and shoulder:IsA("Motor6D") then shoulder else nil,
            waist = if waist ~= nil and waist:IsA("Motor6D") then waist else nil,
            r15 = true,
        }
    end
    local torso = character:FindFirstChild("Torso")
    local shoulder = if torso ~= nil then torso:FindFirstChild("Right Shoulder") else nil
    return { shoulder = if shoulder ~= nil and shoulder:IsA("Motor6D") then shoulder else nil, waist = nil, r15 = false }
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

local function pose(joints: Joints, arm: number, twist: number)
    local shoulder = joints.shoulder
    if shoulder ~= nil then
        local base = baseC0[shoulder]
        shoulder.C0 = if joints.r15
            then base * CFrame.Angles(math.rad(arm), 0, 0)
            else base * CFrame.Angles(0, 0, math.rad(arm))
    end
    local waist = joints.waist
    if waist ~= nil then
        waist.C0 = baseC0[waist] * CFrame.Angles(0, math.rad(twist), 0)
    end
end

function PunchAnimation.play(character: Model?)
    if character == nil then
        return
    end
    local joints = findJoints(character)
    if joints.shoulder == nil then
        return
    end
    local motors: { Motor6D } = {}
    local shoulder, waist = joints.shoulder, joints.waist
    if shoulder then
        table.insert(motors, shoulder)
    end
    if waist then
        table.insert(motors, waist)
    end
    for _, motor in motors do
        if not baseC0[motor] then
            baseC0[motor] = motor.C0
        end
    end

    -- A new punch takes over from one still playing.
    local token = (playing[character] or 0) + 1
    playing[character] = token
    local started = os.clock()
    local burstDone = false
    local connection: RBXScriptConnection
    connection = RunService.RenderStepped:Connect(function()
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
