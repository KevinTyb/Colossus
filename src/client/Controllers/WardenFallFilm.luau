--!strict

--[[
    How you see the Warden's end (M4, docs 17-Warden-Defeat.md): the cameras, his last
    words, and the black in the middle of it. What happens to him is WardenFall, by the
    same clock. Like WardenChangeFilm, every player in the fight sees their own, and it can
    be skipped.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared:WaitForChild("Config"):WaitForChild("MovementConfig"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local WardenScenes = require(Shared:WaitForChild("Config"):WaitForChild("WardenScenes"))

local BossController = require(script.Parent.BossController)
local BossScenes = require(script.Parent.BossScenes)
local BossVoice = require(script.Parent.BossVoice)
local Cinematic = require(script.Parent.Cinematic)
local PlayerControls = require(script.Parent.PlayerControls)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenFall = require(script.Parent.WardenFall)

local scene = WardenScenes.fall
local marks = scene.marks
local places = WardenScenes.places
local FIELD_OF_VIEW = MovementConfig.WalkFieldOfView

local WardenFallFilm = {}

local function smooth(from: number, to: number, t: number): number
    local x = math.clamp((t - from) / math.max(to - from, 0.001), 0, 1)
    return x * x * (3 - 2 * x)
end

local function hideOthers(hidden: boolean)
    for _, player in Players:GetPlayers() do
        local character = player.Character
        if player ~= Players.LocalPlayer and character ~= nil then
            for _, part in character:GetDescendants() do
                if part:IsA("BasePart") then
                    part.LocalTransparencyModifier = if hidden then 1 else 0
                end
            end
        end
    end
end

--[[
    Plays it for this player. `elapsed` says how far in the scene is (seconds); `dark`
    brings the black screen down or lifts it, over so many seconds (it starts down); and
    `onSkip` is told if they don't stay to the end. Yields until then.
]]
function WardenFallFilm.play(
    act: WardenFall.Act,
    character: Model,
    elapsed: () -> number,
    dark: (on: boolean, seconds: number) -> (),
    onSkip: () -> ()
)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    local shot = if humanoid ~= nil and root ~= nil and root:IsA("BasePart") then Cinematic.begin() else nil
    if shot == nil or humanoid == nil or root == nil or not root:IsA("BasePart") then
        if shot ~= nil then
            shot:finish()
        end
        dark(false, WardenScenes.cut.back)
        return
    end
    PlayerControls.setEnabled(false)
    BossVoice.duckForScene()
    hideOthers(true)

    local spot = act.spot
    local placed = spot:PointToObjectSpace(root.Position)
    local side = if math.abs(placed.Z + places.back) < 4 then placed.X else 0

    local done: { [string]: boolean } = {}
    local function once(name: string, t: number, mark: number, fn: () -> ())
        if t >= mark and not done[name] then
            done[name] = true
            fn()
        end
    end
    local acting = RunService.Heartbeat:Connect(function()
        local t = elapsed()
        for i, line in scene.lines do
            once(`line{i}`, t, line.at, function()
                SoundPlayer.play(Sfx.warden.voice, root)
                SoundPlayer.play(Sfx.warden.murmur, root)
                BossController.say(line.text, line.speaker, line.seconds, line.style)
            end)
        end
        once("black", t, marks.black - 0.22, function()
            dark(true, 0.18)
        end)
        once("dawn", t, marks.dawn, function()
            dark(false, 2.4)
        end)
    end)

    -- Points are from his spot (he faces -Z), from you, or from wherever he is.
    local function field(x: number, y: number, z: number): Vector3
        return spot * Vector3.new(x, y, z)
    end
    local function you(x: number, y: number, z: number): Vector3
        return spot * Vector3.new(side + x, y, z - places.back)
    end
    local function him(t: number, x: number, y: number, z: number): Vector3
        local at = WardenFall.place(spot, t).Position
        return at + spot:VectorToWorldSpace(Vector3.new(x, y, z))
    end
    shot:follow(function(): CFrame
        local t = elapsed()
        local fov = FIELD_OF_VIEW
        local at: CFrame
        if t < marks.burst + 0.1 then
            -- The crossed swords over him, and the cracks running through them.
            local k = smooth(marks.seen, marks.burst, t)
            at = CFrame.lookAt(him(t, -10 + k * 2, 14, -36 + k * 4), him(t, 0, 25, 0))
            fov = 62
        elseif t < marks.land + 0.95 then
            -- Low and wide as he comes down.
            at = CFrame.lookAt(field(14, 2.4, -26), field(0, 13, 0))
        elseif t < marks.crumble - 0.35 then
            -- Up at him: he won't have it.
            local k = smooth(marks.land + 0.95, marks.crumble - 0.35, t)
            at = CFrame.lookAt(field(-5.5 + k, 11 + k * 1.5, -17 + k * 3), field(0, 18.2, 0))
            fov = 50
        elseif t < marks.chains - 0.1 then
            -- From behind his shoulder, his wings falling between you.
            local k = smooth(marks.crumble - 0.35, marks.chains, t)
            at = CFrame.lookAt(field(-30 + k * 7, 9 + k * 3, 36 - k * 3), field(1.5, 13.5, 0))
        elseif t < marks.fingers + 0.1 then
            -- From behind you, as the chains come down for him.
            local k = smooth(marks.chains, marks.fingers, t)
            at = CFrame.lookAt(you(4, 3.4, -9 - k * 2), field(0, 17 + k * 4, 0))
        elseif t < marks.turn + 0.25 then
            -- All of the hand, moving.
            local k = smooth(marks.fingers, marks.turn, t)
            at = CFrame.lookAt(field(-12 + k * 4, 3.5, -58 + k * 6), field(0, 62 + k * 16, 60))
            fov = FIELD_OF_VIEW + 8
        elseif t < marks.drag + 0.35 then
            -- His hand held out to you.
            local k = smooth(marks.turn + 0.25, marks.drag, t)
            at = CFrame.lookAt(field(-12.5 + k * 2.5, 13 + k * 0.8, -20 + k * 2.4), field(0.2, 16.6, -3.4))
            fov = 54
        elseif t < marks.black + 0.05 then
            -- Up and up, from where you stand.
            local k = smooth(marks.drag + 0.35, marks.drag + 1.2, t)
            local aim = field(0, 14, 0):Lerp(him(t, 0, 12, 0), k)
            at = CFrame.lookAt(you(-3.4, 3, -5), aim)
            fov = FIELD_OF_VIEW - 6 * k
        elseif t < marks.lands - 1 then
            -- The empty field in the first light, and something small coming down in it.
            local k = smooth(marks.dawn, marks.lands, t)
            at = CFrame.lookAt(field(-7 + k * 3, 4.2, -46 + k * 10), field(0, 26 - k * 17, 10))
        elseif t < marks.light + 1.25 then
            -- It lies there.
            local k = smooth(marks.lands - 1, marks.light + 1.25, t)
            at = CFrame.lookAt(field(-5 + k * 0.8, 2.6 + k * 0.6, -12.5 + k * 1.2), field(0.6, 1.8 + 2.2 * k, -5))
            fov = 52
        else
            -- And the light goes past you, and on.
            local since = smooth(marks.light + 1.25, scene.seconds - 0.8, t)
            local from = you(-7, 4.4, 9):Lerp(you(-5, 6, 12), since)
            local goal = WardenFall.lightAt(act, t)
            at = CFrame.lookAt(from, you(0, 3.6, 0):Lerp(goal, 0.35 + 0.5 * since))
            -- Then back behind you.
            local back = smooth(scene.seconds - 1.1, scene.seconds - 0.1, t)
            if back > 0 then
                at = at:Lerp(CFrame.lookAt(you(0, 7.5, -12.5), field(0, 6, 0)), back)
            end
        end
        shot.camera.FieldOfView = fov
        return at
    end)
    dark(false, WardenScenes.cut.back)

    local finished = shot:wait(scene.seconds - elapsed())
    acting:Disconnect()
    hideOthers(false)
    shot.camera.FieldOfView = FIELD_OF_VIEW
    if not finished then
        local hide = BossScenes.hideLine
        if hide ~= nil then
            hide()
        end
        dark(false, 0.3)
        onSkip()
    end
    shot:finish()
    PlayerControls.setEnabled(true)
end

return WardenFallFilm
