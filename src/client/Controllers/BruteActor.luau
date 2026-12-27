--!strict

--[[
    A big boss of the dungeon on this screen (docs 20-Dungeon.md, step 8). The server moves an unseen
    block and says what it is doing (server Boss/Brute); this draws it there, smoothly, with
    everything that goes with a blow: the mark where it will come down, dust and shaken ground, the
    light its weapon leaves. What it looks like and how it moves is its Look (KingActor,
    SentinelActor).

    When it has been beaten it goes dark and stays where it fell until you are gone.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BruteFight = require(Shared:WaitForChild("Combat"):WaitForChild("BruteFight"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local EnemyFxController = require(script.Parent.EnemyFxController)
local JointBody = require(script.Parent.JointBody)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- How fast this screen's boss catches up with the server's (a share a second), as it goes about
-- and in a blow, and how fast it turns with it.
local FOLLOW_RATE, BLOW_RATE, TURN_RATE = 26, 70, 18
local SNAP_DISTANCE = 45
-- What is alight in it: how fast it flares up and dies down (a share a second), and how brightly
-- it lights the floor.
local GLOW_RATE, LAMP_BRIGHT, LAMP_RANGE = 7, 1.5, 18
-- One that lies on the floor can be seen from this far; then it is gone.
local SEEN = 300
-- A big landing shakes the room, a small one only throws up dust (studs).
local BIG = 9
-- When it is as good as down after it was beaten, when what burns in it is out, and when nothing
-- moves any more (seconds).
local DOWN_AFTER, OUT_AFTER, STILL_AFTER = 1, 2.4, 3
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

export type Frames = { [string]: CFrame }
export type Key = { [string]: number }

export type Doing = {
    move: string,
    step: number,
    -- Empty between two moves.
    stage: string,
    how: BruteFight.Step?,
    at: number,
    since: number,
    seconds: number,
    -- How far through the stage it is, 0 to 1.
    through: number,
}

export type Sounds = {
    wakes: Sfx.Sound,
    roars: Sfx.Sound,
    draws: Sfx.Sound,
    swings: Sfx.Sound,
    lands: Sfx.Sound,
    crashes: Sfx.Sound,
    slides: Sfx.Sound,
    struck: Sfx.Sound,
    falls: Sfx.Sound,
}

-- Light that a joint leaves behind it: between two points of it (in studs of the usual size).
export type Streak = { joint: string, from: Vector3, to: Vector3, seconds: number }

export type Actor = {
    model: Model,
    look: Look,
    body: JointBody.Body,
    aim: Part,
    size: number,
    -- Where it is, on the floor (or over it, in a leap).
    ground: CFrame,
    -- (World, smoothed.)
    velocity: Vector3,
    key: Key,
    -- What its Look keeps for itself.
    own: any,
    -- Which stage of which step is under way, by when it began.
    stageAt: number,
    cameAt: number,
    glow: number,
    -- (The rest is only of interest here.)
    lead: CFrame,
    stands: Part,
    lamp: PointLight,
    sparks: ParticleEmitter,
    trails: { Trail },
    markAt: number,
    hasLanded: boolean,
    hasRoared: boolean,
    health: number,
    overAt: number?,
    hasFallen: boolean,
}

export type Look = {
    fight: BruteFight.Fight,
    rig: JointBody.Rig,
    sounds: Sounds,
    -- What burns in it.
    fire: Color3,
    streaks: { Streak },
    -- It is in your way: how big it is, and how near its middle you have to be to walk out of it.
    stands: Vector3,
    inside: number,
    -- It stays asleep for so long before it wakes (seconds).
    asleepFor: number,
    asleep: Key,
    wakes: Key,
    ready: Key,
    beaten: Key,
    -- How it goes about, when that isn't always the same.
    stance: ((actor: Actor) -> Key)?,
    new: (small: CFrame) -> any,
    -- Its shape in the middle of a move.
    at: (id: string, index: number, stage: string, k: number) -> Key,
    -- How fast its shape follows that (a share a second), and between two moves.
    keyRate: number,
    restRate: number,
    -- Works out its joints, in its own frame and for one of the usual size. `small`: where it is,
    -- divided by its size, like the floor.
    solve: (actor: Actor, small: CFrame, floor: number, dt: number) -> Frames,
    -- A stage has begun, and what happens in the middle of one.
    onStage: ((actor: Actor, now: Doing) -> ())?,
    during: ((actor: Actor, now: Doing, frames: Frames) -> ())?,
    -- Which of its streaks are alight in this blow.
    lights: (how: BruteFight.Step, index: number) -> boolean,
}

local BruteActor = {}

local actors: { [Model]: Actor } = {}
local connection: RBXScriptConnection? = nil

local function numberOf(model: Model, name: string, default: number): number
    local value = model:GetAttribute(name)
    return if type(value) == "number" then value else default
end
BruteActor.numberOf = numberOf

local function textOf(model: Model, name: string): string
    local value = model:GetAttribute(name)
    return if type(value) == "string" then value else ""
end

-- (What goes all the way round takes the short way back.)
local ROUND: { [string]: boolean } = { spin = true, yaw = true }

local function mix(a: Key, b: Key, k: number): Key
    local made: Key = {}
    for name, value in a do
        local off = b[name] - value
        made[name] = value + (if ROUND[name] then (off + 180) % 360 - 180 else off) * k
    end
    return made
end

local function placeOf(model: Model): CFrame?
    local root = model.PrimaryPart
    return if root ~= nil then root.CFrame * CFrame.new(0, -numberOf(model, "RootHeight", 5), 0) else nil
end

local function doing(actor: Actor): Doing
    local model = actor.model
    local at, seconds = numberOf(model, "MoveAt", 0), math.max(numberOf(model, "MoveSeconds", 1), 0.01)
    local since = math.max(0, workspace:GetServerTimeNow() - at)
    local move, stage, index = textOf(model, "Move"), textOf(model, "MoveStage"), numberOf(model, "MoveStep", 0)
    local how = BruteFight.stepOf(actor.look.fight, move, index)
    return {
        move = move,
        step = index,
        stage = if how ~= nil then stage else "",
        how = how,
        at = at,
        since = since,
        seconds = seconds,
        through = math.clamp(since / seconds, 0, 1),
    }
end

local function follow(from: CFrame, to: CFrame, dt: number, rate: number): CFrame
    local at = from.Position:Lerp(to.Position, 1 - math.exp(-dt * rate))
    return from.Rotation:Lerp(to.Rotation, 1 - math.exp(-dt * TURN_RATE)) + at
end

local function moveTo(actor: Actor, goal: CFrame, now: Doing, dt: number)
    local before = actor.ground.Position
    if (goal.Position - before).Magnitude > SNAP_DISTANCE then
        actor.ground, actor.lead, actor.velocity = goal, goal, Vector3.zero
        return
    end
    local how = now.how
    local isBlow = now.stage == "Strike"
    local rate = if isBlow then BLOW_RATE else FOLLOW_RATE
    actor.lead = follow(actor.lead, goal, dt, rate)
    actor.ground = follow(actor.ground, actor.lead, dt, rate)
    if isBlow and how ~= nil and how.kind == "Leap" then
        -- Up and down it goes by the clock.
        local high = BruteFight.heightAt(actor.look.fight.high * actor.size, now.through)
        local up = Vector3.yAxis * (numberOf(actor.model, "Floor", 0) + high - actor.ground.Position.Y)
        actor.ground += up
        actor.lead += up
    end
    local moved = (actor.ground.Position - before) / math.max(dt, 1 / 240)
    actor.velocity = actor.velocity:Lerp(moved, 1 - math.exp(-dt * 12))
end

-- Shows where it comes down as soon as the server has said so.
local function showMark(actor: Actor)
    local at = numberOf(actor.model, "MarkAt", 0)
    if at == actor.markAt then
        return
    end
    actor.markAt = at
    local mark = actor.model:GetAttribute("Mark")
    local left = at + numberOf(actor.model, "MarkSeconds", 0) - workspace:GetServerTimeNow()
    if typeof(mark) == "Vector3" and left > 0.05 then
        EnemyFxController.slamWarning(mark, left, numberOf(actor.model, "MarkRadius", 8))
    end
end

local function onLanded(actor: Actor)
    local mark = actor.model:GetAttribute("Mark")
    local radius = numberOf(actor.model, "MarkRadius", 8)
    if typeof(mark) ~= "Vector3" then
        return
    end
    SoundPlayer.play(actor.look.sounds.lands, mark)
    if radius > BIG * actor.size then
        SoundPlayer.play(actor.look.sounds.crashes, mark)
        EnemyFxController.shockwave(mark, radius)
    else
        EnemyFxController.dust(mark, 14, radius * 2, 1.6)
        EnemyFxController.shake(0.35, 0.25)
    end
end

local function onStage(actor: Actor, now: Doing)
    actor.hasLanded = false
    local how, sounds = now.how, actor.look.sounds
    if how == nil then
        return
    end
    local kind = how.kind
    if now.stage == "Tell" then
        SoundPlayer.play(sounds.draws, actor.aim)
        if kind == "Leap" or kind == "Slide" or kind == "Call" then
            SoundPlayer.play(sounds.roars, actor.aim)
        end
    elseif now.stage == "Strike" then
        local at = actor.ground.Position
        if kind == "Sweep" or kind == "Thrust" then
            SoundPlayer.play(sounds.swings, actor.aim)
            EnemyFxController.dust(at, 8, 14, 1.3)
        elseif kind == "Slide" then
            SoundPlayer.play(sounds.slides, actor.aim)
            EnemyFxController.dust(at, 18, 18, 1.8)
            EnemyFxController.shake(0.3, 0.4)
        elseif kind == "Leap" then
            SoundPlayer.play(sounds.swings, actor.aim, 1, 0.8)
            EnemyFxController.dust(at, 24, 18, 2)
        elseif kind == "Slam" then
            SoundPlayer.play(sounds.swings, actor.aim, 0.7, 1.2)
        end
    end
    local more = actor.look.onStage
    if more ~= nil then
        more(actor, now)
    end
end

local function draw(actor: Actor, dt: number): Frames
    local size = actor.size
    -- (All of it is worked out for a body of the usual size.)
    local small = actor.ground.Rotation + actor.ground.Position / size
    local floor = numberOf(actor.model, "Floor", actor.ground.Position.Y) / size
    local frames = actor.look.solve(actor, small, floor, dt)
    JointBody.pose(actor.body, actor.ground, frames)
    return frames
end

local function light(actor: Actor, goal: number, dt: number)
    actor.glow += (goal - actor.glow) * (1 - math.exp(-dt * GLOW_RATE))
    JointBody.glow(actor.body, actor.glow)
    actor.lamp.Brightness = actor.glow * LAMP_BRIGHT
end

local function goOver(actor: Actor)
    actor.overAt = os.clock()
    -- (The server's model is gone in a moment.)
    actor.body.model.Parent = workspace
    actor.aim.Parent = workspace
    actor.stands:Destroy()
    actor.sparks.Enabled = false
    for _, trail in actor.trails do
        trail.Enabled = false
    end
    SoundPlayer.play(actor.look.sounds.falls, actor.aim)
end

-- It stays there, dark, until nobody sees it any more.
local function leaveThere(actor: Actor)
    actors[actor.model] = nil
    actor.aim:Destroy()
    local left, at = actor.body.model, actor.ground.Position
    task.spawn(function()
        repeat
            task.wait(1)
            local camera = workspace.CurrentCamera
        until camera == nil or (camera.CFrame.Position - at).Magnitude > SEEN
        left:Destroy()
    end)
end

-- Beaten: up once more, and down, and what burns in it goes out.
local function updateOver(actor: Actor, dt: number, since: number)
    local look = actor.look
    local isUp = since < DOWN_AFTER / 2
    local shape = if isUp then look.wakes else look.beaten
    actor.key = mix(actor.key, shape, 1 - math.exp(-dt * (if isUp then 6 else 5)))
    actor.velocity = Vector3.zero
    if since > DOWN_AFTER and not actor.hasFallen then
        actor.hasFallen = true
        local at = actor.ground.Position
        SoundPlayer.play(look.sounds.lands, at)
        SoundPlayer.play(look.sounds.crashes, at)
        EnemyFxController.dust(at + actor.ground.LookVector * 4 * actor.size, 34, 16, 2.4)
        EnemyFxController.shake(0.6, 0.5)
    end
    local left = math.max(0, 1.6 * (1 - since / OUT_AFTER)) * (0.8 + 0.2 * math.sin(since * 31))
    light(actor, if since > OUT_AFTER then 0 else left, dt * 4)
    draw(actor, dt)
    if since > STILL_AFTER then
        leaveThere(actor)
    end
end

-- It is in your way, but never in the middle of a blow, or with you in the middle of it.
local function standThere(actor: Actor, isBlow: boolean)
    local at = actor.ground * CFrame.new(0, actor.stands.Size.Y / 2, 0)
    actor.stands.CFrame = at
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local isInside = false
    if root ~= nil and root:IsA("BasePart") then
        local offset = root.Position - at.Position
        isInside = Vector3.new(offset.X, 0, offset.Z).Magnitude < actor.look.inside * actor.size
    end
    actor.stands.CanCollide = not isBlow and not isInside
end

local function shapeOf(actor: Actor, now: Doing, state: string): Key
    local look = actor.look
    if now.stage ~= "" then
        return look.at(now.move, now.step, now.stage, now.through)
    elseif state ~= "Awaken" and state ~= "Idle" then
        return if look.stance ~= nil then look.stance(actor) else look.ready
    elseif os.clock() - actor.cameAt < look.asleepFor then
        return look.asleep
    end
    if not actor.hasRoared then
        actor.hasRoared = true
        SoundPlayer.play(look.sounds.roars, actor.aim)
        EnemyFxController.shake(0.3, 0.8)
    end
    return look.wakes
end

local function remove(actor: Actor)
    actors[actor.model] = nil
    actor.body.model:Destroy()
    actor.aim:Destroy()
    actor.stands:Destroy()
end

local function update(actor: Actor, dt: number)
    local model, look = actor.model, actor.look
    if model.Parent == nil and actor.overAt == nil then
        remove(actor)
        return
    end
    local now = doing(actor)
    local goal = placeOf(model)
    if goal ~= nil and model.Parent ~= nil then
        moveTo(actor, goal, now, dt)
    end
    actor.aim.CFrame = actor.ground * CFrame.new(0, actor.aim.Size.Y / 2, 0)
    local state = textOf(model, "State")
    if state == "Defeated" and actor.overAt == nil then
        goOver(actor)
    end
    local overAt = actor.overAt
    if overAt ~= nil then
        updateOver(actor, dt, os.clock() - overAt)
        return
    end

    local health = numberOf(model, "Health", 1)
    if health < actor.health then
        SoundPlayer.play(look.sounds.struck, actor.aim)
    end
    actor.health = health
    if now.at ~= actor.stageAt then
        actor.stageAt = now.at
        if now.stage ~= "" then
            onStage(actor, now)
        end
    end
    showMark(actor)
    local shape = shapeOf(actor, now, state)
    local rate = if now.stage ~= "" then look.keyRate else look.restRate
    actor.key = mix(actor.key, shape, 1 - math.exp(-dt * rate))
    local frames = draw(actor, dt)

    local how = now.how
    local isBlow = now.stage == "Strike" and how ~= nil
    if isBlow and how ~= nil then
        local lands = BruteFight.landsAt(how.kind)
        if lands ~= nil and not actor.hasLanded and now.through >= lands then
            actor.hasLanded = true
            onLanded(actor)
        end
    end
    if look.during ~= nil then
        look.during(actor, now, frames)
    end
    standThere(actor, isBlow)
    light(actor, if now.stage == "Tell" then 1 + now.through elseif isBlow then 2 else 1, dt)
    actor.sparks.Enabled = isBlow and how ~= nil and how.kind == "Slide" and now.through < 0.85
    for i, trail in actor.trails do
        trail.Enabled = isBlow and how ~= nil and look.lights(how, i)
    end
end

-- The light a weapon or a fist leaves behind it.
local function trailOf(look: Look, body: JointBody.Body, streak: Streak): Trail?
    for _, piece in body.pieces do
        if piece.joint == streak.joint and not piece.glows then
            local ends: { Attachment } = {}
            for _, at in { streak.from, streak.to } do
                local made = Instance.new("Attachment")
                made.Position = piece.rest:PointToObjectSpace(at * body.size)
                made.Parent = piece.part
                table.insert(ends, made)
            end
            local trail = Instance.new("Trail")
            trail.Attachment0, trail.Attachment1 = ends[1], ends[2]
            trail.Color = ColorSequence.new(look.fire:Lerp(Color3.new(1, 1, 1), 0.5), look.fire)
            trail.Transparency = NumberSequence.new(0.45, 1)
            trail.WidthScale = NumberSequence.new(1, 0.4)
            trail.LightEmission = 0.6
            trail.LightInfluence = 0.2
            trail.Lifetime = streak.seconds
            trail.MinLength = 0.2
            trail.Enabled = false
            trail.Parent = piece.part
            return trail
        end
    end
    return nil
end

-- Sparks off the floor as it slides over it.
local function sparksOf(aim: Part, size: number): ParticleEmitter
    local under = Instance.new("Attachment")
    under.Position = Vector3.new(0, 0.2 * size - aim.Size.Y / 2, 1.5 * size)
    under.Parent = aim
    local sparks = Instance.new("ParticleEmitter")
    sparks.Texture = SPARK
    sparks.Color = ColorSequence.new(Color3.fromHex("#FFD9A0"), Color3.fromHex("#FF8A2C"))
    sparks.LightEmission = 1
    sparks.LightInfluence = 0
    sparks.Size = NumberSequence.new(0.7, 0)
    sparks.Lifetime = NumberRange.new(0.3, 0.7)
    sparks.Speed = NumberRange.new(12, 26)
    sparks.SpreadAngle = Vector2.new(70, 70)
    sparks.Acceleration = Vector3.new(0, -50, 0)
    sparks.EmissionDirection = Enum.NormalId.Top
    sparks.Rate = 130 * SkyParts.share()
    sparks.Enabled = false
    sparks.Parent = under
    return sparks
end

local function add(instance: Instance, look: Look)
    if
        not instance:IsA("Model")
        or actors[instance] ~= nil
        or instance:GetAttribute("EnemyType") ~= look.fight.kind
        or instance.PrimaryPart == nil and instance:WaitForChild("HumanoidRootPart", 5) == nil
    then
        return
    end
    local model = instance
    local ground = placeOf(model)
    if ground == nil then
        return
    end
    local size = numberOf(model, "Size", 1)
    local body = JointBody.build(look.rig, model, size)
    local aim = SkyParts.quiet("Aim", Vector3.new(5, look.fight.tall, 5) * size, ground, model)
    local lamp = Instance.new("PointLight")
    lamp.Color = look.fire
    lamp.Range = LAMP_RANGE * size
    lamp.Shadows = false
    lamp.Parent = aim
    local trails: { Trail } = {}
    for _, streak in look.streaks do
        local trail = trailOf(look, body, streak)
        if trail ~= nil then
            table.insert(trails, trail)
        end
    end
    actors[model] = {
        model = model,
        look = look,
        body = body,
        aim = aim,
        size = size,
        ground = ground,
        velocity = Vector3.zero,
        key = look.asleep,
        own = look.new(ground.Rotation + ground.Position / size),
        stageAt = numberOf(model, "MoveAt", 0),
        cameAt = os.clock(),
        glow = 0,
        lead = ground,
        stands = SkyParts.quiet("Stands", look.stands * size, ground, model),
        lamp = lamp,
        sparks = sparksOf(aim, size),
        trails = trails,
        markAt = numberOf(model, "MarkAt", 0),
        hasLanded = false,
        hasRoared = false,
        health = numberOf(model, "Health", 1),
        overAt = nil,
        hasFallen = false,
    }
    SoundPlayer.play(look.sounds.wakes, ground.Position)
    EnemyFxController.dust(ground.Position, 20, 12, 2)
    if connection == nil then
        connection = RunService.RenderStepped:Connect(function(dt: number)
            for _, actor in table.clone(actors) do
                update(actor, dt)
            end
            if next(actors) == nil and connection ~= nil then
                connection:Disconnect()
                connection = nil
            end
        end)
    end
end

-- Draws every boss of this kind from now on.
function BruteActor.draws(look: Look)
    for _, model in CollectionService:GetTagged("Enemy") do
        task.spawn(add, model, look)
    end
    CollectionService:GetInstanceAddedSignal("Enemy"):Connect(function(instance: Instance)
        add(instance, look)
    end)
end

return BruteActor
