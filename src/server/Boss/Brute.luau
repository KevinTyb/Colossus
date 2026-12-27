--!strict

--[[
    A big boss of the dungeon, on the server: what it does next (Combat/BossBrain with the
    numbers of its own fight, such as Config/KingFight), where it is (BossGlide), and whom its
    blows meet (Combat/BruteFight). EnemyService keeps its health like any machine's, so blessings
    and twists see its blows and yours.

    It is one unseen block here, with what it is doing written on its model; every screen draws
    it from that (client KingActor):
      Move, MoveStep, MoveStage ("Tell" | "Strike" | "Recover"), MoveAt (the server's clock),
      MoveSeconds, State, RootHeight (how high the block's middle is over the floor), Floor (how
      high the floor is), Size;
      Mark, MarkRadius, MarkSeconds, MarkAt: the spot it will come down on, how wide, and in how
      many seconds from when.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local BossBrain = require(Shared.Combat.BossBrain)
local Bosses = require(Shared.Config.Bosses)
local BruteFight = require(Shared.Combat.BruteFight)
local Enemies = require(Shared.Config.Enemies)
local Remotes = require(Shared.Net.Remotes)

local BossGlide = require(script.Parent.BossGlide)
local EnemyModels = require(script.Parent.Parent.World.EnemyModels)
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local Net = require(script.Parent.Parent.Services.Net)
local Travel = require(script.Parent.Parent.Services.Travel)

local PLAYER_RADIUS = 1.5
-- The middle of a player is this high over their feet, near enough.
local PLAYER_MIDDLE = 3
-- What goes over the floor passes under somebody who jumps higher than this; what comes down on
-- it doesn't reach somebody this high up (studs, for one of the usual size).
local LOW_HIGH, DOWN_HIGH = 4.6, 9
local STOP_ACCEL = 120
-- How far it keeps from the walls, and how far a mark does.
local KEEPS_AWAY, MARK_AWAY = 5, 2
-- A slide goes this far past you, and at least so far.
local PAST, SLIDES_LEAST = 14, 26
local KNOCK_UP = { Sweep = 24, Slam = 34, Slide = 34, Leap = 36 }

export type Order = {
    enemy: EnemyService.Enemy,
    player: Player,
    fight: BruteFight.Fight,
    -- Keeps a point inside the room, so far from its walls.
    clamp: (point: Vector3, margin: number) -> Vector3,
    -- How high its floor is.
    ground: number,
    -- 1 as usual; with less it is quicker in everything.
    pace: number,
    -- Its strong moves as the dungeon knows them: what lands, and what goes straight ahead.
    moves: { Enemies.Special },
    -- One of them is over, and this is the way it took.
    moved: (special: Enemies.Special, from: Vector3, to: Vector3) -> (),
}

export type Brute = {
    order: Order,
    glide: BossGlide.Glide,
    brain: BossBrain.Brain,
    size: number,
    -- Its own time, which runs quicker with less pace.
    clock: number,
    -- The blow under way: where a sweep was last, whether it has hit, whether it has come down.
    sweptTo: number,
    hasHit: boolean,
    hasLanded: boolean,
    -- The spot it will come down on, once that is fixed, and how far it goes on the way.
    mark: Vector3?,
    lunge: number,
    from: Vector3,
    -- What happens when it next calls for help.
    calls: { () -> () },
    connection: RBXScriptConnection?,
}

local Brute = {}

local random = Random.new()

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

-- The unseen block it is.
function Brute.build(fight: BruteFight.Fight, position: Vector3, scale: number): EnemyModels.Built
    local size = scale / fight.scale
    local model = Instance.new("Model")
    local root = Instance.new("Part")
    root.Name = "HumanoidRootPart"
    root.Size = Vector3.new(fight.wide, fight.tall, fight.wide) * size
    root.Transparency = 1
    root.Anchored = true
    root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
    root.CFrame = CFrame.new(position + Vector3.yAxis * fight.tall * size / 2)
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
            -- (The screens that draw it make its sounds too.)
            Boss = true,
            Move = "",
            MoveStep = 0,
            MoveStage = "",
            MoveAt = 0,
            MoveSeconds = 0,
            RootHeight = root.Size.Y / 2,
            Floor = position.Y,
            Size = size,
            Mark = position,
            MarkRadius = 0,
            MarkSeconds = 0,
            MarkAt = 0,
        } :: { [string]: any }
    do
        model:SetAttribute(name, value)
    end
    return { model = model, root = root, humanoid = humanoid, core = core, body = {} }
end

local function set(b: Brute, name: string, value: any)
    b.order.enemy.model:SetAttribute(name, value)
end

local function stage(b: Brute, name: string, seconds: number)
    set(b, "MoveStage", name)
    set(b, "MoveSeconds", seconds * b.order.pace)
    -- (Last: every screen starts the next shape when this changes.)
    set(b, "MoveAt", workspace:GetServerTimeNow())
end

local function inside(b: Brute, point: Vector3): Vector3
    local at = b.order.clamp(point, KEEPS_AWAY * b.size)
    return Vector3.new(at.X, b.order.ground, at.Z)
end

local function hit(b: Brute, kind: BruteFight.Kind, attack: Bosses.Attack, step: Bosses.AttackStep, from: Vector3)
    local enemy, player = b.order.enemy, b.order.player
    local much = step.damage * enemy.definition.damage / b.order.fight.damage
    if not EnemyService.hit(enemy, player, math.round(much)) then
        return
    end
    local target = Travel.livingRoot(player)
    if target == nil then
        return
    end
    local out = flat(target.Position - from)
    local way = if out.Magnitude > 0.1 then out.Unit else b.glide.look
    local up: number? = (KNOCK_UP :: { [string]: number })[kind]
    Net.event(Remotes.BossEvent):FireClient(player, "Knock", way * attack.knockback + Vector3.yAxis * (up or 20))
end

-- How high their feet are over the floor.
local function heightOf(b: Brute, target: BasePart): number
    return target.Position.Y - PLAYER_MIDDLE - b.order.ground
end

-- What the dungeon knows this blow as, as wide as it really is.
local function specialOf(b: Brute, kind: Enemies.SpecialKind, radius: number): Enemies.Special?
    for _, special in b.order.moves do
        if special.kind == kind then
            local own = table.clone(special)
            own.radius = radius
            return own
        end
    end
    return nil
end

-- The spot of the blow to come is fixed now: it no longer follows them.
local function fixMark(b: Brute, step: Bosses.AttackStep, how: BruteFight.Step, target: BasePart?, untilBlow: number)
    local g = b.glide
    local at = g.root.Position
    local lands = BruteFight.landsAt(how.kind) or 1
    local mark: Vector3
    if how.kind == "Leap" then
        mark = inside(b, if target ~= nil then target.Position else at + g.look * 20)
    else
        local ahead = (how.ahead or 0) * b.size
        local distance = if target ~= nil then flat(target.Position - at).Magnitude else ahead
        b.lunge = math.clamp(distance - ahead, 0, step.lunge)
        local ends = inside(b, at + g.look * b.lunge)
        local right = Vector3.new(-g.look.Z, 0, g.look.X)
        local spot = b.order.clamp(ends + g.look * ahead + right * (how.side or 0) * b.size, MARK_AWAY)
        mark = Vector3.new(spot.X, b.order.ground, spot.Z)
    end
    b.mark = mark
    set(b, "Mark", mark)
    set(b, "MarkRadius", step.reach * b.size)
    set(b, "MarkSeconds", (untilBlow + step.active * lands) * b.order.pace)
    set(b, "MarkAt", workspace:GetServerTimeNow())
end

local function land(b: Brute, attack: Bosses.Attack, step: Bosses.AttackStep, how: BruteFight.Step, target: BasePart?)
    local mark = b.mark
    b.hasLanded = true
    if mark == nil then
        return
    end
    local reach = step.reach * b.size
    if target ~= nil and heightOf(b, target) < DOWN_HIGH * b.size then
        if flat(target.Position - mark).Magnitude <= reach + PLAYER_RADIUS then
            hit(b, how.kind, attack, step, mark)
        end
    end
    local special = specialOf(b, "Slam", reach)
    if special ~= nil and (how.side or 0) == 0 then
        b.order.moved(special, mark, mark)
    end
end

local function onStrike(b: Brute, step: Bosses.AttackStep, how: BruteFight.Step, target: BasePart?)
    local g = b.glide
    local at = g.root.Position
    local distance = if target ~= nil then flat(target.Position - at).Magnitude else 0
    local seconds = step.active * b.order.pace
    b.from = BossGlide.place(g)
    b.hasHit, b.hasLanded = false, false
    if how.kind == "Sweep" then
        b.sweptTo = BruteFight.sweepAt(how, 0)
        BossGlide.rush(g, g.look, math.clamp(distance - b.order.fight.stops * b.size, 0, step.lunge), seconds)
    elseif how.kind == "Slam" then
        BossGlide.rush(g, g.look, b.lunge, seconds * BruteFight.SlamLands)
    elseif how.kind == "Slide" then
        BossGlide.rush(g, g.look, math.clamp(distance + PAST, SLIDES_LEAST, step.lunge), seconds)
    end
end

local function whileStriking(
    b: Brute,
    attack: Bosses.Attack,
    step: Bosses.AttackStep,
    how: BruteFight.Step,
    target: BasePart?,
    k: number
)
    local g = b.glide
    if how.kind == "Leap" then
        local mark = b.mark
        if mark ~= nil and not b.hasLanded then
            local over = math.clamp(k / BruteFight.LeapLands, 0, 1)
            local high = BruteFight.heightAt(b.order.fight.high * b.size, k)
            BossGlide.snap(g, b.from:Lerp(mark, over), g.look, high)
        end
    end
    local lands = BruteFight.landsAt(how.kind)
    if lands ~= nil and not b.hasLanded and k >= lands then
        land(b, attack, step, how, target)
    end
    if target == nil or b.hasHit or heightOf(b, target) > LOW_HIGH * b.size then
        return
    end
    local offset = flat(target.Position - g.root.Position)
    if how.kind == "Slide" then
        if offset.Magnitude <= step.width * b.size + PLAYER_RADIUS then
            b.hasHit = true
            hit(b, how.kind, attack, step, g.root.Position)
        end
    elseif how.kind == "Sweep" then
        local to = BruteFight.sweepAt(how, k)
        local own = g.root.CFrame:VectorToObjectSpace(offset)
        local angle = math.deg(math.atan2(own.X, -own.Z))
        local isNear = offset.Magnitude <= step.reach * b.size + PLAYER_RADIUS
        if isNear and BruteFight.passes(b.sweptTo, to, angle) then
            -- (A dash goes through it for good: it passes once.)
            b.hasHit = true
            hit(b, how.kind, attack, step, g.root.Position)
        end
        b.sweptTo = to
    end
end

local function onEvent(b: Brute, out: BossBrain.Output, target: BasePart?)
    local attack = out.attack
    if attack == nil then
        if out.event == "Ready" then
            set(b, "MoveStage", "")
        end
        return
    end
    local fight = b.order.fight
    if out.event == "Tell" or out.event == "AttackEnd" then
        -- What a slide leaves behind it.
        local last = if out.event == "Tell" then out.stepIndex - 1 else #attack.steps
        local before = BruteFight.stepOf(fight, attack.id, last)
        if before ~= nil and before.kind == "Slide" then
            local special = specialOf(b, "Charge", attack.steps[last].width * b.size)
            if special ~= nil then
                b.order.moved(special, b.from, BossGlide.place(b.glide))
            end
        end
        b.mark, b.lunge = nil, 0
        BossGlide.stop(b.glide, STOP_ACCEL)
    end
    if out.event == "Tell" then
        set(b, "Move", attack.id)
        set(b, "MoveStep", out.stepIndex)
        stage(b, "Tell", attack.steps[out.stepIndex].tell)
    elseif out.event == "Strike" then
        local how = BruteFight.stepOf(fight, attack.id, out.stepIndex)
        local step = attack.steps[out.stepIndex]
        if how ~= nil then
            onStrike(b, step, how, target)
            if how.kind == "Call" then
                local calls = b.calls
                b.calls = {}
                for _, call in calls do
                    task.spawn(call)
                end
            end
        end
        stage(b, "Strike", step.active)
    elseif out.event == "AttackEnd" then
        stage(b, "Recover", attack.recover)
    end
end

-- Between two blows it comes after you, and stops when it is near enough.
local function comeCloser(b: Brute, target: BasePart)
    local phase = b.order.fight.brain.phases[1]
    local g = b.glide
    local offset = flat(target.Position - g.root.Position)
    local distance = offset.Magnitude
    BossGlide.face(g, target.Position, b.order.fight.turns / b.order.pace)
    if distance <= phase.orbit * b.size then
        BossGlide.stop(g, phase.accel)
        return
    end
    local quick = if distance > 36 then phase.burstSpeed else b.order.enemy.definition.walkSpeed
    -- (It goes the way it faces, so it has to come round first.)
    BossGlide.want(g, g.look * quick * math.max(0, g.look:Dot(offset.Unit)), phase.accel)
end

local function update(b: Brute, dt: number)
    b.clock += dt / b.order.pace
    local fight, enemy = b.order.fight, b.order.enemy
    local target = Travel.livingRoot(b.order.player)
    local g = b.glide
    local call = fight.call
    if #b.calls > 0 and call ~= nil and b.brain.mode == "Stalk" then
        BossBrain.begin(b.brain, call, b.clock)
        onEvent(b, { event = "Tell", attack = call, stepIndex = 1 }, target)
    end
    local out = BossBrain.step(b.brain, fight.brain, {
        now = b.clock,
        targetDistance = if target ~= nil then flat(target.Position - g.root.Position).Magnitude else nil,
        healthFraction = enemy.health / math.max(enemy.definition.health, 1),
        roll = function()
            return random:NextNumber()
        end,
    })
    if out.event ~= "None" then
        onEvent(b, out, target)
    end
    local attack = b.brain.attack
    local step = if attack ~= nil and b.brain.stepIndex > 0 then attack.steps[b.brain.stepIndex] else nil
    local how = if attack ~= nil then BruteFight.stepOf(fight, attack.id, b.brain.stepIndex) else nil
    local since = b.clock - b.brain.modeSince
    local mode = b.brain.mode
    if mode == "Active" and attack ~= nil and step ~= nil and how ~= nil then
        BossGlide.hold(g)
        whileStriking(b, attack, step, how, target, math.clamp(since / step.active, 0, 1))
    elseif target == nil then
        BossGlide.stop(g, STOP_ACCEL)
    elseif mode == "Awaken" then
        BossGlide.face(g, target.Position, fight.turnsLate * 3)
    elseif mode == "Stalk" then
        comeCloser(b, target)
    elseif mode == "Recover" then
        BossGlide.stop(g, STOP_ACCEL)
        BossGlide.face(g, target.Position, fight.turnsLate)
    end
    if mode == "Tell" and step ~= nil and how ~= nil then
        local left = step.tell - since
        local isLate = left <= BruteFight.markedBefore(step.tell)
        if target ~= nil and b.mark == nil then
            BossGlide.face(g, target.Position, (if isLate then fight.turnsLate else fight.turnsBack) / b.order.pace)
        end
        if isLate and b.mark == nil and BruteFight.landsAt(how.kind) ~= nil then
            BossGlide.hold(g)
            fixMark(b, step, how, target, left)
        end
    end
    BossGlide.move(g, dt, function(point: Vector3): Vector3
        return b.order.clamp(point, KEEPS_AWAY * b.size)
    end)
    set(b, "State", mode)
end

-- It has been beaten: down to the floor, and still.
local function goDown(b: Brute)
    set(b, "MoveStage", "")
    local at = BossGlide.place(b.glide)
    if at.Y > b.order.ground + 0.1 then
        local path = BossGlide.fly(b.glide, inside(b, at), 0.4, function(k: number): number
            return k * k
        end)
        local ends = os.clock() + path.seconds + 0.1
        b.connection = RunService.Heartbeat:Connect(function(dt: number)
            if os.clock() > ends or b.glide.root.Parent == nil then
                Brute.stop(b)
                return
            end
            BossGlide.move(b.glide, dt, function(point: Vector3): Vector3
                return point
            end)
        end)
    end
end

-- Next time it can, it calls for help; `answered` runs when it does.
function Brute.call(b: Brute, answered: () -> ())
    table.insert(b.calls, answered)
end

-- It begins to fight. That ends by itself once it is beaten or gone.
function Brute.begin(order: Order): Brute
    local enemy = order.enemy
    local size = enemy.definition.scale / order.fight.scale
    local b: Brute = {
        order = order,
        glide = BossGlide.new(enemy.root, order.fight.tall * size / 2, order.ground),
        brain = BossBrain.new(0),
        size = size,
        clock = 0,
        sweptTo = 0,
        hasHit = false,
        hasLanded = false,
        mark = nil,
        lunge = 0,
        from = Vector3.zero,
        calls = {},
        connection = nil,
    }
    local target = Travel.livingRoot(order.player)
    if target ~= nil then
        BossGlide.snap(b.glide, enemy.root.Position, target.Position - enemy.root.Position)
    end
    set(b, "Floor", order.ground)
    BossBrain.awaken(b.brain, 0)
    b.connection = RunService.Heartbeat:Connect(function(dt: number)
        if enemy.root.Parent == nil then
            Brute.stop(b)
        elseif enemy.health <= 0 then
            Brute.stop(b)
            goDown(b)
        else
            update(b, dt)
        end
    end)
    return b
end

function Brute.stop(b: Brute)
    if b.connection ~= nil then
        b.connection:Disconnect()
        b.connection = nil
    end
end

return Brute
