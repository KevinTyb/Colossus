--!strict

--[[
    The Warden in his fight, on this screen (M4, docs 16-Warden-Fight.md). The server only
    moves an unseen block and says what he is doing (WardenFightService); this draws him
    there, smoothly, in the shape of that moment of the move (Config/WardenMoves).

    - He never takes a step: he drifts a hand's breadth over the stone, and only settles
      onto it after an attack, when he is open.
    - One of the fingers over his face opens for each eighth of his health, and the next
      one works loose before it goes.
    - His blade's veins burn up as he draws it back, and it leaves a streak as it cuts.
    - When his lights go out, `dark` tells the field to go dark with him.

    In phase 2 how he looks is WardenStormLook's, and where he flies comes as a path (the
    model's Path attributes) that is followed to the letter: nothing else would keep up
    with him falling out of the clouds.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sfx = require(Config:WaitForChild("Sfx"))
local WardenFight = require(Config:WaitForChild("WardenFight"))
local WardenMoves = require(Config:WaitForChild("WardenMoves"))
local WardenStorm = require(Config:WaitForChild("WardenStorm"))

local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenBody = require(script.Parent.WardenBody)
local WardenFightPose = require(script.Parent.WardenFightPose)
local WardenStormLook = require(script.Parent.WardenStormLook)

-- Which finger over his face opens first, second and so on: no two neighbours in a row.
local FINGER_ORDER: { number } = { 5, 3, 8, 1, 6, 4, 2, 7 }
-- How far open the next one works itself before it goes.
local LOOSE = 0.22
local FINGER_RATE = 2.8
-- How fast the screen's Warden catches up with the server's (a share a second). The
-- server's block moves in small steps: he follows a point that follows it, so his speed
-- never jumps.
local FOLLOW_RATE, TURN_RATE, KEY_RATE = 26, 20, 24
-- Further off than this he is simply put there.
local SNAP_DISTANCE = 14
-- He stays at the end of a path this long, for the server's block to get there too; and
-- how fast he slips onto one from where he was.
local PATH_HOLD, PATH_RATE = 0.25, 12
-- Seconds to go from standing to his fighting stance.
local STANCE_SECONDS = 1.1
local VANISH_SECONDS, RETURN_SECONDS = 0.28, 0.16
-- How high he drifts: at rest between attacks, more at speed, and settled when open.
local FLOAT_REST, FLOAT_SPEED, FLOAT_STRIKE, FLOAT_OPEN = 0.5, 0.6, 0.25, 0.05

local WardenActor = {}

export type Actor = {
    body: WardenBody.Body,
    model: Model,
    -- Where he stands on this screen, and how he is moving (world, smoothed).
    ground: CFrame,
    -- The point between him and the server's block.
    lead: CFrame,
    velocity: Vector3,
    -- Where he is on this screen, for the lock-on to look at.
    aim: Part,
    key: WardenMoves.Key,
    float: number,
    -- How far he has gone over to his fighting stance.
    stance: number,
    fingers: { number },
    heat: number,
    gone: number,
    dark: number,
    health: number,
    hurtAt: number,
    -- When the path he is on began (server time), and how far off it he still is.
    pathAt: number,
    slip: Vector3,
    -- How he looks in phase 2, once he is in it.
    storm: WardenStormLook.Look?,
}

local AIM = "Aim"
local ROOT_SIZE = Vector3.new(5, 14, 5)

local CUTS: { [WardenFight.Kind]: boolean } = { Reap = true, Rise = true, Hook = true, Butt = true, Cleave = true }

local function numberOf(model: Model, name: string, default: number): number
    local value = model:GetAttribute(name)
    return if type(value) == "number" then value else default
end

local function towards(value: number, goal: number, step: number): number
    return value + math.clamp(goal - value, -step, step)
end

local function smooth(k: number): number
    return k * k * (3 - 2 * k)
end

-- Where the server has him, on the ground.
local function placeOf(model: Model): CFrame?
    local root = model.PrimaryPart
    return if root ~= nil then root.CFrame * CFrame.new(0, -numberOf(model, "RootHeight", 8), 0) else nil
end

-- Takes over `body`, standing at `ground`.
function WardenActor.new(body: WardenBody.Body, model: Model, ground: CFrame): Actor
    local old = model:FindFirstChild(AIM)
    if old ~= nil then
        old:Destroy()
    end
    local aim = SkyParts.quiet(AIM, ROOT_SIZE, ground, model)
    return {
        body = body,
        model = model,
        ground = ground,
        lead = ground,
        velocity = Vector3.zero,
        aim = aim,
        key = WardenMoves.Ready,
        float = 0,
        stance = 0,
        fingers = table.create(WardenFight.Fingers, 0),
        heat = 0,
        gone = 0,
        dark = 0,
        health = numberOf(model, "Health", 1),
        hurtAt = 0,
        pathAt = 0,
        slip = Vector3.zero,
        storm = nil,
    }
end

-- Puts him somewhere at once (a cutscene has him, or has just let him go).
function WardenActor.put(actor: Actor, ground: CFrame)
    actor.ground, actor.lead = ground, ground
    actor.velocity = Vector3.zero
    actor.aim.CFrame = ground * CFrame.new(0, numberOf(actor.model, "RootHeight", 8), 0)
end

-- A hit shows on him for a moment.
local function showHurt(actor: Actor)
    local now = os.clock()
    if now - actor.hurtAt < 0.2 then
        return
    end
    actor.hurtAt = now
    SoundPlayer.play(Sfx.warden.struck, actor.aim)
    local highlight = Instance.new("Highlight")
    highlight.FillColor = Color3.fromHex("#F4EBD8")
    highlight.FillTransparency = if GuiService.ReducedMotionEnabled then 0.8 else 0.45
    highlight.OutlineTransparency = 1
    highlight.DepthMode = Enum.HighlightDepthMode.Occluded
    highlight.Parent = actor.body.model
    TweenService:Create(highlight, TweenInfo.new(0.2), { FillTransparency = 1 }):Play()
    task.delay(0.25, function()
        highlight:Destroy()
    end)
end

local function updateFingers(actor: Actor, dt: number, fraction: number, all: boolean)
    local open = WardenFight.fingersOpen(fraction)
    local next = (1 - fraction) * WardenFight.Fingers - open
    for rank, finger in FINGER_ORDER do
        local goal = if all or rank <= open then 1 elseif rank == open + 1 then LOOSE * math.clamp(next, 0, 1) else 0
        actor.fingers[finger] = towards(actor.fingers[finger], goal, dt * FINGER_RATE)
    end
end

local function follow(from: CFrame, to: CFrame, dt: number): CFrame
    local at = from.Position:Lerp(to.Position, 1 - math.exp(-dt * FOLLOW_RATE))
    return from.Rotation:Lerp(to.Rotation, 1 - math.exp(-dt * TURN_RATE)) + at
end

-- Phase 2: everything but where he is.
local function updateStorm(actor: Actor, dt: number)
    local model = actor.model
    local look = actor.storm or WardenStormLook.new()
    actor.storm = look
    local now = workspace:GetServerTimeNow()
    local since = now - numberOf(model, "MoveAt", 0)
    local attack, stage = model:GetAttribute("Move"), model:GetAttribute("MoveStage")
    local beats = WardenStormLook.beats(look)
    WardenStormLook.draw(look, actor.body, actor.ground, actor.velocity, {
        move = if type(attack) == "string" then attack else "",
        step = numberOf(model, "MoveStep", 0),
        stage = if type(stage) == "string" then stage else "",
        through = math.clamp(since / math.max(numberOf(model, "MoveSeconds", 1), 0.01), 0, 1),
    }, actor.gone, actor.fingers, dt)
    if WardenStormLook.beats(look) > beats and actor.gone < 0.5 then
        SoundPlayer.play(Sfx.warden.flap, actor.aim, 1 + 2 * look.effort)
    end
    actor.dark = 0
end

-- Where the path he flies along has him now, if he is on one.
local function pathOf(model: Model): (Vector3?, number)
    local seconds, at = numberOf(model, "PathSeconds", 0), numberOf(model, "PathAt", 0)
    local since = workspace:GetServerTimeNow() - at
    local from, to = model:GetAttribute("PathFrom"), model:GetAttribute("PathTo")
    if seconds <= 0 or since > seconds + PATH_HOLD or typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
        return nil, at
    end
    local ease = model:GetAttribute("PathEase")
    return from:Lerp(to, WardenStorm.along(if type(ease) == "string" then ease else "Smooth", since / seconds)), at
end

-- Moves him on this screen to where the server has him.
local function move(actor: Actor, goal: CFrame, dt: number)
    local before = actor.ground.Position
    local at, pathAt = pathOf(actor.model)
    if at ~= nil then
        if pathAt ~= actor.pathAt then
            actor.pathAt = pathAt
            local slip = before - at
            actor.slip = if slip.Magnitude > SNAP_DISTANCE or actor.gone >= 1 then Vector3.zero else slip
        end
        actor.slip *= math.exp(-dt * PATH_RATE)
        local turned = actor.ground.Rotation:Lerp(goal.Rotation, 1 - math.exp(-dt * TURN_RATE))
        actor.ground = turned + at + actor.slip
        actor.lead = actor.ground
    elseif actor.gone >= 1 or (goal.Position - before).Magnitude > SNAP_DISTANCE then
        actor.ground, actor.lead = goal, goal
        actor.velocity = Vector3.zero
    else
        actor.lead = follow(actor.lead, goal, dt)
        actor.ground = follow(actor.ground, actor.lead, dt)
    end
end

-- One frame. Where he is, and how he looks, from what the server says.
function WardenActor.update(actor: Actor, dt: number)
    local model, body = actor.model, actor.body
    local state = model:GetAttribute("State")
    local goal = placeOf(model)
    local clock = os.clock()
    local isGone = model:GetAttribute("Gone") == true
    local opening = model:GetAttribute("Phase") == 2 and state ~= "PhaseChange"

    local before = actor.ground.Position
    if goal ~= nil and not isGone then
        move(actor, goal, dt)
    end
    local moved = (actor.ground.Position - before) / math.max(dt, 1 / 240)
    if moved.Magnitude > 700 then
        -- Put there, not flown.
        moved = Vector3.zero
    end
    actor.velocity = actor.velocity:Lerp(moved, 1 - math.exp(-dt * 8))

    actor.aim.CFrame = actor.ground * CFrame.new(0, numberOf(model, "RootHeight", 8), 0)

    actor.gone = towards(actor.gone, if isGone then 1 else 0, dt / (if isGone then VANISH_SECONDS else RETURN_SECONDS))
    local fraction = numberOf(model, "Health", 1) / math.max(numberOf(model, "MaxHealth", 1), 1)
    local health = numberOf(model, "Health", 1)
    if health < actor.health then
        showHurt(actor)
    end
    actor.health = health
    if opening then
        updateFingers(actor, dt, fraction, true)
        updateStorm(actor, dt)
        return
    end
    actor.storm = nil

    -- The moment of the move he is in.
    local attack, stage = model:GetAttribute("Move"), model:GetAttribute("MoveStage")
    local step = numberOf(model, "MoveStep", 0)
    local shape = WardenMoves.Ready
    local kind: WardenFight.Kind? = nil
    local through = 0
    if type(attack) == "string" and type(stage) == "string" and step > 0 then
        local since = workspace:GetServerTimeNow() - numberOf(model, "MoveAt", 0)
        through = math.clamp(since / math.max(numberOf(model, "MoveSeconds", 1), 0.01), 0, 1)
        shape = WardenMoves.at(attack, step, stage :: WardenMoves.Stage, through)
        local kinds: { WardenFight.Kind }? = WardenFight.kinds[attack]
        kind = if kinds ~= nil then kinds[step] else nil
    end
    actor.key = WardenMoves.mix(actor.key, shape, 1 - math.exp(-dt * KEY_RATE))

    local speed = actor.velocity.Magnitude
    local float = FLOAT_REST + FLOAT_SPEED * math.min(speed / 40, 1) + 0.12 * math.sin(clock * 1.1)
    if stage == "Recover" then
        float = FLOAT_OPEN
    elseif stage == "Strike" then
        float = FLOAT_STRIKE + FLOAT_SPEED * math.min(speed / 40, 1)
    end
    actor.float += (float - actor.float) * (1 - math.exp(-dt * 5))

    actor.stance = towards(actor.stance, if state ~= "Dormant" then 1 else 0, dt / STANCE_SECONDS)
    updateFingers(actor, dt, fraction, false)

    -- His own lights die through the wind-up; the field's come back slowly after.
    local vanishing = if kind == "Vanish" then (if stage == "Tell" then through else 1) else 0
    if vanishing > actor.dark then
        actor.dark = vanishing
    elseif kind ~= "Vanish" then
        actor.dark = towards(actor.dark, 0, dt / 0.9)
    end

    local cutting = stage == "Strike" and kind ~= nil and CUTS[kind] == true
    local heat = if cutting then 1 elseif stage == "Tell" and kind ~= "Vanish" then through else 0
    actor.heat = towards(actor.heat, heat, dt * (if heat > actor.heat then 5 else 2.5))

    local drift = {
        velocity = actor.ground:VectorToObjectSpace(actor.velocity),
        float = actor.float * smooth(actor.stance),
    }
    WardenBody.wear(body, WardenBody.FirstForm)
    WardenBody.pose(body, actor.ground, { from = "Stand", to = "Open", k = 0, face = 0 }, clock, {
        frames = WardenFightPose.solve(actor.key, drift),
        drift = drift,
        much = smooth(actor.stance),
        fingers = actor.fingers,
    })
    WardenBody.fade(body, actor.gone)
    WardenBody.slash(body, cutting and actor.gone < 0.5)
    local lit = (1 - actor.dark) * (1 - actor.gone)
    local openFingers = WardenFight.fingersOpen(fraction) / WardenFight.Fingers
    WardenBody.glow(body, {
        core = lit,
        -- More of them shows with every finger that opens. They come back before he does.
        eyes = if kind == "Cleave" then 1 else (0.45 + 0.55 * openFingers) * lit,
        blade = 0,
        heat = actor.heat * (1 - actor.gone),
    })
end

return WardenActor
