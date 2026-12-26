--!strict

--[[
    The Warden's stone head in your left hand (M4), on your own screen: held up by its hood as
    you take it from the field, and as you show it to somebody (DialogueController). It hangs
    from your fist and turns slowly, from them to you and back.

    Your arm's pose is added on top of standing or walking (ArmPose). R15 only; other rigs hold
    it at their side.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ArmPose = require(script.Parent.ArmPose)
local WardenStone = require(script.Parent.WardenStone)

-- How big it is in your hand, next to how big it was on him.
local SCALE = 0.36
local RAISE_SECONDS = 0.4
-- Your arm, raised in front of you (degrees).
local ARM_PITCH, ARM_OUT, ELBOW = 82, 9, 22
-- How far under the top of the hood your fist has hold of it (studs).
local GRIP = 0.3
-- It turns this far, there and back (radians), at this rate (radians a second).
local TURNS, TURN_RATE = 2.3, 0.75

local HeldHead = {}

type Held = {
    character: Model,
    hand: BasePart,
    root: BasePart,
    head: WardenStone.Head,
    -- How far it reaches up from where it hung on him.
    top: number,
    shoulder: ArmPose.Joint?,
    elbow: ArmPose.Joint?,
    since: number,
    -- How far up your arm is (0 to 1), and whether it's coming down.
    raised: number,
    lowering: boolean,
}

local held: Held? = nil

local function drop()
    local now = held
    if now ~= nil then
        held = nil
        now.head.model:Destroy()
        ArmPose.add(now.shoulder, CFrame.new())
        ArmPose.add(now.elbow, CFrame.new())
    end
end

local function smooth(x: number): number
    return x * x * (3 - 2 * x)
end

local function poseArm(dt: number)
    local now = held
    if now == nil then
        return
    end
    if now.character.Parent == nil then
        drop()
        return
    end
    now.raised = math.clamp(now.raised + (if now.lowering then -dt else dt) / RAISE_SECONDS, 0, 1)
    if now.lowering and now.raised <= 0 then
        drop()
        return
    end
    local k = smooth(now.raised)
    ArmPose.add(
        now.shoulder,
        CFrame.Angles(0, 0, -math.rad(ARM_OUT) * k) * CFrame.Angles(math.rad(ARM_PITCH) * k, 0, 0)
    )
    ArmPose.add(now.elbow, CFrame.Angles(math.rad(ELBOW) * k, 0, 0))
end

local function hang()
    local now = held
    if now == nil then
        return
    end
    local t = os.clock() - now.since
    local look = now.root.CFrame.LookVector
    local facing = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
    local turned = -TURNS * (0.5 - 0.5 * math.cos(t * TURN_RATE))
    local swing = CFrame.Angles(0.05 * math.sin(t * 2.1), 0, 0.07 * math.sin(t * 1.6))
    local at = CFrame.new(now.hand.Position) * facing * swing * CFrame.Angles(0, turned, 0)
    WardenStone.place(now.head, at * CFrame.new(0, GRIP - now.top, 0))
    -- It's there once your arm is on its way up.
    local seen = smooth(math.clamp((now.raised - 0.35) / 0.45, 0, 1))
    for _, part in now.head.parts do
        part.Transparency = 1 - seen
    end
end

-- Holds it up, until HeldHead.lower.
function HeldHead.raise()
    drop()
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local hand = if character ~= nil
        then character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
        else nil
    if character == nil or root == nil or not root:IsA("BasePart") or hand == nil or not hand:IsA("BasePart") then
        return
    end
    local head = WardenStone.head(workspace, SCALE)
    held = {
        character = character,
        hand = hand,
        root = root,
        head = head,
        top = WardenStone.height(head, CFrame.Angles(math.pi, 0, 0)),
        shoulder = ArmPose.joint(character, "LeftUpperArm", "LeftShoulder"),
        elbow = ArmPose.joint(character, "LeftLowerArm", "LeftElbow"),
        since = os.clock(),
        raised = 0,
        lowering = false,
    }
    hang()
end

-- Puts it away.
function HeldHead.lower()
    local now = held
    if now ~= nil then
        now.lowering = true
    end
end

function HeldHead.start()
    RunService.Stepped:Connect(function(_, dt: number)
        poseArm(dt)
    end)
    RunService.Heartbeat:Connect(hang)
end

return HeldHead
