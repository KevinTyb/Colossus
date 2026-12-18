--!strict

--[[
    The shared enemy brain: idle, chase, wind up, attack, a second attack (charge or
    slam) at the right distance, and walk home when led too far. Every enemy type runs
    this with its own numbers from Config/Enemies, and the Warden in M4 builds on it.

    Pure logic: the server measures distances and reads the clock, calls `step` a few
    times a second, then moves the enemy and applies any hit itself.
]]

local Cooldown = require("../Util/Cooldown")
local Enemies = require("../Config/Enemies")

export type Mode = "Idle" | "Chase" | "Windup" | "Return" | "SpecialWindup" | "Special"
-- Where the enemy should walk this step. "Keep" carries on with the current walk
-- (an idle stroll); "Stop" stands still.
export type Move = "Keep" | "Stop" | "Target" | "Home"
-- Something that just happened, for the server to act on. "Wander" asks the server
-- to pick a spot near home to stroll to, and to set `nextWanderAt`.
-- "SpecialWindup", "SpecialStart" and "SpecialEnd" mark the second attack (a charge or
-- a slam): the server starts the move at SpecialStart and resolves it at SpecialEnd.
export type Event =
    "None"
    | "Windup"
    | "Hit"
    | "Miss"
    | "Home"
    | "Wander"
    | "SpecialWindup"
    | "SpecialStart"
    | "SpecialEnd"

export type Brain = {
    mode: Mode,
    modeSince: number,
    lastAttackAt: number?,
    lastSpecialAt: number?,
    -- When an idle enemy next strolls somewhere. The server sets it after each stroll.
    nextWanderAt: number,
}

export type Input = {
    now: number,
    -- Distance to the closest living player, or nil if there is none nearby.
    targetDistance: number?,
    -- Distance from the enemy to its spawn point.
    homeDistance: number,
}

export type Output = { move: Move, event: Event }

local EnemyBrain = {}

-- How close counts as "home" when walking back.
EnemyBrain.HomeRadius = 3
-- A chase stops when the target gets this many times the detect range away.
EnemyBrain.LoseInterest = 1.5
-- A hit still lands if the target is within this many studs past the attack range,
-- so the hit isn't missed because of a step of lag; leaving properly still dodges it.
EnemyBrain.HitGrace = 1.5
-- A second attack never follows a normal one this quickly.
EnemyBrain.SpecialAfterAttack = 1

function EnemyBrain.new(now: number): Brain
    return { mode = "Idle", modeSince = now, lastAttackAt = nil, lastSpecialAt = nil, nextWanderAt = now }
end

local function enter(brain: Brain, mode: Mode, now: number)
    brain.mode = mode
    brain.modeSince = now
end

function EnemyBrain.step(brain: Brain, enemy: Enemies.EnemyDefinition, input: Input): Output
    local now = input.now
    local target = input.targetDistance

    if brain.mode == "Idle" then
        if target ~= nil and target <= enemy.detectRange then
            enter(brain, "Chase", now)
            return { move = "Target", event = "None" }
        end
        if now >= brain.nextWanderAt then
            return { move = "Keep", event = "Wander" }
        end
        return { move = "Keep", event = "None" }
    elseif brain.mode == "Chase" then
        local lost = target == nil or target > enemy.detectRange * EnemyBrain.LoseInterest
        if lost or input.homeDistance > enemy.leashRange then
            enter(brain, "Return", now)
            return { move = "Home", event = "None" }
        end
        local special = enemy.special
        if
            special ~= nil
            and target ~= nil
            and target >= special.minRange
            and target <= special.maxRange
            and Cooldown.isReady(brain.lastSpecialAt, now, special.cooldownSeconds)
            and Cooldown.isReady(brain.lastAttackAt, now, EnemyBrain.SpecialAfterAttack)
        then
            enter(brain, "SpecialWindup", now)
            return { move = "Stop", event = "SpecialWindup" }
        end
        local ready = Cooldown.isReady(brain.lastAttackAt, now, enemy.attackCooldownSeconds)
        if target ~= nil and target <= enemy.attackRange and ready then
            enter(brain, "Windup", now)
            return { move = "Stop", event = "Windup" }
        end
        return { move = if target ~= nil and target <= enemy.attackRange then "Stop" else "Target", event = "None" }
    elseif brain.mode == "Windup" then
        if now - brain.modeSince < enemy.windupSeconds then
            return { move = "Stop", event = "None" }
        end
        brain.lastAttackAt = now
        enter(brain, "Chase", now)
        local hit = target ~= nil and target <= enemy.attackRange + EnemyBrain.HitGrace
        return { move = "Stop", event = if hit then "Hit" else "Miss" }
    elseif brain.mode == "SpecialWindup" then
        local special = enemy.special
        if special == nil then
            enter(brain, "Chase", now)
            return { move = "Stop", event = "None" }
        end
        if now - brain.modeSince < special.windupSeconds then
            return { move = "Stop", event = "None" }
        end
        enter(brain, "Special", now)
        return { move = "Keep", event = "SpecialStart" }
    elseif brain.mode == "Special" then
        local special = enemy.special
        if special ~= nil and now - brain.modeSince < special.activeSeconds then
            -- The server drives the dash or the leap; nothing else happens meanwhile.
            return { move = "Keep", event = "None" }
        end
        brain.lastSpecialAt = now
        brain.lastAttackAt = now
        enter(brain, "Chase", now)
        return { move = "Stop", event = "SpecialEnd" }
    else
        -- Return: walks all the way home before it will chase again, so it can't be
        -- pulled back and forth at the edge of its leash.
        if input.homeDistance <= EnemyBrain.HomeRadius then
            enter(brain, "Idle", now)
            return { move = "Stop", event = "Home" }
        end
        return { move = "Home", event = "None" }
    end
end

return table.freeze(EnemyBrain)
