--!strict

local EnemyBrain = require("../src/shared/Combat/EnemyBrain")
local Enemies = require("../src/shared/Config/Enemies")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local scavenger = Enemies.get("Scavenger")

local function step(brain: EnemyBrain.Brain, now: number, target: number?, home: number?): EnemyBrain.Output
    return EnemyBrain.step(brain, scavenger, { now = now, targetDistance = target, homeDistance = home or 0 })
end

test("An idle enemy ignores players out of range", function()
    local brain = EnemyBrain.new(0)
    brain.nextWanderAt = 100
    local out = step(brain, 1, scavenger.detectRange + 1)
    assertEqual(out.move, "Keep", "carries on with any stroll")
    assertEqual(out.event, "None", "not time to wander yet")
    assertEqual(brain.mode, "Idle", "still idle")
    step(brain, 2, nil)
    assertEqual(brain.mode, "Idle", "no players")
end)

test("An enemy chases a player who comes close", function()
    local brain = EnemyBrain.new(0)
    local out = step(brain, 1, scavenger.detectRange - 1)
    assertEqual(brain.mode, "Chase", "chasing")
    assertEqual(out.move, "Target", "moves to the player")
end)

test("In reach, it winds up and then hits", function()
    local brain = EnemyBrain.new(0)
    step(brain, 1, 10)
    local out = step(brain, 2, scavenger.attackRange - 1)
    assertEqual(out.event, "Windup", "telegraph starts")
    assertEqual(brain.mode, "Windup", "winding up")
    out = step(brain, 2 + scavenger.windupSeconds / 2, scavenger.attackRange - 1)
    assertEqual(out.event, "None", "still winding up")
    out = step(brain, 2 + scavenger.windupSeconds, scavenger.attackRange - 1)
    assertEqual(out.event, "Hit", "the hit lands")
    assertEqual(brain.mode, "Chase", "back to chasing")
end)

test("Stepping away during the wind-up dodges the hit", function()
    local brain = EnemyBrain.new(0)
    step(brain, 1, 10)
    step(brain, 2, scavenger.attackRange - 1)
    local out = step(brain, 2 + scavenger.windupSeconds, scavenger.attackRange + EnemyBrain.HitGrace + 1)
    assertEqual(out.event, "Miss", "dodged")
end)

test("It waits for its attack cooldown", function()
    local brain = EnemyBrain.new(0)
    step(brain, 1, 10)
    step(brain, 2, 3)
    local hitAt = 2 + scavenger.windupSeconds
    step(brain, hitAt, 3)
    local out = step(brain, hitAt + 0.1, 3)
    assertEqual(out.event, "None", "cooling down")
    assertEqual(out.move, "Stop", "stays in reach without pushing into the player")
    out = step(brain, hitAt + scavenger.attackCooldownSeconds, 3)
    assertEqual(out.event, "Windup", "attacks again")
end)

test("Led past its leash it walks home, then idles", function()
    local brain = EnemyBrain.new(0)
    step(brain, 1, 10)
    local out = step(brain, 2, 10, scavenger.leashRange + 1)
    assertEqual(brain.mode, "Return", "gives up")
    assertEqual(out.move, "Home", "walks home")
    out = step(brain, 3, 2, 20)
    assertEqual(out.move, "Home", "ignores players on the way home")
    out = step(brain, 4, nil, EnemyBrain.HomeRadius)
    assertEqual(out.event, "Home", "arrives home")
    assertEqual(brain.mode, "Idle", "idle again")
end)

test("It gives up when the player runs far away", function()
    local brain = EnemyBrain.new(0)
    step(brain, 1, 10)
    step(brain, 2, scavenger.detectRange * EnemyBrain.LoseInterest + 1, 10)
    assertEqual(brain.mode, "Return", "lost interest")
    local other = EnemyBrain.new(0)
    step(other, 1, 10)
    step(other, 2, nil, 10)
    assertEqual(other.mode, "Return", "target gone")
end)

test("An idle enemy strolls when its pause is over", function()
    local brain = EnemyBrain.new(0)
    local out = step(brain, 0, nil)
    assertEqual(out.event, "Wander", "first stroll right away")
    brain.nextWanderAt = 5
    out = step(brain, 3, nil)
    assertEqual(out.event, "None", "pausing")
    out = step(brain, 5, nil)
    assertEqual(out.event, "Wander", "strolls again")
    assertEqual(brain.mode, "Idle", "still idle while strolling")
end)

test("A Scavenger at mid range winds up a charge, dashes, then goes back to chasing", function()
    local special = scavenger.special :: Enemies.Special
    assertEqual(special.kind, "Charge", "Scavengers charge")
    local brain = EnemyBrain.new(0)
    step(brain, 1, special.maxRange - 1)
    assertEqual(brain.mode, "Chase", "spotted first")
    local out = step(brain, 1.1, special.maxRange - 1)
    assertEqual(out.event, "SpecialWindup", "telegraph")
    assertEqual(out.move, "Stop", "stands still to wind up")
    out = step(brain, 1.1 + special.windupSeconds / 2, 12)
    assertEqual(out.event, "None", "still winding up")
    local start = 1.1 + special.windupSeconds
    out = step(brain, start, 12)
    assertEqual(out.event, "SpecialStart", "goes")
    assertEqual(brain.mode, "Special", "charging")
    out = step(brain, start + special.activeSeconds / 2, 2)
    assertEqual(out.move, "Keep", "the server drives the charge")
    out = step(brain, start + special.activeSeconds, 2)
    assertEqual(out.event, "SpecialEnd", "the charge ends")
    assertEqual(brain.mode, "Chase", "back to chasing")
end)

test("The second attack waits for its cooldown and isn't used out of range", function()
    local special = scavenger.special :: Enemies.Special
    local brain = EnemyBrain.new(0)
    brain.lastSpecialAt = 0
    step(brain, 1, 20)
    local function eventAt(now: number, target: number): string
        return step(brain, now, target).event
    end
    assert(eventAt(2, 20) ~= "SpecialWindup", "still on cooldown")
    assert(eventAt(special.cooldownSeconds + 1, special.maxRange + 5) ~= "SpecialWindup", "too far for a charge")
    assertEqual(eventAt(special.cooldownSeconds + 1.1, 3), "Windup", "too close for a charge: a normal attack")
end)

test("A Sentinel slams; damage falls off from the centre", function()
    local sentinel = Enemies.get("Sentinel")
    local slam = sentinel.special :: Enemies.Special
    assertEqual(slam.kind, "Slam", "Sentinels slam")
    assertEqual(Enemies.slamDamage(slam, 0), slam.damage, "full at the centre")
    assertEqual(Enemies.slamDamage(slam, slam.radius * 0.4), slam.damage, "full near the centre")
    local edge = Enemies.slamDamage(slam, slam.radius)
    assert(edge < slam.damage and edge >= 1, `less at the edge ({edge})`)
    assertEqual(Enemies.slamDamage(slam, slam.radius + 0.1), 0, "none outside")
    local brain = EnemyBrain.new(0)
    local function sentinelStep(now: number, target: number): EnemyBrain.Output
        return EnemyBrain.step(brain, sentinel, { now = now, targetDistance = target, homeDistance = 0 })
    end
    sentinelStep(1, 12)
    assertEqual(sentinelStep(1.1, 12).event, "SpecialWindup", "slam telegraph")
end)

test("Big enemies' second attacks reach further and hit harder", function()
    local normal = Enemies.get("Sentinel").special :: Enemies.Special
    local large = Enemies.resolve("Sentinel", "Large").special :: Enemies.Special
    assert(large.radius > normal.radius, "bigger shockwave")
    assert(large.damage > normal.damage, "harder slam")
    assert(table.isfrozen(large), "frozen")
end)

TestHelpers.finish("EnemyBrain")
