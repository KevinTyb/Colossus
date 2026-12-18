--!strict

--[[
    Moment 1, the first sight: on a player's first visit, a short narrated opening
    (about 45 seconds) shows the valley as it was, how its giants fell still, the
    sleeping Guardian and a slow pan over the whole valley, then hands control back
    (GDD v2 quality bar). The Skip button skips it. Once seen it is saved, so it never
    repeats.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Cinematic = require(script.Parent.Cinematic)
local StateController = require(script.Parent.StateController)

local SEEN: PlayerFlags.FlagId = "SeenFirstSight"
local GUARDIAN_NAME = "VV_Guardian_Silhouette"
-- Seconds after spawning before the hint starts, so the world has a moment to appear.
local START_DELAY = 1.2

local FirstSightController = {}

local started = false

local function findGuardian(): Model?
    local deadline = os.clock() + 5
    while os.clock() < deadline do
        local found = workspace:FindFirstChild(GUARDIAN_NAME, true)
        if found ~= nil and found:IsA("Model") then
            return found
        end
        task.wait(0.25)
    end
    return nil
end

local function spot(id: Areas.AreaId, y: number): Vector3
    local area = Areas.get(id)
    return Vector3.new(area.x, y, area.z)
end

-- A black screen that fades away (or back in), under the letterbox bars.
local function blackout(gui: ScreenGui): Frame
    local frame = Instance.new("Frame")
    frame.Name = "Blackout"
    frame.BackgroundColor3 = Color3.new(0, 0, 0)
    frame.BorderSizePixel = 0
    frame.Size = UDim2.fromScale(1, 1)
    frame.ZIndex = 0
    frame.Parent = gui
    return frame
end

local function fade(frame: Frame, to: number, seconds: number)
    TweenService:Create(frame, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = to }):Play()
end

-- A slow drift from one camera spot to another, looking at a moving target.
local function drift(
    shot: Cinematic.Shot,
    fromEye: Vector3,
    toEye: Vector3,
    fromLook: Vector3,
    toLook: Vector3,
    seconds: number
)
    shot.camera.CFrame = CFrame.lookAt(fromEye, fromLook)
    shot:follow(function(elapsed: number): CFrame
        local t = math.min(elapsed / seconds, 1)
        local eased = t * t * (3 - 2 * t)
        return CFrame.lookAt(fromEye:Lerp(toEye, eased), fromLook:Lerp(toLook, eased))
    end)
end

-- Says each line in turn, holding each for `hold` seconds. False once skipped.
local function narrate(shot: Cinematic.Shot, lines: { string }, hold: number): boolean
    for _, line in lines do
        shot:caption(line)
        if not shot:wait(hold) then
            return false
        end
    end
    return true
end

--[[
    The opening, in five shots: the green valley as it was, the Restorers' camp, the
    turned light at the Ruins, the sleeping Guardian, then a long slow pan across the
    whole valley, ending on the question of who will mend it. Only the Skip button
    skips (a stray tap shouldn't end it on a phone).
]]
local function play(markSeen: RemoteEvent)
    local character = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
    local root = character:WaitForChild("HumanoidRootPart", 10)
    task.wait(START_DELAY)
    local guardian = findGuardian()
    if root == nil or not root:IsA("BasePart") or guardian == nil then
        return
    end

    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    local home = shot.camera.CFrame
    local black = blackout(shot.gui)

    local box, size = guardian:GetBoundingBox()
    local focus = box.Position + Vector3.new(0, size.Y * 0.15, 0)
    local valley = spot("Basin", 0)

    local ok = true
    -- 1. The valley as it was: high, wide, drifting in from the south-east.
    drift(
        shot,
        valley + Vector3.new(420, 210, 560),
        valley + Vector3.new(300, 170, 470),
        valley + Vector3.new(0, 20, 0),
        valley + Vector3.new(-40, 10, -20),
        11
    )
    fade(black, 1, 2.5)
    ok = shot:wait(1.5)
        and narrate(shot, {
            "Long ago, giants walked this valley, and the land grew green beneath their feet.",
            "The Restorers tended them. Stone and brass, and the old light within.",
        }, 4.5)

    -- 2. The turned light: the Ruins, where the corruption seeps.
    if ok then
        shot:caption(nil)
        local ruins = spot("Ruins", 0)
        drift(
            shot,
            ruins + Vector3.new(90, 46, 110),
            ruins + Vector3.new(60, 34, 80),
            ruins + Vector3.new(0, 10, 0),
            ruins,
            9
        )
        ok = shot:wait(0.6)
            and narrate(shot, {
                "Then the light turned.",
                "One by one, the giants fell still. Mid-stride, some of them.",
            }, 4)
    end

    -- 3. The Guardian, head bowed in the Basin: a slow push towards his chest.
    if ok then
        shot:caption(nil)
        local eye = root.Position + Vector3.new(0, 9, 0)
        local toward = (focus - eye).Unit
        drift(shot, eye - toward * 30, eye - toward * 6 + toward * 14, focus, focus, 9)
        ok = shot:wait(0.6)
            and narrate(shot, {
                "The Guardian has slept for a thousand years.",
                "He does not dream.",
            }, 4)
    end

    -- 4. A long, slow pan across the whole valley.
    if ok then
        shot:caption(nil)
        local centre = valley + Vector3.new(0, 0, 40)
        local radius, height = 380, 150
        shot:follow(function(elapsed: number): CFrame
            local angle = math.rad(200) - math.rad(110) * math.min(elapsed / 15, 1)
            local eye = centre + Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius)
            return CFrame.lookAt(eye, centre + Vector3.new(0, 10, 0))
        end)
        ok = shot:wait(0.8)
            and narrate(shot, {
                "Who silenced them? Where did the Restorers go?",
                "No one remembers. No one is left to ask.",
                "The valley waits, forsaken.",
            }, 4.6)
    end

    -- 5. Back to you, and the question.
    if ok then
        shot:caption(nil)
        shot:tween(home, 2.4)
        ok = shot:wait(1.2)
            and narrate(shot, {
                "...And yet, someone has come.",
                "Who will mend what was broken?",
            }, 3.4)
    end
    if ok then
        shot:caption(nil)
        shot:wait(0.4)
    end
    shot:finish()
    markSeen:FireServer(SEEN)
end

function FirstSightController.start(remotes: Folder)
    local markSeen = remotes:WaitForChild(Remotes.MarkSeen) :: RemoteEvent
    StateController.subscribe(function(state)
        if started or state.flags[SEEN] == true then
            started = true
            return
        end
        started = true
        task.spawn(play, markSeen)
    end)
end

return FirstSightController
