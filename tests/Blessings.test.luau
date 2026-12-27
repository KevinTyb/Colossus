--!strict

local Blessings = require("../src/shared/Dungeon/Blessings")
local Dash = require("../src/shared/Movement/Dash")
local MovementConfig = require("../src/shared/Config/MovementConfig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function rolls(seed: number): () -> number
    local state = seed
    return function()
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end
end

test("Three to choose from, all different", function()
    local seen: { [string]: boolean } = {}
    for seed = 1, 400 do
        local offered = Blessings.offer({}, rolls(seed * 7919))
        assertEqual(#offered, 3, `seed {seed}`)
        assert(offered[1] ~= offered[2] and offered[2] ~= offered[3] and offered[1] ~= offered[3], `seed {seed}`)
        for _, id in offered do
            seen[id :: string] = true
        end
    end
    for _, blessing in Blessings.list do
        assert(seen[blessing.id :: string], `{blessing.name} never comes`)
    end
end)

test("What you can't take any more isn't offered", function()
    local held: Blessings.Held = {}
    local next, taken = rolls(77), 0
    while true do
        local offered = Blessings.offer(held, next)
        if #offered == 0 then
            break
        end
        for _, id: Blessings.BlessingId in offered do
            assert(Blessings.countOf(held, id) < Blessings.get(id).most, `{id} again`)
        end
        assert(Blessings.take(held, offered[1]), "it can be taken")
        taken += 1
        assert(taken < 200, "it ends")
    end
    local all = 0
    for _, blessing in Blessings.list do
        all += blessing.most
        assertEqual(Blessings.countOf(held, blessing.id), blessing.most, blessing.name)
        assertEqual(Blessings.take(held, blessing.id), false, `{blessing.name} is full`)
    end
    assertEqual(taken, all, "every one of them")
    -- A full run has twelve rooms, so there is always something new to choose.
    assert(all > 24, "enough for two full runs")
end)

test("Without any, nothing changes", function()
    local powers = Blessings.powers({})
    assertEqual(powers.damage * powers.charged * powers.hurt * powers.dashWait, 1, "as always")
    local extra = powers.wave + powers.leap + powers.leaps + powers.thorns + powers.ember + powers.burst
    assertEqual(extra + powers.dodgeHeals + powers.fallHeals + powers.lives + powers.chargedReach, 0, "nothing more")
end)

test("Every blessing helps, each time you take it, and none runs wild", function()
    for _, blessing in Blessings.list do
        local before = Blessings.powers({})
        for count = 1, blessing.most do
            local now = Blessings.powers({ [blessing.id] = count } :: any)
            local better = false
            for key, value in now :: any do
                local was = (before :: any)[key]
                local isLess = key == "hurt" or key == "dashWait"
                assert(if isLess then value <= was else value >= was, `{blessing.name} {count}: {key} is worse`)
                better = better or value ~= was
            end
            assert(better, `{blessing.name} {count} does nothing`)
            before = now
        end
    end
    -- Two of them, as strong as they get, never do more than about two and a half blows in one.
    for _, one in Blessings.list do
        for _, two in Blessings.list do
            local powers = Blessings.powers({ [one.id] = one.most, [two.id] = two.most } :: any)
            local blow = powers.damage * (1 + powers.wave / 3 + powers.ember * Blessings.EmberSeconds)
            assert(blow < 3.4, `{one.name} and {two.name}: {blow}`)
            assert(powers.hurt > 0.5, `{one.name} and {two.name}: you still feel it`)
            assert(powers.thorns <= 1.5, `{one.name} and {two.name}: standing still doesn't win`)
        end
    end
end)

test("Quick feet dash again sooner", function()
    local wait = Blessings.powers({ QuickFeet = 1 } :: any).dashWait
    local level, full = MovementConfig.DashUnlockLevel, MovementConfig.DashCooldownSeconds
    assertEqual((Dash.canDash(level, 0, full * 0.6)), false, "not yet as usual")
    assertEqual((Dash.canDash(level, 0, full * 0.6, wait)), true, "but with it")
end)

test("They are written in one line", function()
    assertEqual(Blessings.written({}), "", "none")
    local held = { Ember = 2, Wave = 1 } :: any
    assertEqual(Blessings.written(held), "Wave  ·  Ember II", "in the order of the list")
    assertEqual(Blessings.isBlessing("Wave"), true, "one of them")
    assertEqual(Blessings.isBlessing("Money"), false, "not one of them")
end)

TestHelpers.finish("Blessings")
