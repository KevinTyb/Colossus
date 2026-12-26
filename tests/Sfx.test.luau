--!strict

local Enemies = require("../src/shared/Config/Enemies")
local Recordings = require("../src/shared/Config/Recordings")
local Sfx = require("../src/shared/Config/Sfx")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

local function check(s: Sfx.Sound, where: string)
    assert(string.match(s.id, "^rbxassetid://%d+$") ~= nil, `{where}: bad id {s.id}`)
    assert(s.volume > 0 and s.volume <= 2, `{where}: volume`)
    assert(s.pitch > 0.2 and s.pitch <= 3, `{where}: pitch`)
    assert(s.pitch - s.pitchJitter > 0.1, `{where}: jitter would go silent`)
    assert(s.minDistance > 0 and s.minDistance < s.maxDistance, `{where}: distances`)
    assert(s.cut == nil or s.cut > 0, `{where}: cut`)
end

test("Every enemy type has sounds, and every sound is valid", function()
    for key in Enemies.definitions do
        local id: Enemies.EnemyTypeId = key :: any
        local creature = Sfx.forCreature(id)
        assert(creature ~= nil, `{id} has sounds`)
        check(creature.spot, `{id} spot`)
        check(creature.attack, `{id} attack`)
        assert(creature.stepEvery > 0, `{id} step distance`)
        local step, specialWindup, special = creature.step, creature.specialWindup, creature.special
        if step ~= nil then
            check(step, `{id} step`)
        end
        if specialWindup ~= nil then
            check(specialWindup, `{id} special wind-up`)
        end
        if special ~= nil then
            check(special, `{id} special`)
        end
        local impact: { Sfx.Sound } = creature.impact or {}
        for i, s in impact do
            check(s, `{id} impact {i}`)
        end
    end
    check(Sfx.punch, "punch")
    check(Sfx.punchHit, "punch hit")
    check(Sfx.xpOrb, "xp orb")
    check(Sfx.xpGain, "xp gain")
    check(Sfx.levelUp, "level up")
end)

test("Enemies with a slam have a landing thud", function()
    for key, definition in Enemies.definitions do
        local id: Enemies.EnemyTypeId = key :: any
        local special = definition.special
        if special ~= nil and special.kind == "Slam" then
            local impact = Sfx.forCreature(id).impact
            assert(impact ~= nil and #impact > 0, `{id} slam needs a thud`)
        end
    end
end)

test("Pitch varies within the jitter", function()
    local s = Sfx.punch
    assertEqual(Sfx.pitchFor(s, 0.5), s.pitch, "middle roll is the base pitch")
    assert(math.abs(Sfx.pitchFor(s, 0) - (s.pitch - s.pitchJitter)) < 1e-9, "lowest")
    assert(math.abs(Sfx.pitchFor(s, 1) - (s.pitch + s.pitchJitter)) < 1e-9, "highest")
end)

test("Bigger creatures step further apart", function()
    local creature = Sfx.forCreature("Sentinel")
    assert(Sfx.stepDistance(creature, 1.4) > Sfx.stepDistance(creature, 1), "large")
    assert(Sfx.stepDistance(creature, 0.7) < Sfx.stepDistance(creature, 1), "small")
    assert(Sfx.stepDistance(creature, 0) > 0, "never zero")
end)

test("A quick run of orbs climbs in pitch, then starts again after a pause", function()
    local run = Sfx.nextOrbRun(0, 99)
    assertEqual(run, 1, "first orb starts a run")
    assertEqual(Sfx.orbPitchScale(run), 1, "first orb at its own pitch")
    run = Sfx.nextOrbRun(run, 0.1)
    assertEqual(run, 2, "quick second orb continues the run")
    assert(Sfx.orbPitchScale(run) > 1, "second orb is higher")
    assertEqual(Sfx.nextOrbRun(run, Sfx.OrbRunGap + 0.1), 1, "a pause starts a new run")
    local top = Sfx.orbPitchScale(Sfx.OrbRunMax + 1)
    assertEqual(Sfx.orbPitchScale(100), top, "the climb stops at the cap")
    assert(Sfx.xpOrb.pitch * top <= 3, "the highest orb stays a sane pitch")
end)

test("A sound with several recordings never plays the same one twice running", function()
    local s: Sfx.Sound = table.clone(Sfx.punch)
    s.others = { "rbxassetid://2", "rbxassetid://3" }
    for last = 1, 3 do
        for step = 0, 10 do
            local id, index = Sfx.recordingFor(s, last, step / 10)
            assert(index ~= last and index >= 1 and index <= 3, `{last} is not played again`)
            assertEqual(id, if index == 1 then s.id else `rbxassetid://{index}`, "its own id")
        end
    end
    local heard: { [number]: boolean } = {}
    for step = 0, 10 do
        local _, index = Sfx.recordingFor(s, nil, step / 10)
        heard[index] = true
    end
    assert(heard[1] and heard[2] and heard[3], "any of them can come first")
    assertEqual(Sfx.recordingFor(Sfx.punch, 1, 0.9), Sfx.punch.id, "a single recording is simply played")
end)

test("Everything heard in the Warden's field is valid", function()
    local all: { [string]: Sfx.Sound } = Sfx.warden :: any
    for name, s in all do
        check(s, name)
        local others: { string } = s.others or {}
        for i, id in others do
            assert(string.match(id, "^rbxassetid://%d+$") ~= nil, `{name}: bad id {id}`)
            assert(id ~= s.id and table.find(others, id) == i, `{name}: {id} is in it twice`)
        end
    end
    check(Sfx.wardenRiser.sound, "riser")
    for i, passing in Sfx.wardenField do
        check(passing.sound, `passing {i}`)
        assert(passing.fast > 0 and passing.fast <= passing.slow, `passing {i} comes more often as he weakens`)
    end
    for i, wind in Sfx.wardenWind do
        assert(string.match(wind.id, "^rbxassetid://%d+$") ~= nil, `wind {i}: bad id`)
        assert(wind.least >= 0 and wind.most >= 0 and wind.least + wind.most > 0, `wind {i} is heard`)
    end
end)

test("The Warden's recordings are set against each other by how loud they really are", function()
    local ids = Sfx.wardenRecordings()
    assert(#ids > 50, "all of them are there")
    for i, id in ids do
        assert(table.find(ids, id) == i, `{id} is in the list twice`)
        local number = Sfx.numberOf(id)
        assert(Recordings.of(number) ~= nil, `{number} was measured`)
        local gain = Recordings.gain(number)
        assert(gain > 0 and gain <= 10, `{number}: a gain of {gain}`)
    end
    assertEqual(Recordings.gain(1), 1, "one that wasn't measured is left alone")
    assertEqual(Recordings.startFor(1, 0.5), 0, "and starts at its beginning")
end)

test("A quiet recording is turned up, and one that peaks late starts late", function()
    local loud, quiet = 9126229409, 9120017350
    assert(Recordings.gain(quiet) > 2 and Recordings.gain(loud) < 1, "far thunder against a swing")
    for name, s in Sfx.warden :: { [string]: Sfx.Sound } do
        local ids = table.clone(s.others or {})
        table.insert(ids, s.id)
        for _, id in ids do
            local volume, from = Sfx.playing(s, id)
            assert(volume > 0 and volume <= 10, `{name}: a volume of {volume}`)
            local recording = Recordings.of(Sfx.numberOf(id))
            assert(recording ~= nil and from >= 0 and from < recording.seconds, `{name} starts inside it`)
            local left = recording.seconds - from
            assert(left > 0.35, `{name}: only {left} s of {id} are left`)
        end
    end
    local volume, from = Sfx.playing(Sfx.punch, Sfx.punch.id)
    assertEqual(volume, Sfx.punch.volume, "other sounds keep the volumes they were given")
    assertEqual(from, 0, "and their beginnings")
end)

test("The sanctuary's sounds and Echo's were measured, and start inside their recordings", function()
    for _, id in Sfx.sanctuaryRecordings() do
        local number = Sfx.numberOf(id)
        assert(Recordings.of(number) ~= nil, `{number} was measured`)
    end
    for where, group in { sanctuary = Sfx.sanctuary, echo = Sfx.echo } :: { [string]: { [string]: Sfx.Sound } } do
        for name, s in group do
            check(s, `{where}, {name}`)
            assert(s.even, `{where}, {name} is set against the others`)
            local ids = table.clone(s.others or {})
            table.insert(ids, s.id)
            for _, id in ids do
                local recording = Recordings.of(Sfx.numberOf(id))
                assert(recording ~= nil, `{id} was measured`)
                for roll = 0, 4 do
                    local volume, from = Sfx.playing(s, id, roll / 4)
                    assert(volume > 0 and volume <= 10, `{where}, {name}: a volume of {volume}`)
                    assert(from >= 0 and from < recording.seconds - 0.3, `{where}, {name} starts inside {id}`)
                end
            end
        end
    end
    for name, water in Sfx.sanctuaryWater :: { [string]: Sfx.Water } do
        local recording = Recordings.of(Sfx.numberOf(water.id))
        assert(recording ~= nil and water.from < water.to and water.to <= recording.seconds, `{name} goes round`)
        assert(water.volume > 0 and water.minDistance < water.maxDistance, `{name} is heard`)
    end
end)

test("A recording with several takes plays any of them", function()
    local hoots = Sfx.numberOf(Sfx.echo.hoot.id)
    local first, second = Recordings.startFor(hoots, 0.04, 0), Recordings.startFor(hoots, 0.04, 1)
    assert(second > first + 2, "the second phrase comes later in it")
    assertEqual(Recordings.startFor(hoots, 0.04), first, "the first, if nobody rolls")
end)

TestHelpers.finish("Sfx")
