--!strict

--[[
    Echo wakes (M4, moment 4, docs 18-Echo.md), on your own screen. When everything happens is
    in Config/EchoScenes: you wind it up with the feather key; it opens its eyes, tips its head
    at you, and opens its wings a third at a time; it flies out to the crystal and sings the old
    song; the crystal shows what it has kept; and it comes and sits on your shoulder.

    Points are in the sanctuary's own frame: the crystal at 0, you come from +Z, and the room
    behind the wall is at -Z.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))
local Sanctuary = require(Shared:WaitForChild("World"):WaitForChild("Sanctuary"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local BlackScreen = require(script.Parent.BlackScreen)
local Cinematic = require(script.Parent.Cinematic)
local EchoBody = require(script.Parent.EchoBody)
local EchoFollow = require(script.Parent.EchoFollow)
local EchoKey = require(script.Parent.EchoKey)
local EchoMessage = require(script.Parent.EchoMessage)
local MusicController = require(script.Parent.MusicController)
local PlayerControls = require(script.Parent.PlayerControls)
local SanctuaryCrystal = require(script.Parent.SanctuaryCrystal)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

local marks = EchoScenes.marks
-- Where you stand as it looks you over, and at the crystal (x, z).
local BEFORE_IT, AT_CRYSTAL = Vector3.new(-2.2, 0, -47.4), Vector3.new(0, 0, 14)
-- The middle of the pictures.
local PICTURE = Vector3.new(0, 26, -7)
-- This long after it has taken off the film goes from the doorway to the court (seconds).
local OUTSIDE = 1.5
-- Beats of its wings in a second as it flies.
local BEATS = 3.4
-- How loud the music is while it wakes, and under the message.
local HUSHED, UNDER = 0.12, 0.55

local EchoAwakening = {}

-- What it needs to know of the place (SanctuaryController).
export type Place = {
    floor: CFrame,
    crystal: SanctuaryCrystal.Crystal,
    echo: EchoBody.Body,
    -- Its feet on its perch, facing the doorway.
    perch: CFrame,
    parent: Instance,
    -- How far the morning goes back to before dawn, for the pictures (0 to 1).
    dim: (number) -> (),
}

local function smooth(from: number, to: number, x: number): number
    local k = math.clamp((x - from) / (to - from), 0, 1)
    return k * k * (3 - 2 * k)
end

local function yourRoot(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- Puts you on the floor at `at`, looking at `to`.
local function stand(floor: CFrame, at: Vector3, to: Vector3)
    local root = yourRoot()
    if root == nil then
        return
    end
    local there, look = floor * at, floor * to
    local high = root.Position.Y
    root.CFrame = CFrame.lookAt(Vector3.new(there.X, high, there.Z), Vector3.new(look.X, high, look.Z))
end

-- Dust, coming off it in a puff.
local function dustOf(parent: Instance, at: CFrame): ParticleEmitter
    local part = SkyParts.quiet("EchoDust", Vector3.new(1, 1.2, 0.8), at * CFrame.new(0, 0.8, 0), parent)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(Color3.fromHex("#D9CBB4"))
    emitter.LightInfluence = 0.7
    emitter.Size = NumberSequence.new(0.25, 1.1)
    emitter.Transparency = NumberSequence.new(0.55, 1)
    emitter.Lifetime = NumberRange.new(0.8, 1.7)
    emitter.Speed = NumberRange.new(0.6, 2)
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Acceleration = Vector3.new(0, -1.6, 0)
    emitter.Drag = 1.5
    emitter.Rate = 0
    emitter.Parent = part
    return emitter
end

-- Plays it, and returns once Echo is on your shoulder (or you have skipped it).
function EchoAwakening.play(place: Place)
    local shot = Cinematic.begin()
    if shot == nil then
        return
    end
    PlayerControls.setEnabled(false)
    MusicController.level(HUSHED, 1.5)
    local floor, echo = place.floor, place.echo
    local before = shot.camera.FieldOfView
    BlackScreen.fade(true, 0.35)
    shot:wait(0.45)

    local stage = Instance.new("Folder")
    stage.Name = "EchoAwakening"
    stage.Parent = place.parent
    -- Its own left and right, on its perch, are the other way round from the room's.
    local perch = place.perch
    local key = EchoKey.take(EchoBody.keyhole(echo, perch), stage)
    local message = EchoMessage.build(floor * CFrame.new(PICTURE), stage)
    local dust = dustOf(stage, perch)
    -- On the crystal it looks down the walk, at you.
    local top = floor * CFrame.new(0, EchoScenes.CrystalHigh, 0) * CFrame.Angles(0, math.pi, 0)

    local began = os.clock()
    local function elapsed(): number
        return os.clock() - began
    end
    local done: { [string]: boolean } = {}
    local function once(name: string, t: number, at: number, does: () -> ())
        if t >= at and done[name] == nil then
            done[name] = true
            does()
        end
    end
    local function hoot(loud: number?, pitch: number?)
        SoundPlayer.play(Sfx.echo.hoot, echo.core, loud, pitch)
    end
    local function click(pitch: number)
        SoundPlayer.play(Sfx.echo.click, echo.core, 1, pitch)
    end

    -- Where it is, and facing where.
    local last = perch
    local facing = perch.Rotation
    local function feetAt(t: number, dt: number): CFrame
        if t < marks.flies then
            return perch
        elseif t < marks.lands then
            local k = (t - marks.flies) / (marks.lands - marks.flies)
            local x, y, z = EchoScenes.flight(k)
            local nx, ny, nz = EchoScenes.flight(math.min(k + 0.02, 1))
            local way = floor:VectorToWorldSpace(Vector3.new(nx - x, 0, nz - z))
            local goal = facing
            if way.Magnitude > 0.05 and k < 0.9 then
                goal = CFrame.lookAlong(Vector3.zero, way)
            elseif k >= 0.9 then
                goal = top.Rotation
            end
            -- It leans into its turns.
            local turn = facing:VectorToObjectSpace(goal.LookVector).X
            facing = facing:Lerp(goal, math.min(dt * 5, 1))
            local up = math.clamp((ny - y) * 2, -1, 1)
            return CFrame.new(floor * Vector3.new(x, y, z))
                * facing
                * CFrame.Angles(math.rad(10) * up, 0, math.rad(-32) * math.clamp(turn * 2, -1, 1))
        elseif t < EchoScenes.toYou then
            return top
        end
        local character = Players.LocalPlayer.Character
        local shoulder = if character ~= nil then EchoFollow.shoulder(character) else nil
        if shoulder == nil then
            return top
        end
        local k = smooth(EchoScenes.toYou, EchoScenes.onYou, t)
        local at = top.Position:Lerp(shoulder.Position, k) + Vector3.yAxis * (1.6 * math.sin(math.pi * k))
        -- It comes at you face on, and turns about as it sits down.
        return CFrame.new(at) * top.Rotation:Lerp(shoulder.Rotation, smooth(0.55, 1, k))
    end

    local running: RBXScriptConnection = RunService.Heartbeat:Connect(function(dt: number)
        local t = elapsed()
        if shot.skipped then
            return
        end
        -- The key: in, and three turns.
        if t < marks.face then
            local turned, hand = 0, 0
            for i, at in marks.turns do
                local k = smooth(at, at + marks.turn, t)
                turned += 180 * k
                hand += k * (1 - smooth(at + marks.turn + 0.1, at + marks.turn + 0.35, t))
                once(`wind{i}`, t, at, function()
                    SoundPlayer.play(Sfx.echo.wind, echo.core, 1, 0.92 + 0.08 * i)
                end)
                once(`turn{i}`, t, at + marks.turn - 0.05, function()
                    click(0.9 + 0.08 * i)
                    dust:Emit(3)
                end)
            end
            EchoKey.update(
                key,
                smooth(marks.reach, marks.reach + 0.8, t),
                smooth(marks.reach + 0.9, marks.inLock, t),
                turned,
                hand
            )
            once("in", t, marks.inLock - 0.1, function()
                click(1.3)
            end)
        end
        once("face", t, marks.face, function()
            EchoKey.letGo(key)
            key.folder:Destroy()
            stand(floor, BEFORE_IT, Vector3.new(0, 0, Sanctuary.EchoZ))
        end)
        -- It ticks: slowly, and then as it will from now on.
        local beat, count = marks.ticks, 0
        while beat < marks.tilts[1] do
            once(`tick{count}`, t, beat, function()
                SoundPlayer.play(Sfx.echo.tick, echo.core)
            end)
            beat += math.max(0.75 - 0.09 * count, 0.2)
            count += 1
        end
        once("stirs", t, marks.stirs, function()
            dust:Emit(22)
            SoundPlayer.play(Sfx.echo.rattle, echo.core)
            SoundPlayer.play(Sfx.echo.works, echo.core)
        end)
        once("good eye", t, marks.goodEye, function()
            click(1.5)
        end)
        once("cracked eye", t, marks.crackedEye, function()
            click(1.2)
        end)
        once("free", t, marks.crackedFree, function()
            click(1.7)
        end)
        for i, at in marks.tilts do
            once(`tilt{i}`, t, at + 0.35, function()
                hoot(0.7, if i == 1 then 1.12 else 0.96)
            end)
        end
        for i, at in marks.wings do
            once(`wing{i}`, t, at, function()
                click(0.8 + 0.1 * i)
                SoundPlayer.play(Sfx.echo.feathers, echo.core)
            end)
        end
        for i, at in marks.mended do
            once(`mended{i}`, t, at, function()
                click(0.7)
            end)
        end
        for i, at in marks.tugs do
            once(`tug{i}`, t, at, function()
                SoundPlayer.play(Sfx.echo.rattle, echo.core, 0.5, 1.3)
            end)
        end
        once("open", t, marks.free, function()
            click(1)
            SoundPlayer.play(Sfx.echo.feathers, echo.core, 1.4, 0.9)
            dust:Emit(16)
        end)
        once("glad", t, marks.free + 0.8, function()
            hoot(1, 1.1)
        end)
        once("off", t, marks.flies, function()
            dust:Emit(14)
        end)
        once("away", t, marks.flies + OUTSIDE, function()
            stand(floor, AT_CRYSTAL, Vector3.zero)
        end)
        -- The old song: it and the crystal together.
        for i, note in EchoScenes.songNotes do
            once(`note{i}`, t, EchoScenes.noteAt(i), function()
                SanctuaryCrystal.strike(place.crystal, note, 0.8)
            end)
        end
        -- What it has kept.
        local over = EchoScenes.lineAt(#EchoScenes.message + 1)
        place.dim(smooth(marks.message - 1.6, marks.message + 0.4, t) * (1 - smooth(over - 0.6, over + 1.4, t)))
        once("dark", t, marks.message - 1.6, function()
            MusicController.level(UNDER, 3)
        end)
        if t >= marks.message and t < over then
            for i, line in EchoScenes.message do
                local at = EchoScenes.lineAt(i)
                if t >= at and t < at + line.seconds then
                    once(`line{i}`, t, at, function()
                        shot:caption(line.text)
                        SanctuaryCrystal.strike(place.crystal, EchoScenes.songNotes[i], 0.45)
                    end)
                    EchoMessage.show(message, line.picture, (t - at) / line.seconds)
                end
            end
        end
        once("over", t, over, function()
            EchoMessage.clear(message)
            shot:caption(nil)
        end)
        once("toYou", t, EchoScenes.toYou, function()
            SoundPlayer.play(Sfx.echo.feathers, echo.core)
        end)
        once("glad again", t, EchoScenes.onYou + 1.5, function()
            hoot(0.8, 1.05)
        end)

        local pose = EchoScenes.pose(t)
        local beats = t * BEATS
        if pose.flight > 0.5 then
            once(`beat{math.floor(beats)}`, t, 0, function()
                SoundPlayer.play(Sfx.echo.flap, echo.core)
            end)
        end
        last = feetAt(t, dt)
        -- In the air, and on its way down to you, its wings are open.
        pose.openL = math.max(pose.openL, pose.flight)
        pose.openR = math.max(pose.openR, pose.flight)
        EchoBody.place(echo, last, pose, { beats = beats, much = 1 })
    end)

    -- The film.
    local follows = perch.Position
    local lastFrame = 0
    shot:follow(function(): CFrame
        local t = elapsed()
        local dt = t - lastFrame
        lastFrame = t
        -- The camera's head turns after it, as fast on a slow phone as on a fast computer.
        local function lookAfter(at: Vector3, quick: number)
            follows = follows:Lerp(at, 1 - math.exp(-quick * dt))
        end
        local function from(eye: Vector3, at: Vector3): CFrame
            return CFrame.lookAt(floor * eye, floor * at)
        end
        local fov, at = 50, CFrame.new()
        if t < marks.turns[1] - 0.3 then
            -- Your hand, and the key.
            local k = smooth(0, marks.turns[1], t)
            at = from(Vector3.new(4.6 - 0.8 * k, 6.4, -56), Vector3.new(0, 4.9, -53.8))
        elseif t < marks.face then
            local k = smooth(marks.turns[1] - 0.3, marks.face, t)
            at = from(Vector3.new(3.4 - 0.4 * k, 6.1 - 0.2 * k, -53.2), Vector3.new(0, 5.05, -53.6))
            fov = 40 - 4 * k
        elseif t < marks.tilts[1] - 0.3 then
            -- Its face. Nothing; and then something.
            local k = smooth(marks.face, marks.tilts[1], t)
            at = from(Vector3.new(1.3 - 0.9 * k, 5.7, -48.9 - 0.7 * k), Vector3.new(0, 5.35, -53))
            fov = 34
        elseif t < marks.wings[1] - 0.5 then
            -- It looks you over.
            at = from(Vector3.new(-0.5, 5.35, -49.7), Vector3.new(0, 5.4, -53))
            fov = 34
        elseif t < marks.flies + 0.25 then
            -- Past your shoulder, as its wings open.
            local k = smooth(marks.wings[1] - 0.5, marks.flies, t)
            at = from(Vector3.new(1.2 - 0.6 * k, 5.9 + 0.2 * k, -48.2 + 0.5 * k), Vector3.new(0, 5.3, -53))
            fov = 44
        elseif t < marks.flies + OUTSIDE then
            -- Out through the doorway, and over your head.
            lookAfter(last.Position + Vector3.new(0, 0.8, 0), 17)
            at = CFrame.lookAt(floor * Vector3.new(5, 4.5, -19), follows)
            fov = 60
        elseif t < marks.lands + 0.6 then
            -- Up at it from behind you, as it comes round and down.
            if done["court"] == nil then
                done["court"] = true
                follows = last.Position
            end
            local k = smooth(marks.flies + OUTSIDE, marks.lands + 0.6, t)
            lookAfter(last.Position + Vector3.new(0, 0.6 - 4 * k, 0), 13)
            at = CFrame.lookAt(floor * Vector3.new(-1 + 5.5 * k, 4.6 + 0.9 * k, 30 - 4 * k), follows)
            fov = 64 - 4 * k
        elseif t < marks.message - 0.8 then
            -- You, and the crystal, and the old song.
            local k = smooth(marks.lands + 0.6, marks.message - 0.8, t)
            at = from(Vector3.new(4.5 - 1.5 * k, 5.5, 26 - 1.5 * k), Vector3.new(0, 9.8, 0))
            fov = 60
        elseif t < EchoScenes.toYou - 0.2 then
            -- Up at what it shows.
            local k = smooth(marks.message - 0.8, EchoScenes.toYou, t)
            local up = smooth(marks.message - 0.8, marks.message + 0.8, t)
            at = from(Vector3.new(3 - 1.5 * k, 5.5, 24.5 + 1.5 * k), Vector3.new(0, 9.8 + 8 * up, -7 * up))
            fov = 60 + 6 * up
        else
            -- Your face, and who has come to sit beside it.
            local k = smooth(EchoScenes.toYou - 0.2, EchoScenes.seconds, t)
            at = from(Vector3.new(-3.8 + 0.7 * k, 5.7, 7.6 + 0.8 * k), Vector3.new(-0.7, 5, 14))
            fov = 46
        end
        shot.camera.FieldOfView = fov
        return at
    end)
    BlackScreen.fade(false, 0.6)
    shot:wait(EchoScenes.seconds)

    local skipped = shot.skipped
    if skipped then
        BlackScreen.fade(true, 0.25)
        task.wait(0.3)
    end
    running:Disconnect()
    EchoKey.letGo(key)
    stage:Destroy()
    place.dim(0)
    if skipped then
        stand(floor, AT_CRYSTAL, Vector3.zero)
    end
    shot:caption(nil)
    shot.camera.FieldOfView = before
    EchoFollow.settle()
    shot:finish()
    MusicController.level(1, 4)
    PlayerControls.setEnabled(true)
    if skipped then
        BlackScreen.fade(false, 0.4)
    end
end

return EchoAwakening
