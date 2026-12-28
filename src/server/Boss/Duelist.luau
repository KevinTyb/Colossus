--!strict

--[[
    The swordswoman of the dungeon, on the server: what she does next (Combat/BossBrain with the
    numbers of Config/DuelFight), where she is (BossGlide), and whom her blade meets. EnemyService
    keeps her health like any machine's, so blessings and twists see her blows and yours.

    She is one unseen block here, with what she is doing written on her model; every screen
    draws her from that (client DuelistActor):
      Move, MoveStep, MoveStage ("Tell" | "Strike" | "Recover"), MoveAt (the server's clock),
      MoveSeconds, State, RootHeight (how high the block's middle is over her feet), Floor (how
      high the floor is), Size.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local BossBrain = require(Shared.Combat.BossBrain)
local Bosses = require(Shared.Config.Bosses)
local DuelFight = require(Shared.Config.DuelFight)
local DuelMoves = require(Shared.Config.DuelMoves)
local Enemies = require(Shared.Config.Enemies)
local Remotes = require(Shared.Net.Remotes)

local Aim = require(script.Parent.Aim)
local BossGlide = require(script.Parent.BossGlide)
local EnemyModels = require(script.Parent.Parent.World.EnemyModels)
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local Net = require(script.Parent.Parent.Services.Net)

-- Her body is this big at a scale of 1.7 (Dungeon.bosses): nine studs.
local USUAL_SCALE, TALL = 1.7, 9
local PLAYER_RADIUS = 1.5
-- A cut meets whoever is no further than this over or under its middle, a jump included.
local HIT_HEIGHT = 9
local STOP_ACCEL = 160
-- How far she keeps from the walls, and how fast she follows you before she falls.
local KEEPS_AWAY, FOLLOWS = 4, 55
-- How quickly she turns (radians a second): on the move, drawing back, and once she has
-- committed herself.
local TURNS, TURNS_BACK, TURNS_LATE = 6, 9, 0.6

export type Order = {
    enemy: EnemyService.Enemy,
    -- Everybody she fights.
    players: () -> { Player },
    -- Keeps a point inside the room, so far from its walls.
    clamp: (point: Vector3, margin: number) -> Vector3,
    -- How high its floor is.
    ground: number,
    -- 1 as usual; with less she is quicker in everything.
    pace: number,
    -- Her strong moves as the dungeon knows them: what falls, and what goes straight ahead.
    moves: { Enemies.Special },
    -- One of them is over, and this is the way it took.
    moved: (special: Enemies.Special, from: Vector3, to: Vector3) -> (),
}

type Sweep = { from: number, hit: { [Player]: boolean } }

export type Duelist = {
    order: Order,
    aim: Aim.Aim,
    glide: BossGlide.Glide,
    brain: BossBrain.Brain,
    size: number,
    -- Her own time, which runs quicker with less pace.
    clock: number,
    side: number,
    turnsAt: number,
    sweep: Sweep?,
    hasLanded: boolean,
    nextTick: number,
    from: Vector3,
    connection: RBXScriptConnection?,
}

local Duelist = {}

local random = Random.new()

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

-- The unseen block she is.
function Duelist.build(position: Vector3, scale: number): EnemyModels.Built
    local size = scale / USUAL_SCALE
    local model = Instance.new("Model")
    local root = Instance.new("Part")
    root.Name = "HumanoidRootPart"
    root.Size = Vector3.new(3, TALL, 3) * size
    root.Transparency = 1
    root.Anchored = true
    root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
    root.CFrame = CFrame.new(position + Vector3.yAxis * TALL * size / 2)
    root.Parent = model
    local core = Instance.new("Part")
    core.Name = "Core"
    core.Size = Vector3.one * 0.2
    core.Transparency = 1
    core.Anchored = true
    core.CanCollide, core.CanQuery, core.CanTouch = false, false, false
    core.CFrame = root.CFrame
    core.Parent = model
    local humanoid = Instance.new("Humanoid")
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
    humanoid.Parent = model
    model.PrimaryPart = root
    for name, value in
        {
            -- (Her sounds are DuelistActor's.)
            Boss = true,
            Move = "",
            MoveStep = 0,
            MoveStage = "",
            MoveAt = 0,
            MoveSeconds = 0,
            RootHeight = root.Size.Y / 2,
            Floor = position.Y,
            Size = size,
        } :: { [string]: any }
    do
        model:SetAttribute(name, value)
    end
    return { model = model, root = root, humanoid = humanoid, core = core, body = {} }
end

local function set(d: Duelist, name: string, value: any)
    d.order.enemy.model:SetAttribute(name, value)
end

local function stage(d: Duelist, name: DuelMoves.Stage, seconds: number)
    set(d, "MoveStage", name)
    set(d, "MoveSeconds", seconds * d.order.pace)
    -- (Last: every screen starts the next shape when this changes.)
    set(d, "MoveAt", workspace:GetServerTimeNow())
end

-- A point where she may be, at this height over the floor.
local function inside(d: Duelist, point: Vector3, lift: number): Vector3
    local at = d.order.clamp(point, KEEPS_AWAY * d.size)
    return Vector3.new(at.X, d.order.ground + lift, at.Z)
end

-- One frame on, and never out of the room.
local function move(d: Duelist, dt: number)
    BossGlide.move(d.glide, dt, function(point: Vector3): Vector3
        return d.order.clamp(point, KEEPS_AWAY * d.size)
    end)
end

local function hit(d: Duelist, whom: Aim.Standing, damage: number, heals: number, push: Vector3?): boolean
    local enemy, player, target = d.order.enemy, whom.player, whom.root
    local much = damage * enemy.definition.damage / DuelFight.Damage
    if not EnemyService.hit(enemy, player, math.round(much)) then
        return false
    end
    EnemyService.mend(enemy, enemy.definition.health * heals)
    if push ~= nil then
        local out = flat(target.Position - d.glide.root.Position)
        local way = if out.Magnitude > 0.1 then out.Unit else d.glide.look
        Net.event(Remotes.BossEvent):FireClient(player, "Knock", way * push.X + Vector3.yAxis * push.Y)
    end
    return true
end

-- How far they are, and which way from her front (degrees, her right is more than 0). nil if
-- they are too far over or under her.
local function towards(d: Duelist, target: BasePart): (number?, number)
    local offset = target.Position - d.glide.root.Position
    if math.abs(offset.Y) > HIT_HEIGHT * d.size then
        return nil, 0
    end
    local own = d.glide.root.CFrame:VectorToObjectSpace(flat(offset))
    return flat(offset).Magnitude, math.deg(math.atan2(own.X, -own.Z))
end

local function updateCut(d: Duelist, attack: Bosses.Attack, step: Bosses.AttackStep, k: number)
    local s = d.sweep
    if s == nil then
        return
    end
    local to = DuelMoves.blade(DuelMoves.at(attack.id, d.brain.stepIndex, "Strike", k))
    for _, whom in Aim.all(d.aim) do
        local distance, angle = towards(d, whom.root)
        if s.hit[whom.player] or distance == nil then
            continue
        end
        local isNear = distance <= step.reach * d.size + PLAYER_RADIUS
        if isNear and math.abs(angle) <= step.width / 2 and DuelFight.passes(s.from, to, angle) then
            -- (A dash goes through it for good: a blade passes once.)
            s.hit[whom.player] = true
            hit(d, whom, step.damage, DuelFight.Heals, Vector3.new(attack.knockback, 18, 0))
        end
    end
    s.from = to
end

local function updateThrust(d: Duelist, attack: Bosses.Attack, step: Bosses.AttackStep)
    local s = d.sweep
    if s == nil then
        return
    end
    for _, whom in Aim.all(d.aim) do
        local distance, angle = towards(d, whom.root)
        if s.hit[whom.player] or distance == nil then
            continue
        end
        local side = math.sin(math.rad(angle)) * distance
        local ahead = math.cos(math.rad(angle)) * distance
        if DuelFight.fromBlade(side, ahead, 2 * d.size, step.reach * d.size) <= step.width + PLAYER_RADIUS then
            s.hit[whom.player] = true
            hit(d, whom, step.damage, DuelFight.Heals, Vector3.new(attack.knockback, 22, 0))
        end
    end
end

local function updateFlurry(d: Duelist, attack: Bosses.Attack, step: Bosses.AttackStep)
    if d.clock < d.nextTick then
        return
    end
    d.nextTick += attack.tick or 0.2
    for _, whom in Aim.all(d.aim) do
        local distance = towards(d, whom.root)
        if distance ~= nil and distance <= step.reach * d.size + PLAYER_RADIUS then
            hit(d, whom, step.damage, DuelFight.FlurryHeals, nil)
        end
    end
end

local function land(d: Duelist, attack: Bosses.Attack, step: Bosses.AttackStep)
    d.hasLanded = true
    local at = Vector3.new(d.glide.root.Position.X, d.order.ground, d.glide.root.Position.Z)
    for _, whom in Aim.all(d.aim) do
        local offset = whom.root.Position - at
        if flat(offset).Magnitude <= step.reach * d.size + PLAYER_RADIUS and math.abs(offset.Y) < HIT_HEIGHT then
            hit(d, whom, step.damage, DuelFight.Heals, Vector3.new(attack.knockback, 30, 0))
        end
    end
    for _, special in d.order.moves do
        if special.kind == "Slam" then
            d.order.moved(special, at, at)
        end
    end
end

local function smoothly(k: number): number
    return 1 - (1 - k) ^ 2
end

local function onStrike(d: Duelist, attack: Bosses.Attack, step: Bosses.AttackStep, target: BasePart?)
    local g, pace = d.glide, d.order.pace
    local kind = DuelFight.kindOf(attack.id, d.brain.stepIndex)
    local offset = if target ~= nil then flat(target.Position - g.root.Position) else g.look * 10
    local distance = offset.Magnitude
    local way = if distance > 0.1 then offset.Unit else g.look
    local seconds = step.active * pace
    d.from = BossGlide.place(g)
    d.sweep, d.hasLanded = nil, false
    if kind == "Cut" then
        BossGlide.rush(g, way, math.clamp(distance - DuelFight.Stops * d.size, 0, step.lunge), seconds)
        local first = DuelMoves.at(attack.id, d.brain.stepIndex, "Strike", 0)
        d.sweep = { from = DuelMoves.blade(first), hit = {} }
    elseif kind == "Thrust" then
        -- Through where they stood and a little past it.
        BossGlide.rush(g, g.look, math.clamp(distance + 6, 14, step.lunge), seconds)
        d.sweep = { from = 0, hit = {} }
    elseif kind == "Rise" then
        local high = if attack.id == "Dance" then DuelFight.DanceHigh else DuelFight.High
        BossGlide.fly(g, inside(d, g.root.Position, high), seconds, smoothly)
    elseif kind == "Fall" then
        BossGlide.fly(g, inside(d, g.root.Position, 0), seconds * DuelFight.FallLands, function(k: number): number
            return k * k
        end)
    elseif kind == "Back" then
        BossGlide.fly(g, inside(d, g.root.Position - way * step.lunge, 0), seconds, smoothly)
    elseif kind == "Flurry" then
        BossGlide.fly(g, inside(d, g.root.Position + way * math.min(step.lunge, distance), 0), seconds, smoothly)
        d.nextTick = d.clock + (attack.tick or 0.2) * 0.5
    end
end

local function onEvent(d: Duelist, out: BossBrain.Output, target: BasePart?)
    local attack = out.attack
    if attack == nil then
        if out.event == "Ready" then
            set(d, "MoveStage", "")
        end
        return
    end
    if out.event == "Tell" or out.event == "AttackEnd" then
        -- What a thrust leaves behind it.
        local last = if out.event == "Tell" then out.stepIndex - 1 else #attack.steps
        if DuelFight.kindOf(attack.id, last) == "Thrust" then
            for _, special in d.order.moves do
                if special.kind == "Charge" then
                    d.order.moved(special, d.from, BossGlide.place(d.glide))
                end
            end
        end
        d.sweep = nil
        BossGlide.stop(d.glide, STOP_ACCEL)
        if out.event == "AttackEnd" then
            Aim.change(d.aim)
        end
    end
    if out.event == "Tell" then
        set(d, "Move", attack.id)
        set(d, "MoveStep", out.stepIndex)
        stage(d, "Tell", attack.steps[out.stepIndex].tell)
    elseif out.event == "Strike" then
        local step = attack.steps[out.stepIndex]
        onStrike(d, attack, step, target)
        stage(d, "Strike", step.active)
    elseif out.event == "AttackEnd" then
        stage(d, "Recover", attack.recover)
    end
end

-- Between attacks she goes round you, nearer and further, and never quite stands still.
local function prowl(d: Duelist, target: BasePart)
    local phase = DuelFight.brain.phases[1]
    local offset = flat(target.Position - d.glide.root.Position)
    local distance = offset.Magnitude
    local way = if distance > 0.1 then offset.Unit else d.glide.look
    if d.clock >= d.turnsAt then
        d.turnsAt = d.clock + random:NextNumber(0.7, 1.6)
        d.side = if random:NextNumber() < 0.45 then -d.side else d.side
    end
    local quick = d.order.enemy.definition.walkSpeed
    local velocity: Vector3
    if distance > phase.orbit + 12 then
        velocity = way * phase.burstSpeed / d.order.pace
    else
        local radial = math.clamp((distance - phase.orbit) * 1.6, -quick, quick)
        velocity = Vector3.new(-way.Z, 0, way.X) * d.side * quick + way * radial
    end
    BossGlide.want(d.glide, velocity, phase.accel)
    BossGlide.face(d.glide, target.Position, TURNS)
end

local function drawBack(d: Duelist, attack: Bosses.Attack, step: Bosses.AttackStep, target: BasePart, since: number)
    local g = d.glide
    BossGlide.face(g, target.Position, if since < step.tell * 0.75 then TURNS_BACK else TURNS_LATE)
    if DuelFight.kindOf(attack.id, d.brain.stepIndex) ~= "Fall" then
        return
    end
    -- Up there she stays over you, until the last moment.
    if since < step.tell - DuelFight.MarkStays then
        local offset = flat(target.Position - g.root.Position)
        local quick = math.min(offset.Magnitude * 7, FOLLOWS / d.order.pace)
        BossGlide.want(g, if offset.Magnitude > 0.1 then offset.Unit * quick else Vector3.zero, 400)
    else
        BossGlide.stop(g, 400)
    end
end

local function update(d: Duelist, dt: number)
    d.clock += dt / d.order.pace
    local enemy = d.order.enemy
    local g = d.glide
    local target = Aim.root(d.aim, g.root.Position)
    local out = BossBrain.step(d.brain, DuelFight.brain, {
        now = d.clock,
        targetDistance = if target ~= nil then flat(target.Position - g.root.Position).Magnitude else nil,
        healthFraction = enemy.health / math.max(enemy.definition.health, 1),
        roll = function()
            return random:NextNumber()
        end,
    })
    if out.event ~= "None" then
        onEvent(d, out, target)
    end
    local attack = d.brain.attack
    local step = if attack ~= nil and d.brain.stepIndex > 0 then attack.steps[d.brain.stepIndex] else nil
    local since = d.clock - d.brain.modeSince
    local mode = d.brain.mode
    if target == nil then
        BossGlide.stop(g, STOP_ACCEL)
    elseif mode == "Awaken" then
        BossGlide.face(g, target.Position, TURNS)
    elseif mode == "Stalk" then
        prowl(d, target)
    elseif attack ~= nil and step ~= nil then
        if mode == "Tell" then
            drawBack(d, attack, step, target, since)
        elseif mode == "Active" then
            local kind = DuelFight.kindOf(attack.id, d.brain.stepIndex)
            BossGlide.hold(g)
            if kind == "Cut" then
                updateCut(d, attack, step, math.clamp(since / step.active, 0, 1))
            elseif kind == "Thrust" then
                updateThrust(d, attack, step)
            elseif kind == "Flurry" then
                BossGlide.face(g, target.Position, TURNS_LATE)
                updateFlurry(d, attack, step)
            end
        elseif mode == "Recover" then
            BossGlide.face(g, target.Position, 1.6)
        end
    end
    if attack ~= nil and step ~= nil and mode == "Active" and not d.hasLanded then
        local isFall = DuelFight.kindOf(attack.id, d.brain.stepIndex) == "Fall"
        if isFall and since >= step.active * DuelFight.FallLands then
            land(d, attack, step)
        end
    end
    move(d, dt)
    set(d, "State", mode)
end

-- She has been beaten: down to the floor, and still.
local function goDown(d: Duelist)
    local g = d.glide
    set(d, "MoveStage", "")
    if g.lift > 0.1 then
        BossGlide.fly(g, inside(d, g.root.Position, 0), 0.45, smoothly)
    end
    local ends = os.clock() + 0.6
    d.connection = RunService.Heartbeat:Connect(function(dt: number)
        if os.clock() > ends or g.root.Parent == nil then
            Duelist.stop(d)
            return
        end
        BossGlide.stop(g, STOP_ACCEL)
        move(d, dt)
    end)
end

-- She begins to fight. It ends by itself once she is beaten or gone.
function Duelist.begin(order: Order): Duelist
    local enemy = order.enemy
    local size = enemy.definition.scale / USUAL_SCALE
    local d: Duelist = {
        order = order,
        aim = Aim.new(order.players),
        glide = BossGlide.new(enemy.root, TALL * size / 2, order.ground),
        brain = BossBrain.new(0),
        size = size,
        clock = 0,
        side = if random:NextNumber() < 0.5 then 1 else -1,
        turnsAt = 0,
        sweep = nil,
        hasLanded = false,
        nextTick = 0,
        from = Vector3.zero,
        connection = nil,
    }
    set(d, "Floor", order.ground)
    BossBrain.awaken(d.brain, 0)
    d.connection = RunService.Heartbeat:Connect(function(dt: number)
        if enemy.root.Parent == nil then
            Duelist.stop(d)
        elseif enemy.health <= 0 then
            Duelist.stop(d)
            goDown(d)
        else
            update(d, dt)
        end
    end)
    return d
end

function Duelist.stop(d: Duelist)
    if d.connection ~= nil then
        d.connection:Disconnect()
        d.connection = nil
    end
end

return Duelist
