--!strict

local BossBrain = require("../src/shared/Combat/BossBrain")
local Bosses = require("../src/shared/Config/Bosses")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local lion = Bosses.get("GateLion")
-- A hair past a moment, so sums of times don't land a rounding error short of it.
local E = 1e-6

local function roll(value: number): () -> number
    return function()
        return value
    end
end

-- A boss that pleads at a quarter health (the Gate Lion no longer does).
local pleading = table.clone(lion)
pleading.pleaAt = 0.25
local using: Bosses.BossDefinition = lion

local function step(brain: BossBrain.Brain, now: number, distance: number?, fraction: number?): BossBrain.Output
    return BossBrain.step(brain, using, {
        now = now,
        targetDistance = distance,
        healthFraction = fraction or 1,
        roll = roll(0),
    })
end

local function find(id: string): Bosses.Attack
    for _, attack in lion.phases[1].attacks do
        if attack.id == id then
            return attack
        end
    end
    error(`no attack {id}`)
end

-- Wakes the brain and steps it to its first chance to attack.
local function awake(): (BossBrain.Brain, number)
    local brain = BossBrain.new(0)
    BossBrain.awaken(brain, 0)
    local out = step(brain, lion.awakenSeconds + E, 10)
    assertEqual(out.event, "Ready", "risen")
    return brain, brain.nextAttackAt
end

test("The Gate Lion's numbers match the design", function()
    assertEqual(lion.health, 6000, "health")
    assertEqual(lion.level, 8, "level")
    assertEqual(lion.xp, 400, "xp")
    assertEqual(Bosses.healthFor(lion, 1), 6000, "one player")
    assertEqual(Bosses.healthFor(lion, 3), 12000, "plus half for each extra player")
    local combo = find("SpearCombo")
    assertEqual(#combo.steps, 3, "three jabs")
    assertEqual(combo.steps[1].charged, false, "first jab quick")
    assertEqual(combo.steps[2].charged, false, "second jab quick")
    assertEqual(combo.steps[3].charged, true, "third jab charged")
    assertEqual(combo.steps[3].damage > combo.steps[1].damage, true, "charged jab hits hardest")
    assertEqual(combo.steps[3].tell > combo.steps[1].tell, true, "charged jab held longer")
end)

test("It kneels until a challenger wakes it", function()
    local brain = BossBrain.new(0)
    assertEqual(step(brain, 5, 3).event, "None", "dormant")
    assertEqual(BossBrain.canBeHurt(brain), false, "can't be hurt kneeling")
    BossBrain.awaken(brain, 5)
    assertEqual(brain.mode, "Awaken", "rising")
    assertEqual(step(brain, 5 + lion.awakenSeconds / 2, 3).event, "None", "still rising")
    assertEqual(step(brain, 5 + lion.awakenSeconds + E, 3).event, "Ready", "up")
    assertEqual(brain.mode, "Stalk", "prowling")
    assertEqual(BossBrain.canBeHurt(brain), true, "now it can be hurt")
end)

test("Only attacks in range and off cooldown are chosen", function()
    local brain = BossBrain.new(0)
    local close = BossBrain.choices(brain, lion, 3, 0)
    local ids: { [string]: boolean } = {}
    for _, attack in close do
        ids[attack.id] = true
    end
    assertEqual(ids.SpearCombo, true, "combo up close")
    assertEqual(ids.ShieldBash, true, "bash up close")
    assertEqual(ids.ShieldCharge == nil, true, "no charge up close")
    assertEqual(ids.SpearThrow == nil, true, "no throw up close")
    local far = BossBrain.choices(brain, lion, 50, 0)
    assertEqual(#far, 1, "only the throw at 50")
    assertEqual(far[1].id, "SpearThrow", "the throw")
    brain.lastUsed.SpearThrow = 0
    assertEqual(#BossBrain.choices(brain, lion, 50, 1), 0, "throw on cooldown")
    assertEqual(#BossBrain.choices(brain, lion, 50, find("SpearThrow").cooldown), 1, "cooldown over")
end)

test("Picking goes by weight", function()
    local a = find("SpearCombo")
    local b = find("ShieldBash")
    assertEqual(BossBrain.pick({ a, b }, 0), a, "low roll picks the first")
    assertEqual(BossBrain.pick({ a, b }, 0.999), b, "high roll picks the last")
    local split = a.weight / (a.weight + b.weight)
    assertEqual(BossBrain.pick({ a, b }, split - 0.01), a, "just under the split")
    assertEqual(BossBrain.pick({ a, b }, split + 0.01), b, "just over the split")
    assertEqual(BossBrain.pick({}, 0.5), nil, "nothing to pick")
end)

test("The spear combo plays two quick jabs and a charged one, then an opening", function()
    local brain, at = awake()
    local combo = find("SpearCombo")
    -- roll 0 picks the first attack in range: the combo.
    local out = step(brain, at, 5)
    assertEqual(out.event, "Tell", "telegraph")
    assertEqual(out.attack, combo, "the combo")
    assertEqual(out.stepIndex, 1, "first jab")
    local t = at
    for index = 1, 3 do
        local s = combo.steps[index]
        assertEqual(step(brain, t + s.tell - 0.01, 5).event, "None", `jab {index} still telling`)
        out = step(brain, t + s.tell + E, 5)
        assertEqual(out.event, "Strike", `jab {index} hits`)
        assertEqual(out.stepIndex, index, `jab {index}`)
        t += s.tell + E
        out = step(brain, t + s.active + E, 5)
        t += s.active + E
        if index < 3 then
            assertEqual(out.event, "Tell", `jab {index + 1} telegraph`)
            assertEqual(out.stepIndex, index + 1, `on to jab {index + 1}`)
        else
            assertEqual(out.event, "AttackEnd", "combo over")
        end
    end
    assertEqual(brain.mode, "Recover", "the opening")
    assertEqual(step(brain, t + combo.recover - 0.01, 5).event, "None", "still open")
    assertEqual(step(brain, t + combo.recover + E, 5).event, "Ready", "prowling again")
end)

test("It waits a gap between attacks and never attacks without a target", function()
    local brain, at = awake()
    assertEqual(step(brain, at - 0.01, 5).event, "None", "gap not over")
    assertEqual(step(brain, at, nil).event, "None", "no target")
    assertEqual(step(brain, at, 5).event, "Tell", "attacks")
end)

test("At half health it changes phase between attacks, then heals and fights on", function()
    local brain, at = awake()
    local out = step(brain, at, 5, 0.6)
    assertEqual(out.event, "Tell", "attacking")
    -- Hurt below half mid-attack: the attack still finishes.
    out = step(brain, at + 0.35 + E, 5, 0.45)
    assertEqual(out.event, "Strike", "the attack plays out")
    assertEqual(brain.phase, 1, "still phase 1 mid-attack")
    -- Run the combo to its end.
    local t = at
    for _ = 1, 60 do
        t += 0.1
        out = step(brain, t, 5, 0.45)
        if out.event == "PhaseChange" then
            break
        end
    end
    assertEqual(out.event, "PhaseChange", "changes after the attack")
    assertEqual(brain.phase, 2, "phase 2")
    assertEqual(BossBrain.canBeHurt(brain), false, "can't be hurt while changing")
    out = step(brain, t + lion.phaseChangeSeconds + E, 5, 0.45)
    assertEqual(out.event, "PhaseResume", "fights on")
    assertEqual(brain.mode, "Stalk", "prowling")
end)

test("The Gate Lion never stops to plead", function()
    local brain, at = awake()
    brain.phase = 2
    local out = step(brain, at, 5, 0.2)
    assert(out.event ~= "Plea", "no plea")
end)

test("At a quarter health a pleading boss pleads once", function()
    using = pleading
    local brain, at = awake()
    brain.phase = 2
    local out = step(brain, at, 5, 0.2)
    assertEqual(out.event, "Plea", "the plea")
    assertEqual(BossBrain.canBeHurt(brain), true, "it can still be hurt")
    out = step(brain, at + lion.pleaSeconds + E, 5, 0.2)
    assertEqual(out.event, "PleaEnd", "snapped back")
    out = step(brain, brain.nextAttackAt, 5, 0.1)
    assertEqual(out.event, "Tell", "attacks again, no second plea")
    using = lion
end)

test("A big drop changes phase first and pleads after", function()
    using = pleading
    local brain, at = awake()
    local out = step(brain, at, 5, 0.2)
    assertEqual(out.event, "PhaseChange", "phase change first")
    out = step(brain, at + lion.phaseChangeSeconds + E, 5, 0.2)
    assertEqual(out.event, "PhaseResume", "phase 2 starts")
    out = step(brain, at + lion.phaseChangeSeconds + 0.1, 5, 0.2)
    assertEqual(out.event, "Plea", "then the plea")
    using = lion
end)

test("Skipping the intro or the phase change goes straight on with the fight", function()
    local brain = BossBrain.new(0)
    BossBrain.awaken(brain, 0)
    assertEqual(BossBrain.skipScene(brain, lion, 1), true, "the intro skipped")
    assertEqual(step(brain, 1 + E, 10).event, "Ready", "fighting at once")
    local out = step(brain, brain.nextAttackAt, 5, 0.45)
    assertEqual(out.event, "PhaseChange", "the phase change")
    local at = brain.nextAttackAt
    assertEqual(BossBrain.skipScene(brain, lion, at + 1), true, "the phase change skipped")
    assertEqual(step(brain, at + 1 + E, 5, 0.45).event, "PhaseResume", "phase 2 at once")
    assertEqual(BossBrain.skipScene(brain, lion, at + 2), false, "nothing to skip mid-fight")
end)

test("Reset puts it back to kneeling as new", function()
    using = pleading
    local brain, at = awake()
    step(brain, at, 5, 0.2)
    BossBrain.reset(brain, at + 1)
    assertEqual(brain.mode, "Dormant", "kneeling")
    assertEqual(brain.phase, 1, "phase 1 again")
    assertEqual(brain.pleaded, false, "plea forgotten")
    BossBrain.defeat(brain, at + 2)
    assertEqual(brain.mode, "Defeated", "beaten")
    assertEqual(step(brain, at + 3, 5).event, "None", "does nothing")
    using = lion
end)

test("A cone hit needs the player in front and in reach", function()
    local jab = find("SpearCombo").steps[1]
    local r, w = jab.reach, jab.width
    assertEqual(Bosses.inCone(0, -10, 0, -1, r, w), true, "straight ahead")
    assertEqual(Bosses.inCone(0, 10, 0, -1, r, w), false, "behind")
    assertEqual(Bosses.inCone(0, -(r + 1), 0, -1, r, w), false, "out of reach")
    assertEqual(Bosses.inCone(8, -8, 0, -1, r, w), false, "45 degrees off a narrow jab")
    assertEqual(Bosses.inCone(1, 1, 0, -1, r, w), true, "right against it")
end)

test("Phase 2 swings the mace, and the cutscenes fit their lengths", function()
    local kinds: { [string]: boolean } = {}
    for _, attack in lion.phases[2].attacks do
        kinds[attack.kind] = true
        assertEqual(string.sub(attack.id, 1, 5) ~= "Spear" and string.sub(attack.id, 1, 6) ~= "Shield", true, attack.id)
    end
    for _, kind in { "Sweep", "Smash", "Whirlwind", "LeapSlam", "EmberRain" } do
        assertEqual(kinds[kind], true, `phase 2 has a {kind}`)
    end
    assertEqual(lion.awakenSeconds, lion.intro.seconds, "the brain waits out the intro")
    assertEqual(lion.phaseChangeSeconds, lion.rage.seconds, "and the phase change scene")
    local scenes: { [string]: Bosses.Scene } = {
        intro = lion.intro,
        rage = lion.rage,
        yielded = lion.yielded,
        execute = lion.execute,
        spare = lion.spare,
    }
    for name, scene in scenes do
        for _, line in scene.lines do
            assertEqual(line.at + line.seconds <= scene.seconds + 1, true, `{name}: "{line.text}" fits`)
        end
        for mark, at in scene.marks do
            assertEqual(at >= 0 and at <= scene.seconds, true, `{name}: {mark} inside the scene`)
        end
    end
    assertEqual(lion.phases[1].guard < 1, true, "the shield guards in phase 1")
    assertEqual(lion.phases[2].accel < lion.phases[1].accel, true, "phase 2 flows more smoothly")
end)
test("A new phase's first blow starts at once, whatever it was doing", function()
    using = lion
    local brain = BossBrain.new(0)
    BossBrain.changePhase(brain, 3)
    BossBrain.begin(brain, find("SpearCombo"), 4)
    assertEqual(brain.mode, "Tell", "drawing back")
    assertEqual(brain.stepIndex, 1, "from its first step")
    assertEqual(brain.lastUsed.SpearCombo, 4, "and it has to wait before it can again")
end)

TestHelpers.finish("BossBrain")
