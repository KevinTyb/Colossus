--!strict

--[[
    The swordswoman of the dungeon on this screen (docs 20-Dungeon.md). The server moves an unseen
    block and says what she is doing (server Boss/Duelist); this draws her there, smoothly, in the
    shape of that moment of the move (Config/DuelMoves), with everything that goes with it: the
    glint before a cut, what each blow leaves in the air (DuelistBlows), the cracks under her before
    she comes down.

    When she has been beaten she lowers her sword and turns back into the stone she was cut from.
    She stays there, standing, until you are gone.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local DuelFight = require(Config:WaitForChild("DuelFight"))
local DuelMoves = require(Config:WaitForChild("DuelMoves"))
local Sfx = require(Config:WaitForChild("Sfx"))

local DuelistBlows = require(script.Parent.DuelistBlows)
local DuelistBody = require(script.Parent.DuelistBody)
local DuelistCloth = require(script.Parent.DuelistCloth)
local DuelistFx = require(script.Parent.DuelistFx)
local DuelistPose = require(script.Parent.DuelistPose)
local EnemyFxController = require(script.Parent.EnemyFxController)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- How fast this screen's swordswoman catches up with the server's (a share a second). The
-- server's block moves in small steps: she follows a point that follows it, so her speed never
-- jumps.
local FOLLOW_RATE, TURN_RATE, KEY_RATE = 34, 24, 32
-- In a blow she is where the server has her, or as good as: that is where it hits.
local BLOW_RATE = 75
-- Further off than this she is simply put there.
local SNAP_DISTANCE = 40
-- The glint comes this long before a blow (seconds): when to dash.
local GLINT_BEFORE = 0.26
-- She leans into the way she goes: degrees for each stud a second, and at most.
local LEANS, LEANS_MOST = 0.42, 14
-- No quicker than so many steps of both feet a second. Faster than that she glides.
local STEPS_MOST = 2.5
-- When she turns to stone after she was beaten, and for how long.
local STONE_AFTER, STONE_SECONDS = 1, 1.6
-- The statue she leaves is gone once you are this far away.
local STATUE_SEEN = 300
-- So many crescents hang in the air for each second of a storm of cuts.
local STORM_CRESCENTS = 7
-- How fast the edge turns into the cut (a share a second).
local EDGE_RATE = 26

type Actor = {
    model: Model,
    body: DuelistBody.Body,
    cloth: DuelistCloth.Cloth,
    blows: DuelistBlows.Blows,
    -- The blow whose crescent is being drawn.
    drawn: DuelistBlows.Look?,
    aim: Part,
    size: number,
    ground: CFrame,
    lead: CFrame,
    -- (World, smoothed.)
    velocity: Vector3,
    key: DuelMoves.Key,
    -- The way her sword cuts, in her own frame.
    edge: Vector3,
    along: Vector3,
    walk: DuelistPose.Walk,
    -- How much her coat and her hair fly, 0 to 1.
    flies: number,
    stageAt: number,
    hasGlinted: boolean,
    -- Which of a flurry's cuts was heard last.
    whirl: number,
    mark: DuelistFx.Mark?,
    markAt: Vector3,
    health: number,
    overAt: number?,
}

type Doing = {
    move: string,
    step: number,
    -- Empty between two moves.
    stage: string,
    kind: DuelFight.Kind?,
    at: number,
    seconds: number,
    since: number,
    -- How far through the stage she is, 0 to 1.
    through: number,
}

local DuelistActor = {}

local actors: { [Model]: Actor } = {}
local connection: RBXScriptConnection? = nil

local function numberOf(model: Model, name: string, default: number): number
    local value = model:GetAttribute(name)
    return if type(value) == "number" then value else default
end

local function textOf(model: Model, name: string): string
    local value = model:GetAttribute(name)
    return if type(value) == "string" then value else ""
end

local function towards(value: number, goal: number, step: number): number
    return value + math.clamp(goal - value, -step, step)
end

-- Where the server has her feet, and which way she faces.
local function placeOf(model: Model): CFrame?
    local root = model.PrimaryPart
    return if root ~= nil then root.CFrame * CFrame.new(0, -numberOf(model, "RootHeight", 4.5), 0) else nil
end

local function follow(from: CFrame, to: CFrame, dt: number, rate: number): CFrame
    local at = from.Position:Lerp(to.Position, 1 - math.exp(-dt * rate))
    return from.Rotation:Lerp(to.Rotation, 1 - math.exp(-dt * TURN_RATE)) + at
end

local function endMark(actor: Actor)
    local mark = actor.mark
    if mark ~= nil then
        DuelistFx.endMark(mark)
        actor.mark = nil
    end
end

-- Where her chest is: what a crescent opens away from.
local function heartOf(actor: Actor): Vector3
    return actor.ground * Vector3.new(0, 6.4 * actor.size, 0)
end

local function endCut(actor: Actor)
    local drawn = actor.drawn
    if drawn ~= nil then
        actor.drawn = nil
        DuelistBlows.leave(actor.blows, drawn, heartOf(actor))
    end
end

local function beginCut(actor: Actor, look: DuelistBlows.Look)
    endCut(actor)
    DuelistBlows.cut(actor.blows)
    actor.drawn = look
end

-- What she took from you goes over to her.
local function healed(actor: Actor)
    SoundPlayer.play(Sfx.duelist.heals, actor.aim)
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root ~= nil and root:IsA("BasePart") then
        DuelistBlows.took(actor.blows, root.Position, function(): Vector3
            return heartOf(actor)
        end)
    end
end

-- A stage of a step has begun.
local function onStage(actor: Actor, now: Doing)
    actor.hasGlinted, actor.whirl = false, 0
    endCut(actor)
    DuelistBlows.thrustOver(actor.blows)
    local kind, stage = now.kind, now.stage
    local ground = actor.ground.Position
    -- (The mark stays until she is down.)
    if stage ~= "Strike" or kind ~= "Fall" then
        endMark(actor)
    end
    if stage == "Tell" then
        if kind == "Fall" then
            actor.mark = DuelistFx.mark(DuelFight.reachOf(now.move, now.step) * actor.size)
        else
            SoundPlayer.play(Sfx.duelist.draws, actor.aim)
        end
    elseif stage == "Strike" then
        if kind == "Cut" then
            beginCut(actor, if now.move == "Late" then DuelistBlows.Held else DuelistBlows.Cut)
            SoundPlayer.play(Sfx.duelist.cuts, actor.aim)
            EnemyFxController.dust(ground, 4, 8, 0.9)
        elseif kind == "Thrust" then
            DuelistBlows.thrust(actor.blows)
            SoundPlayer.play(Sfx.duelist.thrusts, actor.aim)
            EnemyFxController.dust(ground, 10, 14, 1.4)
        elseif kind == "Rise" or kind == "Back" then
            DuelistBlows.likeness(actor.blows)
            SoundPlayer.play(Sfx.duelist.leaps, actor.aim)
            EnemyFxController.dust(ground, 8, 12, 1.2)
        elseif kind == "Fall" then
            SoundPlayer.play(Sfx.duelist.thrusts, actor.aim, 1, 0.8)
        end
    end
end

-- What happens in the middle of a stage.
local function during(actor: Actor, now: Doing)
    local kind, stage, since, seconds = now.kind, now.stage, now.since, now.seconds
    if stage == "Tell" then
        local mark = actor.mark
        if mark ~= nil then
            local isSet = seconds - since <= DuelFight.MarkStays
            local floor = numberOf(actor.model, "Floor", 0)
            actor.markAt = Vector3.new(actor.ground.Position.X, floor, actor.ground.Position.Z)
            DuelistFx.moveMark(mark, actor.markAt, since / seconds, isSet)
        end
        local cuts = kind == "Cut" or kind == "Thrust" or kind == "Flurry" or kind == "Fall"
        if cuts and not actor.hasGlinted and seconds - since <= GLINT_BEFORE then
            actor.hasGlinted = true
            actor.body.glint:Emit(1)
            SoundPlayer.play(Sfx.duelist.glint, actor.aim)
        end
    elseif stage == "Strike" and kind == "Thrust" and since < seconds then
        DuelistBlows.thrusting(actor.blows, actor.ground.Position, actor.ground.LookVector)
    elseif stage == "Strike" and kind == "Flurry" then
        local whirl = math.floor(since * STORM_CRESCENTS) + 1
        if whirl > actor.whirl and since < seconds then
            actor.whirl = whirl
            beginCut(actor, DuelistBlows.Storm)
            SoundPlayer.play(if whirl == 1 then Sfx.duelist.dances else Sfx.duelist.cuts, actor.aim, 0.8, 1.1)
            EnemyFxController.dust(actor.ground.Position, 5, 9, 1)
            if whirl % 2 == 1 then
                DuelistBlows.likeness(actor.blows)
            end
        end
    elseif stage == "Strike" and kind == "Fall" and actor.whirl == 0 and since >= seconds * DuelFight.FallLands then
        actor.whirl = 1
        local radius = DuelFight.reachOf(now.move, now.step) * actor.size
        local mark = actor.mark
        if mark ~= nil then
            DuelistFx.burnMark(mark)
            DuelistBlows.shatter(actor.blows, actor.markAt, radius, mark.turns)
            actor.mark = nil
        end
        DuelistBlows.fell(actor.blows, DuelFight.High, actor.markAt)
        SoundPlayer.play(Sfx.duelist.lands, actor.markAt)
        EnemyFxController.shockwave(actor.markAt, radius)
    end
end

-- Turns the edge of her sword the way the sword is going.
local function turnEdge(actor: Actor, dt: number)
    local spin = CFrame.Angles(0, math.rad(actor.key.spin), 0)
    local along = spin * DuelistPose.along(actor.key)
    local moved = along - actor.along
    actor.along = along
    if moved.Magnitude > 0.02 then
        actor.edge = actor.edge:Lerp(moved.Unit, 1 - math.exp(-dt * EDGE_RATE))
    end
end

-- Her steps: how far she is in them, and whether one shows at all.
local function step(actor: Actor, dt: number, walks: boolean)
    local walk = actor.walk
    local own = actor.ground:VectorToObjectSpace(actor.velocity) / actor.size
    walk.velocity = Vector3.new(own.X, 0, own.Z)
    local speed = walk.velocity.Magnitude
    walk.much = towards(walk.much, if walks then math.clamp(speed / 5, 0, 1) else 0, dt * 6)
    local before = math.floor(walk.phase * 2)
    walk.phase += math.min(speed / DuelistPose.Step, STEPS_MOST) * dt
    if walk.much > 0.4 and math.floor(walk.phase * 2) ~= before then
        SoundPlayer.play(Sfx.duelist.step, actor.ground.Position)
    end
end

-- Draws her as she is now.
local function draw(actor: Actor, dt: number, moves: boolean)
    local key = table.clone(actor.key) :: any
    local own = actor.walk.velocity
    key.lean += math.clamp(-own.Z * LEANS, -LEANS_MOST, LEANS_MOST) * actor.walk.much
    key.sway += math.clamp(own.X * LEANS, -LEANS_MOST, LEANS_MOST) * actor.walk.much
    -- She breathes.
    key.lift += math.sin(os.clock() * 1.7) * 0.05
    key.gripUp += math.sin(os.clock() * 1.7 - 0.6) * 0.06
    local turned = actor.ground * CFrame.Angles(0, math.rad(actor.key.spin), 0)
    local edge = CFrame.Angles(0, -math.rad(actor.key.spin), 0) * actor.edge
    local frames = DuelistPose.solve(key :: DuelMoves.Key, actor.walk, edge)
    -- (Her cloth is worked out for a body nine studs tall, like the rest of her.)
    local small = turned.Rotation + turned.Position / actor.size
    local floor = numberOf(actor.model, "Floor", actor.ground.Position.Y) / actor.size
    DuelistCloth.update(actor.cloth, small, frames, floor, if moves then dt else 0, actor.flies)
    DuelistBody.pose(actor.body, turned, frames)
end

local function goOver(actor: Actor)
    actor.overAt = os.clock()
    endMark(actor)
    endCut(actor)
    DuelistBlows.thrustOver(actor.blows)
    DuelistBody.leavesLight(actor.body, false)
    -- (The server's model is gone in a moment.)
    actor.body.model.Parent = workspace
    SoundPlayer.play(Sfx.duelist.leaps, actor.ground.Position, 0.5)
end

local function remove(actor: Actor)
    actors[actor.model] = nil
    endMark(actor)
    actor.body.model:Destroy()
    actor.aim:Destroy()
    DuelistBlows.destroy(actor.blows)
end

-- What is left of her stands there until you are gone.
local function leaveStatue(actor: Actor)
    actors[actor.model] = nil
    actor.aim:Destroy()
    DuelistBlows.destroy(actor.blows)
    local statue, at = actor.body.model, actor.ground.Position
    task.spawn(function()
        repeat
            task.wait(1)
            local camera = workspace.CurrentCamera
        until camera == nil or (camera.CFrame.Position - at).Magnitude > STATUE_SEEN
        statue:Destroy()
    end)
end

-- Beaten: her sword goes down, she grows still, and she is stone.
local function updateOver(actor: Actor, dt: number, since: number)
    local before = actor.key.spin
    actor.key = DuelMoves.mix(actor.key, DuelMoves.Still, 1 - math.exp(-dt * 3.2)) :: DuelMoves.Key
    (actor.key :: any).spin = before * math.exp(-dt * 6)
    actor.edge = actor.edge:Lerp(Vector3.new(0.4, -1, 0), 1 - math.exp(-dt * 4))
    local stone = math.clamp((since - STONE_AFTER) / STONE_SECONDS, 0, 1)
    if stone > 0 and actor.whirl >= 0 then
        actor.whirl = -1
        SoundPlayer.play(Sfx.duelist.ends, actor.ground.Position)
        EnemyFxController.dust(actor.ground.Position, 16, 9, 1.5)
    end
    DuelistBody.stone(actor.body, stone)
    DuelistBlows.update(actor.blows, dt, 0, false, false)
    step(actor, dt, false)
    if stone < 1 then
        draw(actor, dt * (1 - stone), true)
    else
        leaveStatue(actor)
    end
end

-- Moves her on this screen to where the server has her.
local function moveTo(actor: Actor, goal: CFrame, now: Doing, dt: number)
    local before = actor.ground.Position
    if (goal.Position - before).Magnitude > SNAP_DISTANCE then
        actor.ground, actor.lead, actor.velocity = goal, goal, Vector3.zero
        return
    end
    local isBlow = now.stage == "Strike"
    local rate = if isBlow then BLOW_RATE else FOLLOW_RATE
    actor.lead = follow(actor.lead, goal, dt, rate)
    actor.ground = follow(actor.ground, actor.lead, dt, rate)
    -- Up and down she goes by the clock.
    local high = if isBlow then DuelFight.heightAt(now.move, now.step, now.through) else nil
    if high ~= nil then
        local at = actor.ground.Position
        local up = Vector3.new(at.X, numberOf(actor.model, "Floor", at.Y) + high, at.Z)
        actor.ground = actor.ground.Rotation + up
        actor.lead = actor.lead.Rotation + Vector3.new(actor.lead.Position.X, up.Y, actor.lead.Position.Z)
    end
    local moved = (actor.ground.Position - before) / math.max(dt, 1 / 240)
    actor.velocity = actor.velocity:Lerp(moved, 1 - math.exp(-dt * 10))
end

-- What the server says she is doing.
local function doing(model: Model): Doing
    local at, seconds = numberOf(model, "MoveAt", 0), math.max(numberOf(model, "MoveSeconds", 1), 0.01)
    local since = math.max(0, workspace:GetServerTimeNow() - at)
    local move, stage, stepIndex = textOf(model, "Move"), textOf(model, "MoveStage"), numberOf(model, "MoveStep", 0)
    return {
        move = move,
        step = stepIndex,
        stage = if move ~= "" and stepIndex > 0 then stage else "",
        kind = DuelFight.kindOf(move, stepIndex),
        at = at,
        seconds = seconds,
        since = since,
        through = math.clamp(since / seconds, 0, 1),
    }
end

local function update(actor: Actor, dt: number)
    local model = actor.model
    if model.Parent == nil and actor.overAt == nil then
        remove(actor)
        return
    end
    local now = doing(model)
    local goal = placeOf(model)
    if goal ~= nil and model.Parent ~= nil then
        moveTo(actor, goal, now, dt)
    end
    actor.aim.CFrame = actor.ground * CFrame.new(0, numberOf(model, "RootHeight", 4.5), 0)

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
        SoundPlayer.play(Sfx.duelist.struck, actor.aim)
    elseif health > actor.health + numberOf(model, "MaxHealth", 1) * DuelFight.FlurryHeals * 0.8 then
        healed(actor)
    end
    actor.health = health

    local isMoving = now.stage ~= ""
    if now.at ~= actor.stageAt then
        actor.stageAt = now.at
        if isMoving then
            onStage(actor, now)
        end
    end
    local shape = if state == "Awaken" then DuelMoves.Still else DuelMoves.Ready
    if isMoving then
        shape = DuelMoves.at(now.move, now.step, now.stage :: DuelMoves.Stage, now.through, now.kind == "Flurry")
        during(actor, now)
    end
    -- (She may have turned all the way round since: the short way back.)
    local key = table.clone(DuelMoves.said(actor.key, shape)) :: any
    key.spin -= math.round((key.spin - shape.spin) / 360) * 360
    local rate = if isMoving then KEY_RATE else 7
    actor.key = DuelMoves.mix(key :: DuelMoves.Key, shape, 1 - math.exp(-dt * rate))
    local isBlow = now.stage == "Strike"
    if isBlow and now.kind == "Flurry" then
        (actor.key :: any).spin = shape.spin
    end

    -- (They fly up with a blow at once, and come down again slowly.)
    actor.flies = towards(actor.flies, if isBlow then 1 else 0, dt * (if isBlow then 14 else 1.8))
    local cuts = now.kind ~= "Rise" and now.kind ~= "Back"
    DuelistBody.leavesLight(actor.body, isBlow and cuts)
    step(actor, dt, not isMoving or (now.stage == "Recover" and now.through > 0.5))
    turnEdge(actor, dt)
    draw(actor, dt, true)
    local winds = if now.stage == "Tell" and cuts then now.through else 0
    DuelistBlows.update(actor.blows, dt, winds, now.move == "Late", isBlow and cuts)
end

local function add(instance: Instance)
    if
        not instance:IsA("Model")
        or actors[instance] ~= nil
        or instance:GetAttribute("EnemyType") ~= DuelFight.Kind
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
    local body = DuelistBody.build(model, size)
    actors[model] = {
        model = model,
        body = body,
        cloth = DuelistCloth.new(),
        blows = DuelistBlows.new(body),
        drawn = nil,
        aim = SkyParts.quiet("Aim", Vector3.new(3, 9, 3) * size, ground, model),
        size = size,
        ground = ground,
        lead = ground,
        velocity = Vector3.zero,
        key = DuelMoves.Still,
        edge = -Vector3.yAxis,
        along = DuelistPose.along(DuelMoves.Still),
        walk = { velocity = Vector3.zero, phase = 0, much = 0 },
        flies = 0,
        stageAt = numberOf(model, "MoveAt", 0),
        hasGlinted = false,
        whirl = 0,
        mark = nil,
        markAt = ground.Position,
        health = numberOf(model, "Health", 1),
        overAt = nil,
    }
    SoundPlayer.play(Sfx.duelist.wakes, ground.Position)
    EnemyFxController.dust(ground.Position, 18, 10, 1.8)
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

function DuelistActor.start()
    for _, model in CollectionService:GetTagged("Enemy") do
        task.spawn(add, model)
    end
    CollectionService:GetInstanceAddedSignal("Enemy"):Connect(add)
end

return DuelistActor
