--!strict

--[[
    Echo following you (M4, docs 18-Echo.md). It flies at your shoulder as you go, a little
    behind you, and when you stop it comes down and sits on it, looking about.

    Kevin's calls (26 Dec 2026): it occasionally tilts its head, and you can interact with it,
    but it only makes owl noises and nothing more. And when it feels something hidden near by
    (client EchoFinds) it looks that way, hoots, and sends a small light there.

    Every player whose Echo is awake has the attribute "Echo", set by the server
    (SanctuaryService), and every screen draws every owl for itself: nothing about how it moves
    is sent. It does not fight, and nothing hits it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoMoves = require(Shared:WaitForChild("World"):WaitForChild("EchoMoves"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local Cinematic = require(script.Parent.Cinematic)
local EchoBody = require(script.Parent.EchoBody)
local EchoLight = require(script.Parent.EchoLight)
local SoundPlayer = require(script.Parent.SoundPlayer)

local ATTRIBUTE = "Echo"
-- Where it flies: to your left, over the middle of you, and behind (studs).
local BESIDE = Vector3.new(-2.3, 1.5, 1.9)
-- How hard it keeps to its place (more is stiffer), and how much of your speed it matches.
local HOLDS, MATCHES = 4.6, 0.86
-- Further away than this it is simply there again (you have been moved).
local LOST = 70
-- You have stopped below this speed (studs a second), and it sits down after this long.
local STOPPED, SETTLES = 1.5, 2.2
local LANDS, LEAVES = 0.7, 0.3
-- Beats of its wings in a second: hovering, and for each stud a second it flies.
local BEATS, BEATS_MORE = 2.3, 0.07
-- How fast it turns to where it flies.
local TURNS = 7
-- What it does when you talk to it: it looks at you, tips its head, and holds.
local TIPS_AFTER, HOLDS_LOOK, SNAP = 0.4, 2.6, 0.2
local SAYS_AFTER, ASK_AGAIN = 0.55, 0.9
-- When it feels something, it looks there for this long, and sends its light this long after.
local POINTS, LIGHT_AFTER = 2.4, 0.45
-- Nearer to the camera than this it would only be in the way.
local TOO_NEAR = 1.7
-- The prompt shows this long after it has sat down, and only the first few times.
local PROMPT_SECONDS, PROMPT_TIMES = 7, 6
local KEY, BUTTON = Enum.KeyCode.H, Enum.KeyCode.DPadDown
-- How near to it a tap has to be (pixels, at least).
local TAP = 34

local EchoFollow = {}

type Bird = {
    echo: EchoBody.Body,
    seed: number,
    at: Vector3,
    moving: Vector3,
    facing: number,
    beats: number,
    -- How far it has sat down (0 to 1), and since when you have been standing still.
    sat: number,
    stillSince: number?,
    satAt: number,
    -- When you last talked to it, and how often you have.
    greetedAt: number,
    greeted: number,
    said: boolean,
    -- What it feels, since when, and whether its light is on the way there.
    feels: Vector3?,
    feltAt: number,
    sent: boolean,
}

local birds: { [Player]: Bird } = {}
local folder: Folder? = nil
local prompt: ProximityPrompt? = nil
local promptShown = 0

local function smooth(x: number): number
    local k = math.clamp(x, 0, 1)
    return k * k * (3 - 2 * k)
end

local function partIn(character: Model, name: string): BasePart?
    local found = character:FindFirstChild(name)
    if found ~= nil and found:IsA("BasePart") then
        return found
    end
    return nil
end

-- Where its feet go on a player's left shoulder, facing the way they face.
function EchoFollow.shoulder(character: Model): CFrame?
    local torso = partIn(character, "UpperTorso") or partIn(character, "Torso")
    if torso == nil then
        return nil
    end
    local arm = partIn(character, "LeftUpperArm") or partIn(character, "Left Arm")
    local wide = if arm ~= nil then arm.Size.X else 1
    local top = torso.CFrame * Vector3.new(-(torso.Size.X / 2 + wide * 0.32), torso.Size.Y / 2 - 0.06, 0)
    local look = torso.CFrame.LookVector
    return CFrame.new(top) * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
end

local function remove(player: Player)
    local bird = birds[player]
    if bird ~= nil then
        birds[player] = nil
        EchoBody.destroy(bird.echo)
    end
end

local function home(): Folder
    local existing = folder
    if existing ~= nil then
        return existing
    end
    local made = Instance.new("Folder")
    made.Name = "Echoes"
    made.Parent = workspace
    folder = made
    return made
end

local function add(player: Player, at: Vector3, facing: number): Bird
    local bird: Bird = {
        echo = EchoBody.build(home()),
        seed = 1 + player.UserId % 997,
        at = at,
        moving = Vector3.zero,
        facing = facing,
        beats = 0,
        sat = 0,
        stillSince = nil,
        satAt = 0,
        greetedAt = -math.huge,
        greeted = 0,
        said = true,
        feels = nil,
        feltAt = -math.huge,
        sent = true,
    }
    birds[player] = bird
    return bird
end

-- Where its head goes: about by itself; and at your screen, and right over, when you have
-- just talked to it.
local function lookOf(bird: Bird, clock: number, feet: CFrame): EchoMoves.Look
    local idle = EchoMoves.idle(clock, bird.seed)
    local since = os.clock() - bird.greetedAt
    if since > HOLDS_LOOK + SNAP then
        return idle
    end
    local camera = workspace.CurrentCamera
    local you: EchoMoves.Look = { yaw = 0, pitch = 0, roll = 0 }
    if camera ~= nil then
        local to = feet:PointToObjectSpace(camera.CFrame.Position)
        you = EchoMoves.at(to.X, to.Y - 1.2, to.Z)
    end
    local tilt = EchoMoves.tilt(bird.seed, bird.greeted)
    local tipped = EchoMoves.within({ yaw = you.yaw, pitch = you.pitch, roll = tilt.roll })
    local look = EchoMoves.blend(idle, you, smooth(since / SNAP))
    look = EchoMoves.blend(look, tipped, smooth((since - TIPS_AFTER) / SNAP))
    return EchoMoves.blend(look, idle, smooth((since - HOLDS_LOOK) / SNAP))
end

local function update(player: Player, dt: number)
    local character = player.Character
    local root = if character ~= nil then partIn(character, "HumanoidRootPart") else nil
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if
        player:GetAttribute(ATTRIBUTE) ~= true
        or character == nil
        or root == nil
        or humanoid == nil
        or humanoid.Health <= 0
    then
        remove(player)
        return
    end
    local now = os.clock()
    local look = root.CFrame.LookVector
    local yaw = math.atan2(-look.X, -look.Z)
    local place = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0) * BESIDE
    local bird = birds[player] or add(player, place, yaw)
    if (bird.at - place).Magnitude > LOST then
        bird.at, bird.moving, bird.facing, bird.sat = place, Vector3.zero, yaw, 0
    end

    -- Down on your shoulder once you have stood still for a moment, and off it as you go.
    local speed = root.AssemblyLinearVelocity
    if speed.Magnitude > STOPPED then
        bird.stillSince = nil
    elseif bird.stillSince == nil then
        bird.stillSince = now
    end
    local since = bird.stillSince
    local shoulder = EchoFollow.shoulder(character)
    local down = since ~= nil and now - since > SETTLES and shoulder ~= nil
    local before = bird.sat
    bird.sat = math.clamp(before + dt / (if down then LANDS else -LEAVES), 0, 1)
    if bird.sat >= 1 and before < 1 then
        bird.satAt = now
    end

    -- Its own flight, pulled to its place beside you.
    place += Vector3.yAxis * (0.16 * math.sin(now * 2.2 + bird.seed))
    local pull = (place - bird.at) * (HOLDS * HOLDS) - (bird.moving - speed * MATCHES) * (2 * HOLDS)
    bird.moving += pull * math.min(dt, 1 / 20)
    bird.at += bird.moving * math.min(dt, 1 / 20)
    local flat = Vector3.new(bird.moving.X, 0, bird.moving.Z)
    local toward = if flat.Magnitude > 3 then math.atan2(-flat.X, -flat.Z) else yaw
    local turn = (toward - bird.facing + math.pi) % (2 * math.pi) - math.pi
    bird.facing += turn * math.min(dt * TURNS, 1)
    bird.beats += dt * (BEATS + BEATS_MORE * flat.Magnitude)

    local sat = smooth(bird.sat)
    local feet = CFrame.new(bird.at) * CFrame.Angles(0, bird.facing, 0)
    if shoulder ~= nil and sat > 0 then
        -- Up a little and down onto it.
        feet = feet:Lerp(shoulder, sat) + Vector3.yAxis * (0.7 * math.sin(math.pi * sat))
        if sat >= 1 then
            bird.at, bird.moving, bird.facing = shoulder.Position, speed, yaw
        end
    end
    local pose = EchoBody.idle(workspace:GetServerTimeNow() % 100000, bird.seed)
    pose.flight = 1 - smooth((sat - 0.45) / 0.4)
    pose.openL = 1 - smooth((sat - 0.6) / 0.4)
    pose.openR = 1 - smooth((sat - 0.68) / 0.32)
    if pose.flight > 0.5 then
        -- In the air it only looks where it is going, and now and then to the side.
        pose.head = EchoMoves.blend(pose.head, { yaw = 0, pitch = 0, roll = 0 }, 0.6)
    end
    pose.head = EchoMoves.blend(pose.head, lookOf(bird, workspace:GetServerTimeNow() % 100000, feet), sat)
    local feels, felt = bird.feels, now - bird.feltAt
    if feels ~= nil and felt < POINTS + SNAP then
        local to = feet:PointToObjectSpace(feels)
        local there = EchoMoves.at(to.X, to.Y - 1.2, to.Z)
        pose.head = EchoMoves.blend(pose.head, there, smooth(felt / SNAP) * (1 - smooth((felt - POINTS) / SNAP)))
        -- Its light comes up as it does.
        pose.core = math.max(pose.core, 1 + 1.2 * math.sin(math.pi * math.clamp(felt / POINTS, 0, 1)))
        if not bird.sent and felt > LIGHT_AFTER then
            bird.sent = true
            EchoLight.send(bird.echo.core.Position, feels)
        end
    end
    if not bird.said and now - bird.greetedAt > SAYS_AFTER then
        bird.said = true
        SoundPlayer.play(Sfx.echo.hello, bird.echo.core)
    end
    EchoBody.place(bird.echo, feet, pose, { beats = bird.beats, much = 1 - sat })

    -- Out of the way of scenes, and of your eyes.
    local camera = workspace.CurrentCamera
    local near = camera ~= nil and (camera.CFrame.Position - feet.Position - Vector3.yAxis * 0.8).Magnitude < TOO_NEAR
    EchoBody.show(bird.echo, if near or Cinematic.isPlaying() then 0 else 1)
end

-- You talk to your owl: it looks at you, tips its head over, and has something to say.
function EchoFollow.greet()
    local bird = birds[Players.LocalPlayer]
    if bird == nil or Cinematic.isPlaying() or os.clock() - bird.greetedAt < ASK_AGAIN then
        return
    end
    bird.greetedAt = os.clock()
    bird.greeted += 1
    bird.said = false
end

-- Your owl feels something hidden there: it looks that way, hoots, and sends a light.
function EchoFollow.feel(at: Vector3)
    local bird = birds[Players.LocalPlayer]
    if bird == nil then
        return
    end
    bird.feels, bird.feltAt, bird.sent = at, os.clock(), false
    SoundPlayer.play(Sfx.echo.hoot, bird.echo.core, 0.6)
end

-- Yours is already sitting on your shoulder (at the end of the scene that woke it).
function EchoFollow.settle()
    local player = Players.LocalPlayer
    local character = player.Character
    local shoulder = if character ~= nil then EchoFollow.shoulder(character) else nil
    if shoulder == nil then
        return
    end
    local look = shoulder.LookVector
    local facing = math.atan2(-look.X, -look.Z)
    local bird = birds[player] or add(player, shoulder.Position, facing)
    bird.at, bird.moving, bird.facing = shoulder.Position, Vector3.zero, facing
    bird.sat, bird.stillSince, bird.satAt = 1, os.clock() - SETTLES - 1, os.clock()
end

local function updatePrompt()
    local bird = birds[Players.LocalPlayer]
    local existing = prompt
    if bird == nil then
        if existing ~= nil then
            existing:Destroy()
            prompt = nil
        end
        return
    end
    if existing == nil or existing.Parent ~= bird.echo.core then
        if existing ~= nil then
            existing:Destroy()
        end
        local made = Instance.new("ProximityPrompt")
        made.Name = "EchoPrompt"
        made.ActionText = "Talk to it"
        made.ObjectText = "Echo"
        made.KeyboardKeyCode = KEY
        made.GamepadKeyCode = BUTTON
        made.MaxActivationDistance = 10
        made.RequiresLineOfSight = false
        made.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
        made.Enabled = false
        made.Triggered:Connect(EchoFollow.greet)
        made.Parent = bird.echo.core
        prompt = made
        existing = made
    end
    local wanted = bird.sat >= 1
        and os.clock() - bird.satAt < PROMPT_SECONDS
        and promptShown <= PROMPT_TIMES
        and not Cinematic.isPlaying()
    if existing ~= nil and existing.Enabled ~= wanted then
        promptShown += if wanted then 1 else 0
        existing.Enabled = wanted
    end
end

-- On a touch screen, tapping the owl itself does it too.
local function onTap(x: number, y: number)
    local bird, camera = birds[Players.LocalPlayer], workspace.CurrentCamera
    if bird == nil or camera == nil or bird.echo.shown <= 0 then
        return
    end
    local middle = bird.echo.looks.Position
    local on, there = camera:WorldToViewportPoint(middle)
    local above = camera:WorldToViewportPoint(middle + camera.CFrame.UpVector)
    local inset = GuiService:GetGuiInset()
    local away = (Vector2.new(x, y + inset.Y) - Vector2.new(on.X, on.Y)).Magnitude
    if there and away < math.max(TAP, math.abs(on.Y - above.Y)) then
        EchoFollow.greet()
    end
end

function EchoFollow.start()
    RunService.Heartbeat:Connect(function(dt: number)
        for _, player in Players:GetPlayers() do
            update(player, dt)
        end
        updatePrompt()
    end)
    Players.PlayerRemoving:Connect(remove)
    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if processed then
            return
        end
        if input.KeyCode == KEY or input.KeyCode == BUTTON then
            EchoFollow.greet()
        elseif input.UserInputType == Enum.UserInputType.Touch then
            onTap(input.Position.X, input.Position.Y)
        end
    end)
end

return EchoFollow
