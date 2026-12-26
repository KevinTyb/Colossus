--!strict

local CombatConfig = require("../src/shared/Config/CombatConfig")
local Drops = require("../src/shared/Combat/Drops")
local Enemies = require("../src/shared/Config/Enemies")
local Health = require("../src/shared/Combat/Health")
local Inventory = require("../src/shared/Inventory/Inventory")
local Strike = require("../src/shared/Combat/Strike")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual
local assertError = TestHelpers.assertError

-- Health

test("Health does not come back right after a hit", function()
    assertEqual(Health.regen(50, 100, 10, 12, 1), 50, "still in combat")
end)

test("Health comes back after the regen delay", function()
    local now = 10 + CombatConfig.RegenDelaySeconds
    assertEqual(Health.regen(50, 100, 10, now, 1), 50 + CombatConfig.RegenPerSecond, "one second of regen")
end)

test("Regen never goes above max and never revives", function()
    assertEqual(Health.regen(99, 100, nil, 100, 5), 100, "capped at max")
    assertEqual(Health.regen(0, 100, nil, 100, 5), 0, "a defeated player stays at zero")
end)

-- Strike

test("Strike damage comes from the gauntlet tier", function()
    assertEqual(Strike.damageFor(1), 3, "bare hands")
    assertEqual(Strike.damageFor(2), 25, "Tier II")
    assertEqual(Strike.damageFor(3), 40, "Tier III")
    assertError(function()
        Strike.damageFor(9)
    end, "unknown tier errors")
end)

test("Strike has a cooldown", function()
    assertEqual(Strike.isReady(nil, 0), true, "first strike")
    assertEqual(Strike.isReady(10, 10.1), false, "too soon")
    assertEqual(Strike.isReady(0, CombatConfig.StrikeCooldownSeconds), true, "ready again")
    local early = CombatConfig.StrikeCooldownSeconds - CombatConfig.StrikeServerSlack / 2
    assertEqual(Strike.isReady(0, early), false, "the client waits the full cooldown")
    assertEqual(Strike.isReady(0, early, CombatConfig.StrikeServerSlack), true, "the server allows for jitter")
end)

test("The sword combo runs left, right, overhead, then starts again", function()
    assertEqual(Strike.nextComboStep(nil, nil, 0), 1, "first click")
    assertEqual(Strike.nextComboStep(1, 10, 10.4), 2, "second click soon after")
    assertEqual(Strike.nextComboStep(2, 10, 10.4), 3, "third click")
    assertEqual(Strike.nextComboStep(3, 10, 10.4), 1, "round again after the overhead")
end)

test("The combo resets when the next click comes too late", function()
    local late = 10 + CombatConfig.ComboWindowSeconds + 0.05
    assertEqual(Strike.nextComboStep(1, 10, late), 1, "too late")
    assertEqual(Strike.nextComboStep(1, 10, late, 0.1), 2, "the server's slack still counts it")
end)

test("The overhead finisher hits hardest", function()
    assertEqual(Strike.comboMultiplier(1), 1, "first swing")
    assertEqual(Strike.comboMultiplier(3) > Strike.comboMultiplier(2), true, "finisher")
    assertEqual(Strike.comboMultiplier(9), 1, "unknown step")
end)

test("A charge only counts once held long enough, and caps when full", function()
    assertEqual(Strike.chargeFraction(nil, 5), 0, "never started")
    assertEqual(Strike.chargeFraction(5, 5 + CombatConfig.ChargeMinSeconds - 0.05), 0, "too short")
    assertEqual(Strike.chargeFraction(5, 5 + CombatConfig.ChargeFullSeconds * 3), 1, "capped")
    local half = Strike.chargeFraction(5, 5 + CombatConfig.ChargeFullSeconds / 2)
    assertEqual(half > 0 and half < 1, true, "partly charged")
end)

test("Charged damage climbs from the minimum to the full multiplier", function()
    assertEqual(Strike.chargedMultiplier(0), 1, "no charge")
    local low = CombatConfig.ChargeMinSeconds / CombatConfig.ChargeFullSeconds
    assertEqual(Strike.chargedMultiplier(low), CombatConfig.ChargeMinDamage, "shortest charge")
    assertEqual(Strike.chargedMultiplier(1), CombatConfig.ChargeFullDamage, "full charge")
end)

test("The dive hits all round its landing, harder with more charge", function()
    local hit = Strike.pickDiveTargets({
        { id = "behind", distance = 3, facing = -1 },
        { id = "edge", distance = CombatConfig.DiveRadius - 0.1, facing = 0 },
        { id = "far", distance = CombatConfig.DiveRadius + 1, facing = 1 },
    })
    assertEqual(#hit, 2, "in the circle, any side")
    assertEqual(Strike.diveMultiplier(0), CombatConfig.DiveMinDamage, "short charge")
    assertEqual(Strike.diveMultiplier(1), CombatConfig.DiveFullDamage, "full charge")
end)

test("A charged strike hits every enemy in front within the longer reach", function()
    local reach = CombatConfig.StrikeRange + CombatConfig.ChargeRangeBonus
    local hit = Strike.pickCleaveTargets({
        { id = "near", distance = 2, facing = 1 },
        { id = "edge", distance = reach - 0.5, facing = 0.5 },
        { id = "far", distance = reach + 1, facing = 1 },
        { id = "behind", distance = 2, facing = -0.9 },
    })
    assertEqual(#hit, 2, "two in reach and in front")
    assertEqual(hit[1], "near", "near one")
    assertEqual(hit[2], "edge", "edge one")
end)

test("Strike picks the closest enemy in range and in front", function()
    local target = Strike.pickTarget({
        { id = "far", distance = CombatConfig.StrikeRange + 1, facing = 1 },
        { id = "behind", distance = 2, facing = -0.9 },
        { id = "beside", distance = 4, facing = 0 },
        { id = "near", distance = 5, facing = 0.5 },
        { id = "nearer", distance = 3, facing = 0.9 },
    })
    assertEqual(target, "nearer", "closest valid enemy")
    assertEqual(
        Strike.pickTarget({ { id = "beside", distance = 4, facing = 0 } }),
        "beside",
        "an enemy at your side counts"
    )
    assertEqual(Strike.pickTarget({ { id = "behind", distance = 2, facing = -1 } }), nil, "nothing in front")
    assertEqual(Strike.pickTarget({ { id = "nan", distance = 0 / 0, facing = 1 } }), nil, "NaN distance is ignored")
end)

test("Damage stops at zero and reports the final blow once", function()
    local health, defeated = Strike.applyDamage(45, 25)
    assertEqual(health, 20, "first hit")
    assertEqual(defeated, false, "still standing")
    health, defeated = Strike.applyDamage(health, 25)
    assertEqual(health, 0, "never below zero")
    assertEqual(defeated, true, "final blow")
    health, defeated = Strike.applyDamage(health, 25)
    assertEqual(defeated, false, "no second final blow")
end)

test("Hits to defeat stay short with Tier II", function()
    local scavenger = Enemies.get("Scavenger")
    assertEqual(math.ceil(scavenger.health / Strike.damageFor(2)), 3, "Scavenger")
    local sentinel = Enemies.get("Sentinel")
    assertEqual(math.ceil(sentinel.health / Strike.damageFor(2)), 7, "Sentinel")
end)

test("Sizes scale health, damage, XP and reach", function()
    local base = Enemies.get("Scavenger")
    assertEqual(Enemies.resolve("Scavenger", "Normal"), base, "Normal is the base definition")
    local small = Enemies.resolve("Scavenger", "Small")
    local large = Enemies.resolve("Scavenger", "Large")
    assert(small.health < base.health and base.health < large.health, "health grows with size")
    assert(small.damage < base.damage and base.damage < large.damage, "damage grows with size")
    assert(small.xp < base.xp and base.xp < large.xp, "XP grows with size")
    assert(small.walkSpeed > base.walkSpeed and large.walkSpeed < base.walkSpeed, "small is quick, large is slow")
    assert(large.attackRange > base.attackRange, "large reaches further")
    assertEqual(large.scale, 1.5, "large model scale")
    assertEqual(large.displayName, "Hulking Scavenger", "large name")
    assert(large.attackRange < large.detectRange, "large still detects before it attacks")
    assertError(function()
        Enemies.resolve("Scavenger", "Giant" :: any)
    end, "unknown variant errors")
end)

test("Sizes change the level shown above the head", function()
    assertEqual(Enemies.resolve("Scavenger", "Small").level, 2, "Young Scavenger")
    assertEqual(Enemies.resolve("Scavenger", "Normal").level, 3, "Scavenger")
    assertEqual(Enemies.resolve("Scavenger", "Large").level, 4, "Hulking Scavenger")
    assertEqual(Enemies.resolve("Sentinel", "Small").level, 4, "Young Sentinel")
    assertEqual(Enemies.resolve("Sentinel", "Large").level, 6, "Hulking Sentinel")
end)

test("Threat compares enemy and player levels", function()
    assertEqual(Enemies.threat(3, 5), "Easy", "two below")
    assertEqual(Enemies.threat(3, 4), "Even", "one below")
    assertEqual(Enemies.threat(3, 3), "Even", "same level")
    assertEqual(Enemies.threat(4, 3), "Even", "one above")
    assertEqual(Enemies.threat(5, 3), "Hard", "two above")
end)

test("Size rolls are mostly normal", function()
    assertEqual(Enemies.rollVariant(0), "Small", "low roll")
    assertEqual(Enemies.rollVariant(0.5), "Normal", "middle roll")
    assertEqual(Enemies.rollVariant(0.99), "Large", "high roll")
end)

-- Drops

local function fixed(values: { number }): () -> number
    local i = 0
    return function()
        i += 1
        return values[(i - 1) % #values + 1]
    end
end

test("Drops roll each entry by its chance", function()
    local drops = Enemies.get("Scavenger").drops
    -- Scrap: chance roll 0, amount roll 0 -> min. Copper: chance roll 0.99 -> no copper.
    local result = Drops.roll(drops, fixed({ 0, 0, 0.99 }))
    assertEqual(Inventory.get(result, "MechanicalScrap"), drops[1].min, "minimum scrap")
    assertEqual(Inventory.get(result, "Copper"), 0, "no copper")
end)

test("Drop amounts stay within min and max", function()
    local drops = Enemies.get("Scavenger").drops
    local result = Drops.roll(drops, fixed({ 0, 0.999999, 0, 0.999999 }))
    assertEqual(Inventory.get(result, "MechanicalScrap"), drops[1].max, "maximum scrap")
    assertEqual(Inventory.get(result, "Copper"), drops[2].max, "maximum copper")
end)

-- Enemy config

test("Every enemy type is valid", function()
    for id, enemy in Enemies.definitions do
        assertEqual(enemy.id, id, "id matches its key")
        assert(enemy.health > 0 and enemy.damage > 0 and enemy.xp > 0, `{id} has positive stats`)
        assert(enemy.attackRange < enemy.detectRange, `{id} detects before it can attack`)
        assert(enemy.detectRange < enemy.leashRange, `{id} leash is longer than detection`)
        for _, drop in enemy.drops do
            assert(drop.min >= 1 and drop.max >= drop.min, `{id} drop amounts`)
            assert(drop.chance > 0 and drop.chance <= 1, `{id} drop chance`)
        end
    end
    assertEqual(Enemies.isEnemyTypeId("Scavenger"), true, "known id")
    assertEqual(Enemies.isEnemyTypeId("Dragon"), false, "unknown id")
    assertError(function()
        Enemies.get("Dragon" :: any)
    end, "unknown enemy errors")
end)

test("A Luminous Pool heals even mid-fight, up to full", function()
    local healed = Health.poolHeal(50, 100, 1)
    assert(healed > 50, "heals straight away")
    assertEqual(Health.poolHeal(99, 100, 1), 100, "never above max")
    assertEqual(Health.poolHeal(0, 100, 1), 0, "doesn't revive")
end)

test("Standing in a pool means inside its circle and near its surface", function()
    assert(Health.isInPool(3, 3, 0, 0, 0, 0, 6), "standing in it")
    assert(not Health.isInPool(7, 3, 0, 0, 0, 0, 6), "outside the circle")
    assert(not Health.isInPool(0, 20, 0, 0, 0, 0, 6), "jumping high above it")
    assert(not Health.isInPool(0, -10, 0, 0, 0, 0, 6), "below it")
end)

test("With infinite health a blow hurts, but never knocks you out", function()
    assertEqual(Health.neverOut(100, 100, 30), 70, "it still hurts")
    assertEqual(Health.neverOut(20, 100, 20), 100, "the last blow fills you up")
    assertEqual(Health.neverOut(5, 100, 60), 100, "so does a bigger one")
end)

TestHelpers.finish("Combat")
