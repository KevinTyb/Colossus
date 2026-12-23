--!strict

--[[
    The Gate Lion fight in the Undercroft (M4, docs 13-Gate-Lion.md).

    One Lion per server, kneeling before the Core's altar (the GateLionSpot mark). A
    player who walks into the arena and hasn't beaten it yet starts the fight, or joins
    the one under way: the portcullis drops behind them (their client closes it), and
    until the fight ends they can't leave; anyone who slips out is put back inside.
    The fight ends when the Lion falls or nobody is left fighting (they died or left),
    and then it kneels again, healed.

    Everyone who hurt it gets the Guardian Core and the GateLionDefeated flag: it stays
    down for them (their client shows it as grey stone), it no longer attacks them,
    and the Warden's Vault opens for them.

    The brain (Shared.Combat.BossBrain) picks the moves; this service moves the Lion,
    lands its hits and keeps its health. The clients animate it from its attributes:
    State, Phase, Gait (how it prowls), and Move, MoveStep, MoveStage, MoveAt (server
    time) and MoveSeconds for the move under way.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local BossBrain = require(Shared.Combat.BossBrain)
local Bosses = require(Shared.Config.Bosses)
local PlayerFlags = require(Shared.Config.PlayerFlags)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local QuestItems = require(Shared.Config.QuestItems)
local Remotes = require(Shared.Net.Remotes)

local CollisionGroups = require(script.Parent.Parent.World.CollisionGroups)
local EnemyModels = require(script.Parent.Parent.World.EnemyModels)
local EnemyService = require(script.Parent.EnemyService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local XpOrbService = require(script.Parent.XpOrbService)

local BOSS_ID: Bosses.BossId = "GateLion"
local DEFEATED_FLAG: PlayerFlags.FlagId = "GateLionDefeated"
local TICK_SECONDS = 0.1
-- How far past the arena's edge a fighter may stray before they're put back.
local LEAVE_MARGIN = 5
-- How far the Lion keeps from the walls.
local WALL_INSET = 7
-- How wide a berth it gives the piers.
local OBSTACLE_MARGIN = 5
-- The thrown spear's speed, there and back (studs a second).
local SPEAR_SPEED = 90
-- Hits are measured to the player's middle; this is the player's own size.
local PLAYER_RADIUS = 1.5

local definition = Bosses.get(BOSS_ID)

type Built = EnemyModels.Built

type Throw = {
    from: Vector3,
    to: Vector3,
    startedAt: number,
    duration: number,
    returning: boolean,
    -- When the spear turns round to fly back.
    returnAt: number,
    hit: { [Player]: boolean },
    lastTip: Vector3,
}

type Charge = { direction: Vector3, hit: { [Player]: boolean } }

type Prowl = { gait: "Burst" | "Circle" | "Hold", untilAt: number, side: number }

local BossService = {}

local built: Built? = nil
local spot: CFrame? = nil
local arena: BasePart? = nil
local entry: BasePart? = nil
local obstacles: { BasePart } = {}
local brain = BossBrain.new(os.clock())
local health = definition.health
local maxHealth = definition.health
local fighters: { [Player]: boolean } = {}
local attackers: { [Player]: boolean } = {}
local throw: Throw? = nil
local charge: Charge? = nil
local prowl: Prowl = { gait = "Hold", untilAt = 0, side = 1 }
local spear: BasePart? = nil
local spearHand: BasePart? = nil
local spearRest: CFrame = CFrame.identity
local resetAt: number? = nil
local random = Random.new()

local function serverNow(): number
    return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player: Player): BasePart?
    local character = player.Character
    if character == nil then
        return nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil
    end
    return root
end

local function hasBeaten(player: Player): boolean
    -- For testing in Studio: tick the Workspace attribute ReplayGateLion to fight again.
    if RunService:IsStudio() and workspace:GetAttribute("ReplayGateLion") == true then
        return false
    end
    local data = PlayerDataService.getData(player)
    return data ~= nil and data.Flags[DEFEATED_FLAG] == true
end

-- Inside the arena, or within `margin` studs of it.
local function inArena(position: Vector3, margin: number): boolean
    local box = arena
    if box == nil then
        return false
    end
    local p = box.CFrame:PointToObjectSpace(position)
    local half = box.Size / 2 + Vector3.new(margin, margin, margin)
    return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- The point, kept on the arena floor and away from its walls.
local function clampToArena(point: Vector3, y: number): Vector3
    local box = arena
    if box == nil then
        return point
    end
    local p = box.CFrame:PointToObjectSpace(point)
    local hx = box.Size.X / 2 - WALL_INSET
    local hz = box.Size.Z / 2 - WALL_INSET
    local clamped = box.CFrame:PointToWorldSpace(Vector3.new(math.clamp(p.X, -hx, hx), p.Y, math.clamp(p.Z, -hz, hz)))
    return Vector3.new(clamped.X, y, clamped.Z)
end

-- Where a straight walk from `from` to `goal` first runs into a pier (expanded by the
-- margin), as a distance along the way, or nil if the way is clear.
local function obstacleAlong(from: Vector3, goal: Vector3, margin: number): (number?, BasePart?)
    local way = flat(goal - from)
    local length = way.Magnitude
    if length < 0.1 then
        return nil, nil
    end
    local best: number? = nil
    local bestPart: BasePart? = nil
    for _, part in obstacles do
        -- A slab test in the pier's own frame, on the floor plane.
        local a = part.CFrame:PointToObjectSpace(from)
        local b = part.CFrame:PointToObjectSpace(goal)
        local hx = part.Size.X / 2 + margin
        local hz = part.Size.Z / 2 + margin
        local t0, t1 = 0, 1
        local clear = false
        for _, axis in { { a.X, b.X, hx }, { a.Z, b.Z, hz } } do
            local p0, p1, h = axis[1], axis[2], axis[3]
            local d = p1 - p0
            if math.abs(d) < 1e-6 then
                if math.abs(p0) > h then
                    clear = true
                end
            else
                local ta = (-h - p0) / d
                local tb = (h - p0) / d
                if ta > tb then
                    ta, tb = tb, ta
                end
                t0 = math.max(t0, ta)
                t1 = math.min(t1, tb)
                if t0 > t1 then
                    clear = true
                end
            end
        end
        if not clear then
            local at = t0 * length
            if best == nil or at < best then
                best = at
                bestPart = part
            end
        end
    end
    return best, bestPart
end

-- The next point to walk to on the way to `goal`, round any pier in the way.
local function steer(from: Vector3, goal: Vector3): Vector3
    local at, part = obstacleAlong(from, goal, OBSTACLE_MARGIN)
    if at == nil or part == nil then
        return goal
    end
    local centre = part.Position
    local way = flat(goal - from).Unit
    local side = Vector3.new(-way.Z, 0, way.X)
    -- Round whichever side of the pier is nearer the straight line.
    local sign = if side:Dot(flat(centre - from)) > 0 then -1 else 1
    local radius = math.max(part.Size.X, part.Size.Z) / 2 * 1.42 + OBSTACLE_MARGIN + 2
    local around = Vector3.new(centre.X, from.Y, centre.Z) + side * sign * radius
    return around
end

local function setAttributes(model: Model, values: { [string]: any })
    for key, value in values do
        model:SetAttribute(key, value)
    end
end

local function fx(kind: string, position: Vector3?, seconds: number?, radius: number?)
    local b = built
    if b ~= nil then
        Net.event(Remotes.BossFx):FireAllClients(b.model, kind, position, seconds, radius)
    end
end

local function tell(player: Player, kind: string, ...: any)
    if player.Parent ~= nil then
        Net.event(Remotes.BossEvent):FireClient(player, kind, ...)
    end
end

local function voice(text: string, speaker: string, seconds: number)
    for player in fighters do
        tell(player, "Voice", text, speaker, seconds)
    end
end

local function hitPlayer(player: Player, damage: number, push: Vector3?)
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if character == nil or humanoid == nil or humanoid.Health <= 0 then
        return
    end
    -- A dash at the right moment slips the hit.
    local guard = character:GetAttribute("GuardUntil")
    if type(guard) == "number" and os.clock() < guard then
        return
    end
    humanoid:TakeDamage(damage)
    character:SetAttribute("LastHitAt", os.clock())
    if push ~= nil then
        tell(player, "Knock", push)
    end
end

-- The living fighter nearest the Lion, and how far (flat) they are.
local function nearestFighter(position: Vector3): (Player?, number?)
    local best: Player? = nil
    local bestDistance: number? = nil
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil then
            local distance = flat(root.Position - position).Magnitude
            if bestDistance == nil or distance < bestDistance then
                best = player
                bestDistance = distance
            end
        end
    end
    return best, bestDistance
end

local function face(b: Built, point: Vector3, amount: number)
    local position = b.root.Position
    local look = flat(point - position)
    if look.Magnitude < 0.1 then
        return
    end
    local wanted = CFrame.lookAt(position, position + look)
    b.root.CFrame = b.root.CFrame:Lerp(wanted, amount)
end

local function stop(b: Built)
    b.humanoid:MoveTo(b.root.Position)
end

-- The spear back in the Lion's hand, wherever it was.
local function returnSpear()
    throw = nil
    local part = spear
    local hand = spearHand
    if part == nil or hand == nil then
        return
    end
    for _, child in part:GetChildren() do
        if child:IsA("WeldConstraint") and child.Name == "HandGrip" then
            return
        end
    end
    part.CFrame = hand.CFrame * spearRest
    part.Anchored = false
    local weld = Instance.new("WeldConstraint")
    weld.Name = "HandGrip"
    weld.Part0 = hand
    weld.Part1 = part
    weld.Parent = part
    local b = built
    if b ~= nil then
        b.model:SetAttribute("Unarmed", false)
    end
end

local function clearMoves(b: Built)
    charge = nil
    returnSpear()
    b.humanoid.WalkSpeed = definition.phases[brain.phase].walkSpeed
    b.humanoid.AutoRotate = true
    setAttributes(b.model, { Move = "", MoveStep = 0, MoveStage = "", Charged = false })
end

local function kneel(b: Built)
    local at = spot
    if at == nil then
        return
    end
    b.root.CFrame = CFrame.new(at.Position.X, b.root.Position.Y, at.Position.Z) * at.Rotation
    stop(b)
end

local function syncHealth(b: Built)
    setAttributes(b.model, { Health = health, MaxHealth = maxHealth })
end

-- Nobody is fighting any more: it kneels again, healed and as new.
local function resetFight()
    local b = built
    if b == nil then
        return
    end
    for player in fighters do
        tell(player, "End", b.model, false)
    end
    table.clear(fighters)
    table.clear(attackers)
    resetAt = nil
    BossBrain.reset(brain, os.clock())
    clearMoves(b)
    health = definition.health
    maxHealth = definition.health
    syncHealth(b)
    kneel(b)
    setAttributes(b.model, { State = brain.mode, Phase = 1, Gait = "Hold" })
end

local function join(player: Player)
    local b = built
    if b == nil or fighters[player] then
        return
    end
    fighters[player] = true
    if brain.mode == "Dormant" then
        maxHealth = Bosses.healthFor(definition, 1)
        health = maxHealth
        BossBrain.awaken(brain, os.clock())
        b.model:SetAttribute("AwakenAt", serverNow())
        fx("Roar", b.root.Position)
    else
        -- A late arrival makes it tougher, as if they'd been there from the start.
        local extra = math.round(definition.health * definition.healthPerExtraPlayer)
        maxHealth += extra
        health += extra
    end
    syncHealth(b)
    tell(player, "Start", b.model)
end

local function leave(player: Player, won: boolean)
    if not fighters[player] then
        return
    end
    fighters[player] = nil
    local b = built
    if b ~= nil then
        tell(player, "End", b.model, won)
    end
end

local function defeat()
    local b = built
    if b == nil then
        return
    end
    BossBrain.defeat(brain, os.clock())
    clearMoves(b)
    stop(b)
    health = 0
    syncHealth(b)
    b.model:SetAttribute("State", "Defeated")
    b.model:SetAttribute("DefeatedAt", serverNow())
    fx("Felled", b.root.Position)
    local questItem: QuestItems.QuestItemId = definition.questItem
    for player in attackers do
        local data = if player.Parent ~= nil then PlayerDataService.getData(player) else nil
        if data ~= nil then
            data.Flags[DEFEATED_FLAG] = true
            local gained = QuestItemSet.grant(data.QuestItems, questItem)
            XpOrbService.drop(player, b.root.Position, definition.xp)
            local text = if gained
                then `{definition.displayName} is at rest. The Guardian Core is yours.`
                else `{definition.displayName} is at rest.`
            PlayerDataService.notify(player, text, "Success")
            PlayerDataService.replicate(player)
        end
    end
    for player in fighters do
        leave(player, true)
    end
    table.clear(attackers)
    resetAt = os.clock() + definition.defeatSeconds
end

local function onDamaged(player: Player, amount: number)
    local b = built
    if b == nil or not fighters[player] or not BossBrain.canBeHurt(brain) then
        return
    end
    attackers[player] = true
    health = math.max(0, health - amount)
    syncHealth(b)
    if health <= 0 then
        defeat()
    end
end

-- A step's hit in a cone in front: the jab and the bash.
local function coneHit(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack)
    local position = b.root.Position
    local look = b.root.CFrame.LookVector
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and math.abs(root.Position.Y - position.Y) < 12 then
            local offset = flat(root.Position - position)
            -- The lunge carries the point further.
            if
                Bosses.inCone(offset.X, offset.Z, look.X, look.Z, step.reach + step.lunge + PLAYER_RADIUS, step.width)
            then
                local push = if attack.knockback > 0
                    then flat(look).Unit * attack.knockback + Vector3.new(0, attack.knockback * 0.35, 0)
                    else nil
                hitPlayer(player, step.damage, push)
            end
        end
    end
end

local function startLunge(b: Built, step: Bosses.AttackStep)
    if step.lunge <= 0 then
        stop(b)
        return
    end
    local position = b.root.Position
    local look = flat(b.root.CFrame.LookVector).Unit
    local goal = clampToArena(position + look * step.lunge, position.Y)
    local blocked = obstacleAlong(position, goal, 2)
    if blocked ~= nil then
        goal = position + look * math.max(0, blocked - 1)
    end
    b.humanoid.WalkSpeed = step.lunge / math.max(step.active, 0.05)
    b.humanoid:MoveTo(goal)
end

local function startCharge(b: Built, step: Bosses.AttackStep, target: Player?)
    local position = b.root.Position
    local root = if target ~= nil then rootOf(target) else nil
    local aim = if root ~= nil then flat(root.Position - position) else flat(b.root.CFrame.LookVector)
    local direction = if aim.Magnitude > 0.1 then aim.Unit else flat(b.root.CFrame.LookVector).Unit
    face(b, position + direction, 1)
    -- Straight on past where they stood, stopped by a pier or the wall.
    local goal = clampToArena(position + direction * step.reach, position.Y)
    local blocked = obstacleAlong(position, goal, 2.5)
    if blocked ~= nil then
        goal = position + direction * math.max(0, blocked - 1)
    end
    charge = { direction = direction, hit = {} }
    b.humanoid.AutoRotate = false
    b.humanoid.WalkSpeed = step.reach / math.max(step.active, 0.05)
    b.humanoid:MoveTo(goal)
end

local function chargeContact(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack)
    local current = charge
    if current == nil then
        return
    end
    local position = b.root.Position
    local reach = step.width + b.root.Size.X / 2
    for player in fighters do
        local root = rootOf(player)
        if
            root ~= nil
            and not current.hit[player]
            and flat(root.Position - position).Magnitude <= reach
            and math.abs(root.Position.Y - position.Y) < 10
        then
            current.hit[player] = true
            local push = current.direction * attack.knockback + Vector3.new(0, attack.knockback * 0.45, 0)
            hitPlayer(player, step.damage, push)
            fx("ChargeHit", root.Position)
        end
    end
end

-- The spear leaves the hand and flies at the target; it comes back later by itself.
local function startThrow(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack, target: Player?)
    local part = spear
    if part == nil then
        return
    end
    local from = part.Position
    local root = if target ~= nil then rootOf(target) else nil
    local aim = if root ~= nil then root.Position else from + b.root.CFrame.LookVector * step.reach
    local direction = (aim - from)
    if direction.Magnitude < 0.1 then
        return
    end
    direction = direction.Unit
    -- It flies until it meets the floor, a wall or a pier.
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local skip: { Instance } = { b.model }
    for _, player in Players:GetPlayers() do
        if player.Character ~= nil then
            table.insert(skip, player.Character)
        end
    end
    params.FilterDescendantsInstances = skip
    params.RespectCanCollide = true
    local result = workspace:Raycast(from, direction * step.reach, params)
    local to = if result ~= nil then result.Position - direction * 1.5 else from + direction * step.reach
    for _, child in part:GetChildren() do
        if child:IsA("WeldConstraint") and child.Name == "HandGrip" then
            child:Destroy()
        end
    end
    part.Anchored = true
    part.CFrame = CFrame.lookAt(from, from + direction)
    local duration = math.max((to - from).Magnitude / SPEAR_SPEED, 0.1)
    local now = os.clock()
    throw = {
        from = from,
        to = to,
        startedAt = now,
        duration = duration,
        returning = false,
        returnAt = now + duration + attack.returnAfter,
        hit = {},
        lastTip = from,
    }
    TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
        CFrame = CFrame.lookAt(to, to + direction),
    }):Play()
    b.model:SetAttribute("Unarmed", true)
    fx("Throw", to, duration)
end

-- The flying spear hurts whoever it passes through, once each way.
local function throwContact(step: Bosses.AttackStep)
    local current = throw
    local part = spear
    if current == nil or part == nil then
        return
    end
    local tip = part.Position
    local a, b = current.lastTip, tip
    current.lastTip = tip
    local segment = b - a
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and not current.hit[player] then
            local t = if segment.Magnitude > 1e-3
                then math.clamp((root.Position - a):Dot(segment) / segment:Dot(segment), 0, 1)
                else 0
            local closest = a + segment * t
            if (root.Position - closest).Magnitude <= step.width + PLAYER_RADIUS then
                current.hit[player] = true
                hitPlayer(player, step.damage, nil)
            end
        end
    end
end

local function updateThrow(now: number)
    local current = throw
    local part = spear
    local hand = spearHand
    if current == nil or part == nil or hand == nil then
        return
    end
    if not current.returning and now >= current.returnAt then
        -- Called back to the hand, and it cuts through anyone in the way again.
        current.returning = true
        table.clear(current.hit)
        local from = part.Position
        local to = (hand.CFrame * spearRest).Position
        local duration = math.max((to - from).Magnitude / SPEAR_SPEED, 0.1)
        current.from = from
        current.to = to
        current.startedAt = now
        current.duration = duration
        current.lastTip = from
        local direction = (from - to)
        local look = if direction.Magnitude > 0.1 then CFrame.lookAt(to, to + direction) else hand.CFrame * spearRest
        TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            CFrame = look,
        }):Play()
        fx("Return", from, duration)
    elseif current.returning and now >= current.startedAt + current.duration then
        returnSpear()
    end
end

-- Between attacks it prowls: fast bursts at its prey, a slow circle, a twitching pause.
local function updateProwl(b: Built, target: Player?, distance: number?, now: number)
    local phase = definition.phases[brain.phase]
    local root = if target ~= nil then rootOf(target) else nil
    if root == nil or distance == nil then
        prowl.gait = "Hold"
        stop(b)
        b.model:SetAttribute("Gait", "Hold")
        return
    end
    if now >= prowl.untilAt then
        local roll = random:NextNumber()
        if distance > 18 then
            prowl.gait = if roll < 0.6 then "Burst" elseif roll < 0.85 then "Circle" else "Hold"
        elseif distance < 7 then
            prowl.gait = if roll < 0.55 then "Circle" else "Hold"
        else
            prowl.gait = if roll < 0.4 then "Burst" elseif roll < 0.8 then "Circle" else "Hold"
        end
        if random:NextNumber() < 0.3 then
            prowl.side = -prowl.side
        end
        local seconds = if prowl.gait == "Burst"
            then random:NextNumber(0.35, 0.7)
            elseif prowl.gait == "Circle" then random:NextNumber(0.8, 1.6)
            else random:NextNumber(0.3, 0.8)
        prowl.untilAt = now + seconds
        b.model:SetAttribute("Gait", prowl.gait)
    end
    local position = b.root.Position
    local toward = flat(root.Position - position)
    local unit = if toward.Magnitude > 0.1 then toward.Unit else flat(b.root.CFrame.LookVector).Unit
    if prowl.gait == "Burst" then
        b.humanoid.AutoRotate = true
        b.humanoid.WalkSpeed = phase.burstSpeed
        local goal = Vector3.new(root.Position.X, position.Y, root.Position.Z) - unit * 5
        b.humanoid:MoveTo(steer(position, clampToArena(goal, position.Y)))
    elseif prowl.gait == "Circle" then
        b.humanoid.AutoRotate = false
        b.humanoid.WalkSpeed = phase.walkSpeed
        -- Round the prey at a striking distance, facing it.
        local away = -unit
        local angle = math.rad(35) * prowl.side
        local turned = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(away)
        local goal = Vector3.new(root.Position.X, position.Y, root.Position.Z) + turned * 12
        b.humanoid:MoveTo(steer(position, clampToArena(goal, position.Y)))
        face(b, root.Position, 0.35)
    else
        b.humanoid.AutoRotate = false
        stop(b)
        face(b, root.Position, 0.25)
    end
end

local function onEvent(b: Built, out: BossBrain.Output, target: Player?)
    local attack = out.attack
    local step = if attack ~= nil and out.stepIndex > 0 then attack.steps[out.stepIndex] else nil
    if out.event == "Ready" then
        returnSpear()
        clearMoves(b)
    elseif out.event == "Tell" and attack ~= nil and step ~= nil then
        stop(b)
        b.humanoid.AutoRotate = false
        local root = if target ~= nil then rootOf(target) else nil
        if root ~= nil then
            face(b, root.Position, 1)
        end
        setAttributes(b.model, {
            Move = attack.id,
            MoveStep = out.stepIndex,
            MoveStage = "Tell",
            MoveAt = serverNow(),
            MoveSeconds = step.tell,
            Charged = step.charged,
        })
        fx(if attack.kind == "Charge" then "Growl" else "Tell", b.root.Position, step.tell)
    elseif out.event == "Strike" and attack ~= nil and step ~= nil then
        setAttributes(b.model, { MoveStage = "Strike", MoveAt = serverNow(), MoveSeconds = step.active })
        if attack.kind == "Jab" or attack.kind == "Bash" then
            startLunge(b, step)
            coneHit(b, step, attack)
        elseif attack.kind == "Charge" then
            startCharge(b, step, target)
        elseif attack.kind == "Throw" then
            stop(b)
            startThrow(b, step, attack, target)
        end
        fx("Strike", b.root.Position, step.active)
    elseif out.event == "AttackEnd" and attack ~= nil then
        if attack.kind == "Charge" then
            charge = nil
            fx("Skid", b.root.Position, attack.recover)
        end
        stop(b)
        b.humanoid.WalkSpeed = definition.phases[brain.phase].walkSpeed
        setAttributes(b.model, { MoveStage = "Recover", MoveAt = serverNow(), MoveSeconds = attack.recover })
    elseif out.event == "PhaseChange" then
        clearMoves(b)
        stop(b)
        setAttributes(b.model, { Phase = brain.phase, PhaseAt = serverNow() })
        fx("Roar", b.root.Position, definition.phaseChangeSeconds)
        voice("Enough.", "Warden", 3)
    elseif out.event == "PhaseResume" then
        health = math.min(maxHealth, health + math.round(maxHealth * definition.phaseHeal))
        syncHealth(b)
    elseif out.event == "Plea" then
        clearMoves(b)
        stop(b)
        b.model:SetAttribute("PleaAt", serverNow())
        voice("Please... take me out of my misery...", "Gatekeeper", 4)
    elseif out.event == "PleaEnd" then
        fx("Roar", b.root.Position)
    end
end

local function updateFighters()
    local b = built
    if b == nil then
        return
    end
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if fighters[player] then
            if root == nil then
                -- Fallen: they wake at the Camp, out of the fight.
                leave(player, false)
            elseif not inArena(root.Position, LEAVE_MARGIN) then
                local back = entry
                if back ~= nil then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.CFrame = back.CFrame
                    tell(player, "Pulled")
                end
            end
        elseif
            root ~= nil
            and brain.mode ~= "Defeated"
            and inArena(root.Position, 0)
            and PlayerDataService.getData(player) ~= nil
            and not hasBeaten(player)
        then
            join(player)
        end
    end
    if next(fighters) == nil and brain.mode ~= "Dormant" and brain.mode ~= "Defeated" then
        resetFight()
    end
end

local function update(): boolean
    local b = built
    if b == nil then
        return true
    end
    local now = os.clock()
    updateFighters()
    if brain.mode == "Defeated" then
        if resetAt ~= nil and now >= resetAt then
            resetFight()
        end
        return true
    end
    if brain.mode == "Dormant" then
        return true
    end

    local target, distance = nearestFighter(b.root.Position)
    local out = BossBrain.step(brain, definition, {
        now = now,
        targetDistance = distance,
        healthFraction = health / math.max(maxHealth, 1),
        roll = function()
            return random:NextNumber()
        end,
    })
    if out.event ~= "None" then
        onEvent(b, out, target)
    end

    local attack = brain.attack
    local step = if attack ~= nil and brain.stepIndex > 0 then attack.steps[brain.stepIndex] else nil
    if brain.mode == "Stalk" then
        updateProwl(b, target, distance, now)
    elseif brain.mode == "Tell" and step ~= nil then
        -- It tracks its prey through most of the tell, then commits.
        local root = if target ~= nil then rootOf(target) else nil
        if root ~= nil and now - brain.modeSince < step.tell * 0.6 then
            face(b, root.Position, 0.5)
        end
    elseif brain.mode == "Active" and attack ~= nil and step ~= nil then
        if attack.kind == "Charge" then
            chargeContact(b, step, attack)
        end
    end
    if throw ~= nil and attack ~= nil and attack.kind == "Throw" then
        throwContact(attack.steps[1])
    end
    updateThrow(now)
    b.model:SetAttribute("State", brain.mode)
    return true
end

local function spawnLion(at: CFrame): Built?
    local ground = Vector3.new(at.Position.X, at.Position.Y - 0.5, at.Position.Z)
    local made: Built? = nil
    local template = EnemyModels.template("GateLion")
    if template ~= nil then
        local ok, result = pcall(EnemyModels.gateLionFromArt, template, ground)
        if ok then
            made = result
        else
            warn(`[BossService] The Gate Lion art failed, using the greybox: {result}`)
        end
    end
    if made == nil then
        made = EnemyModels.gateLion(ground)
    end
    return made
end

-- Finds the spear and keeps where it sits in the hand, so a thrown spear comes back to
-- the same grip; its other pieces ride on it.
local function setUpSpear(b: Built)
    local parts: { [string]: BasePart } = {}
    for _, d in b.model:GetDescendants() do
        if d:IsA("BasePart") then
            parts[d.Name] = d
        end
    end
    local find = parts :: { [string]: BasePart? }
    local part = find.Spear
    local hand = find.HandR
    if part == nil or hand == nil then
        return
    end
    spear = part
    spearHand = hand
    spearRest = hand.CFrame:ToObjectSpace(part.CFrame)
    for _, child in part:GetChildren() do
        if child:IsA("WeldConstraint") then
            child.Name = "HandGrip"
        end
    end
    for name, piece in parts do
        if name ~= "Spear" and string.sub(name, 1, 5) == "Spear" then
            for _, child in piece:GetChildren() do
                if child:IsA("WeldConstraint") then
                    child:Destroy()
                end
            end
            local weld = Instance.new("WeldConstraint")
            weld.Part0 = part
            weld.Part1 = piece
            weld.Parent = piece
        end
    end
    -- The brazier flail waits for phase 2.
    for name, piece in parts do
        if string.sub(name, 1, 5) == "Flail" or string.sub(name, 1, 11) == "ShieldShard" then
            piece.Transparency = 1
        end
    end
end

function BossService.start()
    local folder = Instance.new("Folder")
    folder.Name = "Bosses"
    folder.Parent = workspace

    local spotPart: Instance? = CollectionService:GetTagged("GateLionSpot")[1]
    if spotPart == nil or not spotPart:IsA("BasePart") then
        -- No Undercroft in this world (its art isn't imported): no fight.
        return
    end
    spot = spotPart.CFrame
    for _, part in CollectionService:GetTagged("BossArena") do
        if part:IsA("BasePart") and part:GetAttribute("Boss") == BOSS_ID then
            arena = part
        end
    end
    for _, part in CollectionService:GetTagged("BossEntry") do
        if part:IsA("BasePart") and part:GetAttribute("Boss") == BOSS_ID then
            entry = part
        end
    end
    for _, part in CollectionService:GetTagged("BossObstacle") do
        if part:IsA("BasePart") then
            table.insert(obstacles, part)
        end
    end
    if arena == nil then
        warn("[BossService] The Undercroft has no arena mark; the Gate Lion stays asleep")
        return
    end

    local made = spawnLion(spotPart.CFrame)
    if made == nil then
        return
    end
    built = made
    local model = made.model
    model.Name = "GateLion"
    -- Streams in whole, so the client animator always has every joint.
    model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
    setAttributes(model, {
        EnemyId = BOSS_ID,
        EnemyType = BOSS_ID,
        Boss = true,
        BossId = BOSS_ID,
        DisplayName = definition.displayName,
        Title = definition.title,
        Level = definition.level,
        Health = health,
        MaxHealth = maxHealth,
        State = "Dormant",
        Phase = 1,
        Gait = "Hold",
        Move = "",
        MoveStep = 0,
        MoveStage = "",
        MoveAt = 0,
        MoveSeconds = 0,
        Charged = false,
        Unarmed = false,
    })
    local box, boxSize = model:GetBoundingBox()
    model:SetAttribute("TopOffset", box.Position.Y + boxSize.Y / 2 - made.root.Position.Y)
    made.humanoid.WalkSpeed = definition.phases[1].walkSpeed
    for _, state in
        {
            Enum.HumanoidStateType.FallingDown,
            Enum.HumanoidStateType.Ragdoll,
            Enum.HumanoidStateType.Climbing,
            Enum.HumanoidStateType.Seated,
        }
    do
        made.humanoid:SetStateEnabled(state, false)
    end
    setUpSpear(made)
    CollisionGroups.assign(model, CollisionGroups.Enemies)
    CollectionService:AddTag(model, "Enemy")
    CollectionService:AddTag(model, "Boss")
    model.Parent = folder
    made.root:SetNetworkOwner(nil)
    kneel(made)

    EnemyService.addTarget({ id = BOSS_ID, model = model, root = made.root, damage = onDamaged })

    Players.PlayerRemoving:Connect(function(player: Player)
        fighters[player] = nil
        attackers[player] = nil
    end)

    task.spawn(function()
        while true do
            local ok, err = pcall(update)
            if not ok then
                warn(`[BossService] {err}`)
            end
            task.wait(TICK_SECONDS)
        end
    end)
end

return BossService
