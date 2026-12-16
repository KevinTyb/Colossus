--!strict

--[[
    Moment 1, the first sight: on a player's first visit, the camera eases round to
    frame the Guardian for a few seconds, then hands control back (GDD v2 quality bar).
    Any key, click or touch skips it. Once seen it is saved, so it never repeats.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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

local function play(markSeen: RemoteEvent)
    local character = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
    local root = character:WaitForChild("HumanoidRootPart", 10)
    task.wait(START_DELAY)
    local guardian = findGuardian()
    if root == nil or not root:IsA("BasePart") or guardian == nil then
        return
    end

    local shot = Cinematic.begin(true)
    if shot == nil then
        return
    end
    local home = shot.camera.CFrame
    local box, size = guardian:GetBoundingBox()
    -- Look at the chest, where the dormant core sits, from just above the player's head.
    local focus = box.Position + Vector3.new(0, size.Y * 0.15, 0)
    local eye = root.Position + Vector3.new(0, 9, 0)
    local toward = (focus - eye).Unit
    local framed = CFrame.lookAt(eye - toward * 6, focus)

    shot:tween(framed, 2)
    if shot:wait(1.6) then
        shot:caption("The Guardian. It has slept for a thousand years.")
        -- A slow push towards it while the caption is up.
        shot:follow(function(elapsed: number): CFrame
            local push = math.min(elapsed / 3.2, 1) * 14
            return CFrame.lookAt(eye - toward * 6 + toward * push, focus)
        end)
        if shot:wait(3.2) then
            shot:caption(nil)
            shot:tween(home, 1.2)
            shot:wait(1.2)
        end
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
