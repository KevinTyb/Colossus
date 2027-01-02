--!strict

--[[
    Carries out the blessings of a run in the dungeon (rules: Shared/Dungeon/Blessings). The run
    itself (DungeonService) hands them out, the player's blows (CombatService) come by here, and
    so does everything a machine of the run does to them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Blessings = require(Shared.Dungeon.Blessings)
local Remotes = require(Shared.Net.Remotes)
local WeeklyGoods = require(Shared.Expeditions.WeeklyGoods)

local Downed = require(script.Parent.Downed)
local EnemyService = require(script.Parent.EnemyService)
local Net = require(script.Parent.Net)

-- The last blow of the combo, or a charged one (a dive is one too).
export type Blow = "Usual" | "Third" | "Charged"

-- The client reads this for the dash (SprintController).
local DASH_WAIT = "DashWait"
-- Machines no larger than this can be thrown, at this speed (studs a second).
local THROWN_SCALE, THROWN_SPEED, THROWN_UP = 1, 55, 22
-- A moment between a machine that falls and its burst, so that a row of them runs along.
local BURST_AFTER = 0.18
-- Reaching up and down this far.
local LEVEL = 12

-- A second mending gets them up at once, or they lie there until a friend helps them up, or they
-- fall and the run is over for them.
export type Felled = "Mending" | "Down" | "Falls"

type Fire = { target: EnemyService.Target, perSecond: number, ends: number }
type State = {
    held: Blessings.Held,
    powers: Blessings.Powers,
    -- "Not yet" is still to come.
    lives: number,
    -- What becomes of them when a blow fells them (DungeonService).
    felled: () -> Felled,
    fires: { [string]: Fire },
    -- The dash whose dodge was paid for last (its GuardUntil).
    paidDash: number,
}

local DungeonPowers = {}

local states: { [Player]: State } = {}

local function show(player: Player, what: string, ...: any)
    if player.Parent ~= nil then
        Net.event(Remotes.Dungeon):FireClient(player, "Fx", what, ...)
    end
end

local function humanoidOf(player: Player): (Model?, Humanoid?)
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if character == nil or humanoid == nil or humanoid.Health <= 0 or Downed.is(player) then
        return nil, nil
    end
    return character, humanoid
end

local function heal(player: Player, amount: number, by: Blessings.BlessingId)
    local _, humanoid = humanoidOf(player)
    if humanoid ~= nil and amount > 0 and humanoid.Health < humanoid.MaxHealth then
        humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
        show(player, "Heal", by)
    end
end

local function flat(offset: Vector3): Vector3
    return Vector3.new(offset.X, 0, offset.Z)
end

-- How far a point is from the edge of it.
local function away(target: EnemyService.Target, point: Vector3): number
    local size = target.root.Size
    return math.max(0, flat(target.root.Position - point).Magnitude - math.max(size.X, size.Z) * 0.5)
end

-- Everything alive within so many studs, the nearest first.
local function near(point: Vector3, reach: number, except: { [string]: boolean }): { EnemyService.Target }
    local list: { EnemyService.Target } = {}
    for _, target in EnemyService.targets() do
        local isLevel = math.abs(target.root.Position.Y - point.Y) < LEVEL
        if not except[target.id] and isLevel and away(target, point) <= reach then
            table.insert(list, target)
        end
    end
    table.sort(list, function(a: EnemyService.Target, b: EnemyService.Target)
        return away(a, point) < away(b, point)
    end)
    return list
end

function DungeonPowers.of(player: Player): Blessings.Powers?
    local state = states[player]
    return if state ~= nil then state.powers else nil
end

-- A run begins, without any, or ends.
function DungeonPowers.begin(player: Player, felled: () -> Felled)
    local held: Blessings.Held = {}
    states[player] =
        { held = held, powers = Blessings.powers(held), lives = 0, felled = felled, fires = {}, paidDash = 0 }
end

function DungeonPowers.stop(player: Player)
    states[player] = nil
    player:SetAttribute(DASH_WAIT, nil)
end

function DungeonPowers.held(player: Player): Blessings.Held
    local state = states[player]
    return if state ~= nil then state.held else {}
end

function DungeonPowers.take(player: Player, id: Blessings.BlessingId): boolean
    local state = states[player]
    if state == nil or not Blessings.take(state.held, id) then
        return false
    end
    state.powers = Blessings.powers(state.held)
    if id == "NotYet" then
        state.lives += 1
    end
    player:SetAttribute(DASH_WAIT, state.powers.dashWait)
    return true
end

-- What a blow of the player's does besides: `hits` is what it struck, `from` where they stand
-- and `look` which way they face.
function DungeonPowers.struck(
    player: Player,
    hits: { EnemyService.Target },
    damage: number,
    from: Vector3,
    look: Vector3,
    blow: Blow
)
    local state = states[player]
    if state == nil then
        return
    end
    local powers = state.powers
    local done: { [string]: boolean } = {}
    for _, target in hits do
        done[target.id] = true
        if powers.ember > 0 then
            state.fires[target.id] = {
                target = target,
                perSecond = damage * powers.ember,
                ends = os.clock() + Blessings.EmberSeconds,
            }
            show(player, "Ember", target.model, Blessings.EmberSeconds)
        end
        if blow == "Charged" and powers.chargedReach > 0 then
            local enemy = EnemyService.get(target.id)
            if enemy ~= nil and enemy.definition.scale <= THROWN_SCALE and not enemy.root.Anchored then
                local out = flat(target.root.Position - from)
                local way = if out.Magnitude > 0.1 then out.Unit else look
                enemy.root.AssemblyLinearVelocity = way * THROWN_SPEED + Vector3.yAxis * THROWN_UP
            end
        end
    end
    if powers.wave > 0 and blow == "Third" then
        show(player, "Wave", from, look)
        for _, target in EnemyService.targets() do
            local offset = flat(target.root.Position - from)
            local along = offset:Dot(look)
            local size = target.root.Size
            local beside = (offset - look * along).Magnitude - math.max(size.X, size.Z) * 0.5
            local isLevel = math.abs(target.root.Position.Y - from.Y) < LEVEL
            if along > 0 and along < Blessings.WaveReach and beside < Blessings.WaveWide / 2 and isLevel then
                done[target.id] = true
                target.damage(player, math.round(damage * powers.wave))
            end
        end
    end
    local first = hits[1]
    if powers.leaps > 0 and first ~= nil then
        -- From one to the next.
        local at = first.root.Position
        for _ = 1, powers.leaps do
            local next = near(at, Blessings.LeapReach, done)[1]
            if next == nil then
                break
            end
            done[next.id] = true
            show(player, "Leap", at, next.root.Position)
            at = next.root.Position
            next.damage(player, math.round(damage * powers.leap))
        end
    end
end

-- A machine of the run has fallen here. `health` is what it had at first.
function DungeonPowers.fell(player: Player, at: Vector3, health: number)
    local state = states[player]
    if state == nil then
        return
    end
    heal(player, state.powers.fallHeals, "Harvest")
    if state.powers.burst <= 0 then
        return
    end
    task.delay(BURST_AFTER, function()
        if states[player] ~= state then
            return
        end
        show(player, "Burst", at)
        for _, target in near(at, Blessings.BurstReach, {}) do
            target.damage(player, math.round(health * state.powers.burst))
        end
    end)
end

-- What a blow does to the player, once their blessings have seen it. Thorns strike back at
-- `enemy` (nil if it was fire or the like).
function DungeonPowers.hurts(player: Player, enemy: EnemyService.Enemy?, amount: number): number
    local state = states[player]
    local character, humanoid = humanoidOf(player)
    if state == nil or character == nil or humanoid == nil then
        return amount
    end
    local left = amount * state.powers.hurt
    if state.powers.thorns > 0 and enemy ~= nil then
        local back = math.round(amount * state.powers.thorns)
        show(player, "Thorns", enemy.root.Position)
        -- (Not while the machines are being gone through.)
        task.defer(function()
            EnemyService.damage(enemy, player, back)
        end)
    end
    if left < humanoid.Health then
        return left
    end
    local isNotYet = state.lives > 0
    if isNotYet then
        state.lives -= 1
    else
        local becomes = state.felled()
        if becomes ~= "Mending" then
            return if becomes == "Down" then 0 else left
        end
    end
    humanoid.Health = humanoid.MaxHealth * (if isNotYet then Blessings.LifeShare else WeeklyGoods.MendingShare)
    -- (No dash, so nothing to pay for.)
    state.paidDash = os.clock() + Blessings.LifeSeconds
    character:SetAttribute("GuardUntil", state.paidDash)
    show(player, if isNotYet then "NotYet" else "Mending")
    return 0
end

-- A blow went through them as they dashed. Each dash is paid for once.
function DungeonPowers.dodged(player: Player)
    local state = states[player]
    local character = humanoidOf(player)
    if state == nil or character == nil then
        return
    end
    local guard = character:GetAttribute("GuardUntil")
    if type(guard) == "number" and guard ~= state.paidDash then
        state.paidDash = guard
        heal(player, state.powers.dodgeHeals, "CleanStep")
    end
end

function DungeonPowers.start()
    task.spawn(function()
        while true do
            task.wait(Blessings.EmberEvery)
            local now = os.clock()
            for player, state in states do
                for id, fire in state.fires do
                    if EnemyService.get(id) == nil or now > fire.ends then
                        state.fires[id] = nil
                    else
                        fire.target.damage(player, math.max(1, math.round(fire.perSecond * Blessings.EmberEvery)))
                    end
                end
            end
        end
    end)
end

return DungeonPowers
