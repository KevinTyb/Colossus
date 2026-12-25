--!strict

local BossBrain = require("../src/shared/Combat/BossBrain")
local TestHelpers = require("./TestHelpers")
local WardenFight = require("../src/shared/Config/WardenFight")
local WardenMoves = require("../src/shared/Config/WardenMoves")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local phase = WardenFight.brain.phases[1]

test("Every step of every attack has a kind and a shape", function()
    for _, attack in phase.attacks do
        local kinds = WardenFight.kinds[attack.id]
        local shapes = WardenMoves.shapes[attack.id]
        assert(kinds ~= nil and shapes ~= nil, `{attack.id} has both`)
        assertEqual(#kinds, #attack.steps, `{attack.id}: a kind for each step`)
        assertEqual(#shapes, #attack.steps, `{attack.id}: a shape for each step`)
    end
end)

test("Anything that hurts is told first, and leaves an opening after", function()
    for _, attack in phase.attacks do
        local before = 0
        for _, step in attack.steps do
            before += step.tell
            if step.damage > 0 then
                assert(before >= 0.75, `{attack.id} warns for {before} s`)
            end
            before += step.active
        end
        assert(attack.recover >= 1, `{attack.id} leaves {attack.recover} s`)
    end
end)

test("One finger opens for every eighth of his health", function()
    assertEqual(WardenFight.fingersOpen(1), 0, "all closed")
    assertEqual(WardenFight.fingersOpen(0.88), 0, "not yet")
    assertEqual(WardenFight.fingersOpen(0.875), 1, "the first")
    assertEqual(WardenFight.fingersOpen(0.5), 4, "half")
    assertEqual(WardenFight.fingersOpen(0), 8, "all of them")
end)

test("The chains and the dark come later in the fight", function()
    local brain = BossBrain.new(0)
    local function has(id: string, fraction: number): boolean
        for _, attack in BossBrain.choices(brain, WardenFight.brain, 25, 100, fraction) do
            if attack.id == id then
                return true
            end
        end
        return false
    end
    assert(has("Glide", 1) and has("Hook", 1), "from the start")
    assert(not has("Chains", 0.8) and has("Chains", 0.75), "chains at the second finger")
    assert(not has("LightsOut", 0.6) and has("LightsOut", 0.5), "the dark at the fourth")
end)

test("There is something he can do at any distance on the field", function()
    for distance = 0, 80, 4 do
        assert(#BossBrain.choices(BossBrain.new(0), WardenFight.brain, distance, 100, 1) > 0, `at {distance}`)
    end
end)

test("When his bar runs out he breaks off for the phase change", function()
    local brain = BossBrain.new(0)
    BossBrain.awaken(brain, 0)
    BossBrain.changePhase(brain, 5)
    assertEqual(brain.mode, "PhaseChange", "mode")
    assert(not BossBrain.canBeHurt(brain), "he can't be hurt meanwhile")
end)

test("The reaping cut sweeps right across in front, one way and then the other", function()
    for step = 1, 2 do
        local from = WardenMoves.at("ReapingCut", step, "Strike", 0).yaw
        local to = WardenMoves.at("ReapingCut", step, "Strike", 1).yaw
        assert(math.abs(from) > 90 and math.abs(to) > 90 and from * to < 0, `step {step} goes from {from} to {to}`)
        for _, angle in { -80, 0, 80 } do
            assert(WardenFight.passes(from, to, angle), `over {angle}`)
        end
    end
end)

test("A move joins up: each stage starts where the last one ended", function()
    for _, attack in phase.attacks do
        for step = 1, #attack.steps do
            local function same(a: WardenMoves.Key, b: WardenMoves.Key, where: string)
                for name, value in a :: any do
                    assert(math.abs(value - (b :: any)[name]) < 1e-6, `{attack.id} {step} {where}: {name}`)
                end
            end
            local at = WardenMoves.at
            same(at(attack.id, step, "Tell", 1), at(attack.id, step, "Strike", 0), "tell to strike")
            same(at(attack.id, step, "Strike", 1), at(attack.id, step, "Recover", 0), "strike to recover")
            if step > 1 then
                same(at(attack.id, step - 1, "Strike", 1), at(attack.id, step, "Tell", 0), "from the step before")
            end
        end
    end
end)

test("The gap between two of the chains' lines is wide enough to stand in", function()
    local apart = math.rad(WardenFight.ChainSpread)
    -- At the reach of his blade, halfway between two lines.
    local x, z = 25 * math.sin(apart / 2), 25 * math.cos(apart / 2)
    local distance = WardenFight.fromLine(x, z, 0, 1, 95)
    local width = 0
    for _, attack in phase.attacks do
        if attack.id == "Chains" then
            width = attack.steps[1].width
        end
    end
    assert(width > 0 and distance > width + 1.5, `{distance} studs clear of a line {width} wide`)
end)

test("His blade is where his sweeps are said to reach", function()
    for step = 1, 2 do
        for k = 0, 1, 0.1 do
            local _, out = WardenMoves.blade(WardenMoves.at("ReapingCut", step, "Strike", k))
            local reach = phase.attacks[1].steps[step].reach
            assert(out < reach and out > reach - 14, `step {step} at {k}: {out} of {reach}`)
        end
    end
end)

test("A blow that lands all at once lands before its swing is over", function()
    for id, kinds in WardenFight.kinds do
        for _, kind in kinds do
            local at: number? = (WardenFight.lands :: any)[kind]
            if kind == "Rise" or kind == "Hook" or kind == "Butt" or kind == "Cleave" then
                assert(at ~= nil and at > 0 and at < 1, `{id}: {kind}`)
            end
        end
    end
end)

TestHelpers.finish("WardenFight")
