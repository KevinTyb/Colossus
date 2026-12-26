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
            -- All of the hand, moving behind him.
            local k = smooth(marks.fingers, marks.turn, t)
            at = CFrame.lookAt(field(-12 + k * 4, 3.5, -58 + k * 6), field(0, 62 + k * 16, 60))
            fov = FIELD_OF_VIEW + 8
        elseif t < marks.stone + 0.35 then
            -- His hand held out to you.
            local k = smooth(marks.turn + 0.25, marks.stone, t)
            at = CFrame.lookAt(field(-12.5 + k * 2.5, 13 + k * 0.8, -20 + k * 2.4), field(0.2, 16.6, -3.4))
            fov = 54
        elseif t < marks.stone + 3.6 then
            -- Low, at the hem of his robe: the stone, coming up.
            local k = smooth(marks.stone + 0.35, marks.stone + 3.6, t)
            at = CFrame.lookAt(field(9.5 - k * 2, 2 + k * 2.6, -13.5 - k * 2), field(0, 3 + k * 9.5, 0))
            fov = 58
        elseif t < marks.stoned - 2.3 then
            -- Over him from the side, as it takes his arms.
            local k = smooth(marks.stone + 3.6, marks.stoned - 2.3, t)
            at = CFrame.lookAt(field(-14 + k * 3, 18.5, -15.5 + k), field(0.4, 15.2 + k * 1.4, -3.4))
            fov = 56
        elseif t < marks.strain - 0.1 then
            -- His face, as the last light in it goes, and there is nothing to hear.
            local k = smooth(marks.stoned - 2.3, marks.strain, t)
            at = CFrame.lookAt(field(-2.6 + k * 1.8, 20.4, -17.5 + k * 3.6), field(0, 21, -2.4))
            fov = 40
        elseif t < marks.neck + 0.12 then
            -- All of him, from low down, and the hand over him: they pull him apart.
            local k = smooth(marks.strain, marks.neck, t)
            at = CFrame.lookAt(field(15 - k * 4, 3, -27 + k * 2), field(0, 14 + k * 3, 0))
            fov = 62
        elseif t < marks.rests + 0.35 then
            -- Down on the stone, where his head comes to you.
            local k = smooth(marks.neck + 0.12, marks.rests, t)
            local head = WardenFall.headAt(act)
            local low = spot * Vector3.new(places.head.x, 2.2, places.head.z)
            at = CFrame.lookAt(field(5.4 - k * 0.8, 1.9, -18 + k * 1.2), low:Lerp(head, 0.75))
            fov = 56 - 8 * k
        elseif t < marks.black + 0.05 then
            -- Past it, up, to where the rest of him has gone.
            local k = smooth(marks.rests + 0.35, marks.close, t)
            at = CFrame.lookAt(field(5.6 - k * 0.6, 1.3, -17.6), field(-2, 24 + k * 40, 60))
            fov = FIELD_OF_VIEW + 6
        elseif t < marks.light + 1.25 then
            -- It lies there in the first light, in all that empty field.
            local k = smooth(marks.dawn, marks.light + 1.25, t)
            at = CFrame.lookAt(
                field(9.5 - k * 3, 4.8 - k * 1.7, -21 + k * 3.6),
                field(places.head.x, 3.4 - k * 1.2, places.head.z)
            )
            fov = 60 - 10 * k
        elseif t < marks.stairs + 0.2 then
            -- The light comes to you, and goes back to where he stood.
            local k = smooth(marks.light + 1.25, marks.stairs + 0.2, t)
            local goal = WardenFall.lightAt(act, t)
            at = CFrame.lookAt(you(7 - k, 4.8, -8.5 - k * 3), field(0, 4, -8):Lerp(goal, 0.25 + 0.6 * k))
        elseif t < marks.stairs + 2.7 then
            -- Beside the first of the stairs, as they come out of it.
            local k = smooth(marks.stairs + 0.2, marks.stairs + 2.7, t)
            local goal = WardenFall.lightAt(act, t)
            at = CFrame.lookAt(field(13 - k * 3, 2.6 + k * 2, 15 + k * 3), field(0, 3, 32):Lerp(goal, 0.3 + 0.6 * k))
            fov = 66
        else
            -- All of them, from far down on the field, up into the clouds. Then back behind you.
            local k = smooth(marks.stairs + 2.7, marks.risen + 0.6, t)
            local goal = WardenFall.lightAt(act, t)
            local wide = CFrame.lookAt(field(34 - k * 8, 7 + k * 9, -42 - k * 10), field(-46, 34, 80):Lerp(goal, 0.45))
            local back = smooth(scene.seconds - 1.7, scene.seconds - 0.1, t)
            at = wide:Lerp(CFrame.lookAt(you(0, 7.5, -12.5), field(-6, 14, 30)), back)
            fov = 74 + (FIELD_OF_VIEW - 74) * back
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
