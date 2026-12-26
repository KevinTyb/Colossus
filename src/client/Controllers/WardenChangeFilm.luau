--!strict

--[[
    Your side of the Warden's phase change (M4, docs 16-Warden-Fight.md): the cameras, his
    words, and your own body in it. Your blow is stopped over your head; you are thrown
    back; a weight you can't see puts you on one knee, and you watch the rest from there.

    Every player in the fight sees their own: the others are hidden while it plays. What
    he does is WardenChange, by the same clock. Skipping gives the camera back; the fight
    goes on once everyone has skipped, or at the end.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared:WaitForChild("Config"):WaitForChild("MovementConfig"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local SwordPoses = require(Shared:WaitForChild("Combat"):WaitForChild("SwordPoses"))
local WardenScenes = require(Shared:WaitForChild("Config"):WaitForChild("WardenScenes"))

local BossController = require(script.Parent.BossController)
local BossScenes = require(script.Parent.BossScenes)
local BossVoice = require(script.Parent.BossVoice)
local Cinematic = require(script.Parent.Cinematic)
local EnemyFxController = require(script.Parent.EnemyFxController)
local PlayerControls = require(script.Parent.PlayerControls)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local SwordAnimation = require(script.Parent.SwordAnimation)
local WardenChange = require(script.Parent.WardenChange)
local WardenIntro = require(script.Parent.WardenIntro)

local scene = WardenScenes.change
local marks = scene.marks
local places = WardenScenes.places
local FIELD_OF_VIEW = MovementConfig.WalkFieldOfView

-- Where you stand with your blade caught (from his spot; he faces -Z), so that the sword
-- in your right hand is under his.
local CAUGHT = Vector3.new(1.6, 0, -8.8)
-- How long the throw takes, and how high.
local THROWN_SECONDS, THROWN_HEIGHT = 0.6, 3
-- Where the whole arena is seen from: far back by the door, low, looking up.
local FAR = Vector3.new(-13, 5, -92)

local WardenChangeFilm = {}

local function smooth(from: number, to: number, t: number): number
    local x = math.clamp((t - from) / math.max(to - from, 0.001), 0, 1)
    return x * x * (3 - 2 * x)
end

-- The weight coming down on you: grit driven straight down, faster than it could fall.
local function weight(at: Vector3, parent: Instance): ParticleEmitter
    local part = SkyParts.quiet("WardenWeight", Vector3.new(9, 1, 9), CFrame.new(at + Vector3.new(0, 15, 0)), parent)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(Color3.fromHex("#8D84A0"), Color3.fromHex("#3B3448"))
    emitter.LightEmission = 0.1
    emitter.LightInfluence = 0.6
    emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
    emitter.Size = NumberSequence.new(0.35, 0.2)
    emitter.Squash = NumberSequence.new(2.4)
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.3, 0.55),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(0.3, 0.42)
    emitter.Speed = NumberRange.new(38, 50)
    emitter.SpreadAngle = Vector2.new(2, 2)
    emitter.EmissionDirection = Enum.NormalId.Bottom
    emitter.Rate = 70 * SkyParts.share()
    emitter.Enabled = false
    emitter.Parent = part
    return emitter
end

-- The other players on the field, out of sight while this plays.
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
    Plays it for this player. `elapsed` says how far in the scene is (seconds), `reveal`
    lifts the black screen it starts behind, and `onSkip` is told if they don't stay to
    the end. Yields until then.
]]
function WardenChangeFilm.play(
    act: WardenChange.Act,
    character: Model,
    elapsed: () -> number,
    reveal: () -> (),
    onSkip: () -> ()
)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    local shot = if humanoid ~= nil and root ~= nil and root:IsA("BasePart") then Cinematic.begin() else nil
    if shot == nil or humanoid == nil or root == nil or not root:IsA("BasePart") then
        if shot ~= nil then
            shot:finish()
        end
        reveal()
        return
    end
    PlayerControls.setEnabled(false)
    BossVoice.duckForScene()
    hideOthers(true)

    local spot = act.spot
    -- Your own place on the field, in front of him (the server has put you there).
    local placed = spot:PointToObjectSpace(root.Position)
    local standing = humanoid.HipHeight + root.Size.Y / 2
    local side = if math.abs(placed.Z + places.back) < 4 then placed.X else 0
    local home = Vector3.new(side, standing, -places.back)
    local caught = CAUGHT + Vector3.new(0, standing, 0)
    local function facingHim(at: Vector3): CFrame
        local from = spot * at
        local to = spot * Vector3.new(at.X * 0.6, at.Y, 0)
        return CFrame.lookAt(from, to)
    end
    local homeFrame = facingHim(home)
    local grit = weight((spot * Vector3.new(home.X, 0, home.Z)), act.folder)
    act.holds = character

    local done: { [string]: boolean } = {}
    local function once(name: string, t: number, mark: number, fn: () -> ())
        if t >= mark and not done[name] then
            done[name] = true
            fn()
        end
    end
    local function press(strength: number, size: number)
        local ground = spot * CFrame.new(home.X, 0, home.Z)
        WardenIntro.crackGround(ground * CFrame.Angles(0, size * 2, 0), act.folder, size)
        SoundPlayer.play(Sfx.warden.slamStone, ground.Position, strength)
        SoundPlayer.play(Sfx.warden.slam, ground.Position, strength * 0.8, 1.2)
        EnemyFxController.dust(ground.Position, 22, 16, 2.2)
        EnemyFxController.shake(strength, 0.5)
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
        once("caught", t, 0, function()
            SwordAnimation.perform(character, SwordPoses.Caught)
        end)
        once("clang", t, marks.seen, function()
            SoundPlayer.play(Sfx.warden.caught, root)
        end)
        once("thrown", t, marks.flick, function()
            SwordAnimation.perform(character, SwordPoses.Flung)
            EnemyFxController.shake(0.7, 0.3)
        end)
        once("landed", t, marks.flick + THROWN_SECONDS, function()
            EnemyFxController.dust(homeFrame.Position - Vector3.new(0, standing, 0), 12, 10, 1.6)
        end)
        once("pressed", t, marks.press, function()
            SwordAnimation.perform(character, SwordPoses.Forced)
            press(1, 0.5)
            grit.Enabled = true
        end)
        -- You try to get up. He doesn't let you.
        once("again", t, marks.press + 2.95, function()
            press(0.8, 0.8)
        end)
        once("released", t, marks.turn, function()
            grit.Enabled = false
        end)
        if t < marks.flick then
            root.CFrame = facingHim(caught)
        else
            local k = math.clamp((t - marks.flick) / THROWN_SECONDS, 0, 1)
            local along = 1 - (1 - k) * (1 - k)
            local up = THROWN_HEIGHT * 4 * k * (1 - k)
            root.CFrame = facingHim(caught:Lerp(home, along) + Vector3.new(0, up, 0))
        end
    end)

    -- The camera, shot by shot. Points are from his spot, from you, or from wherever he is.
    local function field(x: number, y: number, z: number): Vector3
        return spot * Vector3.new(x, y, z)
    end
    local function you(x: number, y: number, z: number): Vector3
        -- Behind you is -Z here too, like him looking at you; y from the ground.
        return spot * Vector3.new(home.X + x, y, home.Z + z)
    end
    local function him(t: number, x: number, y: number, z: number): Vector3
        local at = WardenChange.place(spot, t).Position
        return at + spot:VectorToWorldSpace(Vector3.new(x, y, z))
    end
    local function head(): Vector3
        return act.body.face
    end
    shot:follow(function(): CFrame
        local t = elapsed()
        local fov = FIELD_OF_VIEW
        local at: CFrame
        if t < marks.flick - 0.1 then
            -- The blade between two fingers; then back and round, and up to all of him.
            local k = smooth(3.1, 5.6, t)
            local slide = smooth(marks.seen, 3.4, t)
            local close = CFrame.lookAt(
                field(-3.6 - slide * 2.4, 8.5 - slide * 1.5, -6.2 + slide * 0.3),
                field(0.2 + slide * 0.7, 8.5 - slide * 1.3, -5.6 - slide * 1.1)
            )
            local wide = CFrame.lookAt(field(-6, 4.4, -24), field(0.6, 12, -2.5))
            at = close:Lerp(wide, k)
            fov = 50 + slide * 4 + (FIELD_OF_VIEW - 54) * k
        elseif t < marks.press - 0.15 then
            -- From the side: he brushes you off.
            local k = smooth(marks.flick, marks.press, t)
            at = CFrame.lookAt(field(31, 7, -14 - k * 2), field(0, 11, -9 - k * 3))
        elseif t < marks.press + 3.3 then
            -- Low in front of you as you go down.
            local k = smooth(marks.press, marks.press + 3.2, t)
            at = CFrame.lookAt(
                you(5.4 - k, 1.6, 7.6 - k),
                you(0, 2.7 - 0.5 * smooth(marks.press, marks.press + 0.3, t), 0)
            )
            fov = 54
        elseif t < marks.chains + 0.5 then
            -- Behind your bowed head: he stands over you, turns away, and goes up. Then he
            -- only hangs there, and nothing happens.
            local k = smooth(marks.turn, marks.aloft, t)
            local from = you(3 + k * 2, 2.6 + k * 1, -6.5 - k * 6)
            at = CFrame.lookAt(from, him(t, 0, 13.5, 0):Lerp(you(0, 4, 0), 0.12 * (1 - k)))
            fov = FIELD_OF_VIEW - 14 * k - 5 * smooth(marks.aloft, marks.chains, t)
        elseif t < marks.tear - 2.6 then
            -- Out in the air behind him, as one chain after another takes hold of his back.
            local k = smooth(marks.chains + 0.5, marks.tear - 2.6, t)
            at = CFrame.lookAt(him(t, -17 + k * 9, 9 + k * 6, -29 + k * 5), him(t, 0, 14.5, 0))
        elseif t < marks.tear - 0.35 then
            -- Close by his head from the side: it goes back as they pull, and his fingers
            -- twitch.
            local k = smooth(marks.tear - 2.6, marks.tear - 0.35, t)
            local by = head() + spot:VectorToWorldSpace(Vector3.new(11 - k * 2.2, -1.6, 5 + k * 1.5))
            at = CFrame.lookAt(by, head() + Vector3.new(0, 0.2, 0))
            fov = 48 - 6 * k
        elseif t < marks.spread - 0.9 then
            -- His back again, near: the feathers come out of it one at a time.
            local k = smooth(marks.tear - 0.35, marks.spread - 0.9, t)
            at = CFrame.lookAt(him(t, 9 - k * 14, 20 - k * 5, -23 - k * 17), him(t, 0, 16, 0))
            fov = 60
        elseif t < marks.face + 0.2 then
            -- Low and far off: all of them open at once.
            local k = smooth(marks.spread - 0.9, marks.face + 0.2, t)
            at = CFrame.lookAt(him(t, 5, 3 - k * 2, -46 - k * 5), him(t, 0, 16, 0))
        elseif t < marks.hood - 0.3 then
            -- He turns round to you, slowly, and comes nearer.
            local k = smooth(marks.face + 0.2, marks.hood - 0.3, t)
            at = CFrame.lookAt(him(t, 6 - k * 4, 11 + k * 3, -47 + k * 19), him(t, 0, 16.5, 0))
            fov = 60 - 6 * k
        elseif t < marks.split - 1.9 then
            -- Into the dark of his hood, nearer and nearer, until something opens its eyes.
            local k = smooth(marks.hood - 0.3, marks.eyes - 0.1, t)
            local back = smooth(marks.eyes, marks.eyes + 0.25, t)
            local near = head()
                + spot:VectorToWorldSpace(Vector3.new(-3 + k * 2.8, -0.8 + k * 0.7, -11 + k * 4.6 - back * 1.6))
            at = CFrame.lookAt(near, head())
            fov = 56 - 8 * k
        elseif t < marks.wake - 0.7 then
            -- The scythe held level, and broken; the glass grows out of its halves.
            local k = smooth(marks.split - 1.9, marks.wake - 0.7, t)
            local wide = smooth(marks.split, marks.grown, t)
            at = CFrame.lookAt(him(t, 6 - k * 5, 10, -27 - wide * 12), him(t, 0, 14.5, 0))
        elseif t < marks.reveal then
            -- From under him as he spreads his arms, and behind him, one finger after
            -- another.
            local k = smooth(marks.wake - 0.7, marks.reveal, t)
            at = CFrame.lookAt(him(t, -2, -5, -30 - k * 14), him(t, 0, 22 + k * 6, 0))
            fov = FIELD_OF_VIEW + 4 * k
        else
            -- All the way back past you to the door, and all of the hand.
            local out = 1 - (1 - math.clamp((t - marks.reveal) / 2.6, 0, 1)) ^ 3
            local drift = smooth(marks.reveal + 1.2, marks.dive + 0.5, t)
            local from = him(marks.reveal, -2, -5, -44):Lerp(spot * (FAR + Vector3.new(drift * 5, 0, -drift * 6)), out)
            local aim = him(marks.reveal, 0, 28, 0):Lerp(field(0, 96, 80), out)
            at = CFrame.lookAt(from, aim)
            fov = FIELD_OF_VIEW + 4 + 4 * out
            -- And in again behind you for the fight.
            local back = smooth(marks.dive, scene.seconds - 0.1, t)
            if back > 0 then
                local behind = CFrame.lookAt(you(0, 7.5, -12.5), him(t, 0, 12, 0))
                at = at:Lerp(behind, back)
                fov += (FIELD_OF_VIEW - fov) * back
            end
        end
        shot.camera.FieldOfView = fov
        return at
    end)
    reveal()

    local finished = shot:wait(scene.seconds - elapsed())
    acting:Disconnect()
    act.holds = nil
    grit.Enabled = false
    hideOthers(false)
    shot.camera.FieldOfView = FIELD_OF_VIEW
    if root.Parent ~= nil then
        root.CFrame = homeFrame
    end
    if not finished then
        SwordAnimation.stop(character)
        local hide = BossScenes.hideLine
        if hide ~= nil then
            hide()
        end
        onSkip()
    end
    shot:finish()
    PlayerControls.setEnabled(true)
end

return WardenChangeFilm
