--!strict

local BossBrain = require("../src/shared/Combat/BossBrain")
local Bosses = require("../src/shared/Config/Bosses")
local DuelFight = require("../src/shared/Config/DuelFight")
local DuelMoves = require("../src/shared/Config/DuelMoves")
local MovementConfig = require("../src/shared/Config/MovementConfig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local attacks: { Bosses.Attack } = DuelFight.brain.phases[1].attacks

local function flurryAt(attack: Bosses.Attack, step: number): boolean
    return DuelFight.kindOf(attack.id, step) == "Flurry"
end

test("Every step has a kind and a shape, and you can see it coming", function()
    for _, attack in attacks do
        assertEqual(#DuelFight.kinds[attack.id], #attack.steps, `{attack.id}: kinds`)
        assertEqual(#DuelMoves.shapes[attack.id], #attack.steps, `{attack.id}: shapes`)
        for i, step in attack.steps do
            local kind = DuelFight.kindOf(attack.id, i)
            if step.damage > 0 then
                -- (The second cut of a row follows the first one.)
                assert(step.tell >= (if i == 1 then 0.6 else 0.3), `{attack.id} {i}: {step.tell} s`)
                assert(step.reach > 0, `{attack.id} {i}: reaches nowhere`)
            else
                assert(kind == "Rise" or kind == "Back", `{attack.id} {i}: does nothing`)
            end
        end
        assert(attack.recover >= 1, `{attack.id}: an opening`)
    end
    assertEqual(DuelFight.kindOf("Nothing", 1), nil, "no such attack")
end)

test("The blade passes over everybody a cut can hit", function()
    for _, attack in attacks do
        for i, step in attack.steps do
            if DuelFight.kindOf(attack.id, i) == "Cut" then
                local from = DuelMoves.blade(DuelMoves.at(attack.id, i, "Strike", 0))
                local to = DuelMoves.blade(DuelMoves.at(attack.id, i, "Strike", 1))
                for angle = -step.width / 2, step.width / 2, 5 do
                    assert(DuelFight.passes(from, to, angle), `{attack.id} {i}: not at {angle} ({from} to {to})`)
                end
            end
        end
    end
end)

test("Passing over an angle counts through a whole turn", function()
    assertEqual(DuelFight.passes(-90, 90, 0), true, "ahead")
    assertEqual(DuelFight.passes(90, -90, 45), true, "the other way")
    assertEqual(DuelFight.passes(-90, 90, 120), false, "behind")
    assertEqual(DuelFight.passes(78, -282, -170), true, "all the way round")
    assertEqual(DuelFight.passes(300, 400, 10), true, "past a whole turn")
    assertEqual(DuelFight.passes(300, 340, 10), false, "not as far")
end)

test("A thrust hits who is on its line", function()
    assertEqual(DuelFight.fromBlade(0, 8, 2, 13), 0, "on it")
    assertEqual(DuelFight.fromBlade(3, 8, 2, 13), 3, "beside it")
    assertEqual(DuelFight.fromBlade(0, 16, 2, 13), 3, "before its point")
    assertEqual(DuelFight.fromBlade(0, -5, 2, 13), 3, "behind her")
end)

test("One shape goes over into the next without a jump", function()
    for _, attack in attacks do
        local last = DuelMoves.Ready
        local function near(key: DuelMoves.Key, what: string)
            last = DuelMoves.said(last, key)
            for name, value in key :: any do
                local before = (last :: any)[name]
                if name == "spin" then
                    before = (before - value) % 360
                    assert(before < 0.5 or before > 359.5, `{what}: spin {before}`)
                else
                    assert(math.abs(value - before) < 0.05, `{what}: {name} from {before} to {value}`)
                end
            end
        end
        for i = 1, #attack.steps do
            local isFlurry = flurryAt(attack, i)
            near(DuelMoves.at(attack.id, i, "Tell", 0), `{attack.id} {i} tell`)
            last = DuelMoves.at(attack.id, i, "Tell", 1)
            near(DuelMoves.at(attack.id, i, "Strike", 0, isFlurry), `{attack.id} {i} strike`)
            last = DuelMoves.at(attack.id, i, "Strike", 1, isFlurry)
        end
        near(DuelMoves.at(attack.id, #attack.steps, "Recover", 0), `{attack.id} recover`)
        last = DuelMoves.at(attack.id, #attack.steps, "Recover", 1)
        near(DuelMoves.Ready, `{attack.id} back`)
    end
end)

test("A blow hits with her arm out straight, and none of it stands still before it's over", function()
    for _, attack in attacks do
        for i in attack.steps do
            local kind = DuelFight.kindOf(attack.id, i)
            if kind == "Cut" or kind == "Thrust" or kind == "Flurry" then
                for k = 0.55, 1, 0.05 do
                    local shape = DuelMoves.at(attack.id, i, "Strike", k, kind == "Flurry")
                    assert(shape.straight > 0.98, `{attack.id} {i} at {k}: {shape.straight}`)
                end
            end
            if kind == "Cut" then
                local before = DuelMoves.blade(DuelMoves.at(attack.id, i, "Strike", 0.9))
                local after = DuelMoves.blade(DuelMoves.at(attack.id, i, "Strike", 1))
                assert(math.abs(after - before) > 10, `{attack.id} {i}: stops dead`)
            end
        end
    end
end)

test("Her dance hurts, but nobody who dashes once and walks falls to it", function()
    for _, attack in attacks do
        if attack.id ~= "Dance" then
            continue
        end
        local tick = attack.tick or 1
        local all = 0
        for i, step in attack.steps do
            if flurryAt(attack, i) then
                local hits = math.floor(step.active / tick)
                assert(hits * step.damage < 60, `burst {i}: {hits * step.damage}`)
                all += hits * step.damage
            end
        end
        assert(all > 90, `standing in all of it: {all}`)
        -- Between the first storm and the last the dash is ready again.
        local between = attack.steps[2].active + attack.steps[3].tell + attack.steps[3].active + attack.steps[4].tell
        assert(between > MovementConfig.DashCooldownSeconds, `{between} s`)
    end
end)

test("She always finds something to do, wherever you are", function()
    local brain = BossBrain.new(0)
    BossBrain.awaken(brain, 0)
    local seen: { [string]: boolean } = {}
    local state = 11
    local function roll(): number
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end
    local idle, longest = 0, 0
    local now = 0
    while now < 600 do
        now += 0.05
        local distance = 6 + 25 * (1 + math.sin(now / 7))
        local out = BossBrain.step(brain, DuelFight.brain, {
            now = now,
            targetDistance = distance,
            healthFraction = 1 - now / 700,
            roll = roll,
        })
        if out.event == "Tell" and out.attack ~= nil then
            seen[out.attack.id] = true
        end
        idle = if brain.mode == "Stalk" then idle + 0.05 else 0
        longest = math.max(longest, idle)
    end
    for _, attack in attacks do
        assert(seen[attack.id], `{attack.id} never comes`)
    end
    assert(longest < 5, `she waited for {longest} s`)
end)

TestHelpers.finish("DuelFight")
