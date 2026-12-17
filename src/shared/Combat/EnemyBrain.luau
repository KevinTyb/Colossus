--!strict

--[[
    The shared enemy brain: idle, chase, wind up, attack, and walk home when led too
    far. Every enemy type runs this with its own numbers from Config/Enemies, and the
    Warden in M4 builds on it.

    Pure logic: the server measures distances and reads the clock, calls `step` a few
    times a second, then moves the enemy and applies any hit itself.
]]

local Cooldown = require("../Util/Cooldown")
local Enemies = require("../Config/Enemies")

export type Mode = "Idle" | "Chase" | "Windup" | "Return"
-- Where the enemy should walk this step. "Keep" carries on with the current walk
-- (an idle stroll); "Stop" stands still.
export type Move = "Keep" | "Stop" | "Target" | "Home"
-- Something that just happened, for the server to act on. "Wander" asks the server
-- to pick a spot near home to stroll to, and to set `nextWanderAt`.
export type Event = "None" | "Windup" | "Hit" | "Miss" | "Home" | "Wander"

export type Brain = {
    mode: Mode,
    modeSince: number,
    lastAttackAt: number?,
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

function EnemyBrain.new(now: number): Brain
    return { mode = "Idle", modeSince = now, lastAttackAt = nil, nextWanderAt = now }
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
