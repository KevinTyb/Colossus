--!strict

local BossBrain = require("../src/shared/Combat/BossBrain")
local Bosses = require("../src/shared/Config/Bosses")
local TestHelpers = require("./TestHelpers")
local WardenStorm = require("../src/shared/Config/WardenStorm")
local WardenStormMoves = require("../src/shared/Config/WardenStormMoves")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local phase = WardenStorm.brain.phases[1]
local STAGES: { WardenStormMoves.Stage } = { "Tell", "Strike", "Recover" }

type Arm = "R" | "L"

local function find(id: string): Bosses.Attack
    for _, attack in phase.attacks do
        if attack.id == id then
            return attack
        end
    end
    error(`no attack {id}`)
end

test("Every step of every attack has a kind and a shape", function()
    for _, attack in phase.attacks do
        local steps, shapes = WardenStorm.steps[attack.id], WardenStormMoves.shapes[attack.id]
        assert(steps ~= nil and shapes ~= nil, `{attack.id} has both`)
        assertEqual(#steps, #attack.steps, `{attack.id}: a kind for each step`)
        assertEqual(#shapes, #attack.steps, `{attack.id}: a shape for each step`)
    end
end)

test("Anything that hurts is told first, and leaves an opening after", function()
    for _, attack in phase.attacks do
        local before = 0
        for i, step in attack.steps do
            before += step.tell
            local kind = WardenStorm.steps[attack.id][i].kind
            if step.damage > 0 or kind == "Press" then
                assert(before >= 0.9, `{attack.id} warns for {before} s`)
                assert(step.tell >= 0.55, `{attack.id} step {i} warns for {step.tell} s`)
            end
            before += step.active
        end
        assert(attack.recover >= 1.4, `{attack.id} leaves {attack.recover} s`)
    end
end)

test("You always see where he will be before he is there", function()
    local blink = WardenStorm.blink
    assert(blink.back - blink.gone >= 0.4, "the bolt that brings him back is there to see")
    for id, steps in WardenStorm.steps do
        for i, what in steps do
            local step = find(id).steps[i]
            if what.blink then
                assert(step.tell - blink.back >= 0.3, `{id} step {i}: he is back well before the blow`)
            end
            if what.kind == "Fall" then
                assert(step.tell > WardenStorm.MarkStops + 0.5, `{id}: the mark follows, then stops`)
                -- Walking (16 studs a second) from the middle of it.
                assert(
                    (WardenStorm.MarkStops + step.active) * 16 > step.reach,
                    `{id}: once the mark stops there is time to get out of it`
                )
            end
            if what.kind == "Judge" then
                assert((find(id).delay or 0) * 16 > step.width, `{id}: time to step off a bolt's mark`)
            end
        end
    end
end)

test("His weight lets go of you just before the blow that follows it", function()
    local steps = find("Kneel").steps
    local lands = WardenStorm.lands
    local pressed = steps[1].active * lands["Press" :: WardenStorm.Kind]
    local free = pressed + WardenStorm.PressSeconds
    local blow = steps[1].active + steps[2].tell + steps[2].active * lands["Cross" :: WardenStorm.Kind]
    assert(blow - free > 0.25, `{blow - free} s to dash in`)
    assert(blow - free < 0.6, "but no more than that")
end)

test("There are gaps between his blades of wind", function()
    local gale = find("WingGale")
    -- From about where they can first reach you.
    local apart = 2 * math.sin(math.rad(WardenStorm.GaleSpread / 2)) * 25
    assert(apart > gale.steps[1].width * 2 + 4, `{apart} studs from one to the next`)
end)

test("There is something he can do at any distance on the field", function()
    for _, distance in { 0, 15, 40, 90, 135 } do
        assert(#BossBrain.choices(BossBrain.new(0), WardenStorm.brain, distance, 100, 1) > 0, `at {distance}`)
    end
end)

test("He grows into it, and hurries at the end", function()
    local brain = BossBrain.new(0)
    local function has(id: string, fraction: number): boolean
        for _, attack in BossBrain.choices(brain, WardenStorm.brain, 25, 100, fraction) do
            if attack.id == id then
                return true
            end
        end
        return false
    end
    assert(has("TwinReaping", 1) and has("FallingStar", 1) and has("WingGale", 1), "from the start")
    assert(
        not has("Lightning", 0.8) and has("Lightning", 0.75) and has("Judgement", 0.75),
        "the storm at three quarters"
    )
    assert(not has("Hands", 0.6) and has("Hands", 0.5) and has("Kneel", 0.5), "his weight at half")

    local function pause(fraction: number): number
        local it = BossBrain.new(0)
        local input = {
            now = 0,
            targetDistance = 20,
            healthFraction = fraction,
            roll = function()
                return 1
            end,
        }
        BossBrain.begin(it, WardenStorm.Opening, 0)
        local ready: number? = nil
        for i = 1, 60 * 30 do
            input.now = i / 60
            local out = BossBrain.step(it, WardenStorm.brain, input)
            if out.event == "Ready" then
                ready = input.now
            elseif out.event == "Tell" and ready ~= nil then
                return input.now - ready
            end
        end
        error("he never attacked again")
    end
    local calm, hurried = pause(1), pause(0.2)
    assert(math.abs(calm - phase.gapMax) < 0.05, `{calm} s between attacks`)
    assert(hurried < calm * 0.6, `{hurried} s near the end`)
end)

test("He opens by falling out of the sky", function()
    local brain = BossBrain.new(0)
    BossBrain.begin(brain, WardenStorm.Opening, 5)
    assertEqual(brain.mode, "Tell", "at once")
    assertEqual(WardenStorm.steps[WardenStorm.Opening.id][2].kind, "Fall", "down on the mark")
    local function has(id: string): boolean
        for _, attack in BossBrain.choices(brain, WardenStorm.brain, 25, 6, 1) do
            if attack.id == id then
                return true
            end
        end
        return false
    end
    assert(not has(WardenStorm.Opening.id), "and not again straight away")
end)

test("Every way he moves starts here and ends there", function()
    for _, ease in { "Smooth", "Launch", "Fall", "Settle" } do
        assertEqual(WardenStorm.along(ease, 0), 0, `{ease} starts`)
        assertEqual(WardenStorm.along(ease, 1), 1, `{ease} ends`)
        local last = 0
        for i = 1, 20 do
            local now = WardenStorm.along(ease, i / 20)
            assert(now >= last, `{ease} never turns back`)
            last = now
        end
    end
end)

test("More players make him last longer", function()
    assertEqual(WardenStorm.healthFor(1, 0.5), WardenStorm.Health, "alone")
    assertEqual(WardenStorm.healthFor(3, 0.5), WardenStorm.Health * 2, "three of you")
end)

test("Each sword that sweeps goes past what is in front of him", function()
    for id, steps in WardenStorm.steps do
        for i, what in steps do
            if what.kind == "Reap" then
                assert(what.arm ~= nil, `{id} step {i} says which sword`)
                local arm: Arm = if what.arm == "L" then "L" else "R"
                local shape = WardenStormMoves.shapes[id][i]
                local from = WardenStormMoves.blade(shape.wind, arm)
                local to = WardenStormMoves.blade(shape.hit, arm)
                assert(math.abs(from) > 40 and math.abs(to) > 40, `{id} step {i}: from {from} to {to}`)
                assert(from * to < 0, `{id} step {i}: across the front`)
            end
        end
    end
end)

test("One shape flows into the next, with nothing missing", function()
    local parts = WardenStormMoves.Ready :: any
    for id, shapes in WardenStormMoves.shapes do
        local last: { [string]: number } = parts
        for i = 1, #shapes do
            for _, stage: WardenStormMoves.Stage in STAGES do
                -- He is only spent once the last blow is done.
                if stage == "Recover" and i < #shapes then
                    continue
                end
                for j = 0, 60 do
                    local now = WardenStormMoves.at(id, i, stage, j / 60) :: any
                    local wings = 0
                    for name in parts do
                        local value = now[name]
                        assert(type(value) == "number" and value == value, `{id} step {i} {stage}: {name}`)
                        if string.sub(name, 1, 1) == "w" then
                            wings += value
                        end
                        -- FallingStar's landing is meant to be sudden.
                        if id ~= "FallingStar" then
                            assert(math.abs(value - last[name]) < 24, `{id} step {i} {stage}: {name} jumps`)
                        end
                    end
                    assert(math.abs(wings - 1) < 1e-6, `{id} step {i} {stage}: his wings are {wings} of themselves`)
                    last = now
                end
            end
        end
        for name in parts do
            assert(math.abs(last[name] - parts[name]) < 1e-6, `{id} ends ready: {name}`)
        end
    end
end)

TestHelpers.finish("WardenStorm")
