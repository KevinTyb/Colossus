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
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local WardenFight = require(Config:WaitForChild("WardenFight"))
local WardenMoves = require(Config:WaitForChild("WardenMoves"))

local SkyParts = require(script.Parent.SkyParts)
local WardenBody = require(script.Parent.WardenBody)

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
-- Seconds to go from standing to his fighting stance, and to open for phase 2.
local STANCE_SECONDS, OPEN_SECONDS = 1.1, 1.8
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
    -- How far he has gone over to his fighting stance, and to his open form.
    stance: number,
    opened: number,
    fingers: { number },
    heat: number,
    gone: number,
    dark: number,
    health: number,
    hurtAt: number,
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
        opened = 0,
        fingers = table.create(WardenFight.Fingers, 0),
        heat = 0,
        gone = 0,
        dark = 0,
        health = numberOf(model, "Health", 1),
        hurtAt = 0,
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

-- One frame. Where he is, and how he looks, from what the server says.
function WardenActor.update(actor: Actor, dt: number)
    local model, body = actor.model, actor.body
    local state = model:GetAttribute("State")
    local goal = placeOf(model)
    local clock = os.clock()
    local isGone = model:GetAttribute("Gone") == true
    local opening = model:GetAttribute("Phase") == 2

    local before = actor.ground.Position
    if goal ~= nil and not isGone then
        if (goal.Position - before).Magnitude > SNAP_DISTANCE then
            actor.ground, actor.lead = goal, goal
            actor.velocity = Vector3.zero
            before = goal.Position
        else
            actor.lead = follow(actor.lead, goal, dt)
            actor.ground = follow(actor.ground, actor.lead, dt)
        end
    end
    local moved = (actor.ground.Position - before) / math.max(dt, 1 / 240)
    actor.velocity = actor.velocity:Lerp(moved, 1 - math.exp(-dt * 8))

    actor.aim.CFrame = actor.ground * CFrame.new(0, numberOf(model, "RootHeight", 8), 0)

    -- The moment of the move he is in.
    local move, stage = model:GetAttribute("Move"), model:GetAttribute("MoveStage")
    local step = numberOf(model, "MoveStep", 0)
    local shape = WardenMoves.Ready
    local kind: WardenFight.Kind? = nil
    local through = 0
    if type(move) == "string" and type(stage) == "string" and step > 0 then
        local since = workspace:GetServerTimeNow() - numberOf(model, "MoveAt", 0)
        through = math.clamp(since / math.max(numberOf(model, "MoveSeconds", 1), 0.01), 0, 1)
        shape = WardenMoves.at(move, step, stage :: WardenMoves.Stage, through)
        local kinds: { WardenFight.Kind }? = WardenFight.kinds[move]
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

    local fighting = state ~= "Dormant" and not opening
    actor.stance = towards(actor.stance, if fighting then 1 else 0, dt / STANCE_SECONDS)
    actor.opened = towards(actor.opened, if opening then 1 else 0, dt / OPEN_SECONDS)
    local fraction = numberOf(model, "Health", 1) / math.max(numberOf(model, "MaxHealth", 1), 1)
    updateFingers(actor, dt, fraction, opening)

    actor.gone = towards(actor.gone, if isGone then 1 else 0, dt / (if isGone then VANISH_SECONDS else RETURN_SECONDS))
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

    local k = smooth(actor.opened)
    WardenBody.pose(body, actor.ground, { from = "Stand", to = "Open", k = k, face = 0 }, clock, {
        key = actor.key,
        drift = {
            velocity = actor.ground:VectorToObjectSpace(actor.velocity),
            float = actor.float * smooth(actor.stance),
        },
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
        eyes = if kind == "Cleave" then 1 else (0.45 + 0.55 * math.max(openFingers, k)) * lit,
        blade = k * (0.8 + 0.2 * math.sin(clock * 2.1)),
        heat = actor.heat * (1 - actor.gone),
    })

    local health = numberOf(model, "Health", 1)
    if health < actor.health then
        showHurt(actor)
    end
    actor.health = health
end

return WardenActor
