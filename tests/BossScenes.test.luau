--!strict

local Bosses = require("../src/shared/Config/Bosses")
local TestHelpers = require("./TestHelpers")
local Voices = require("../src/shared/Config/Voices")

local test = TestHelpers.test

local definition = Bosses.get("GateLion")

-- Each scene, and the mark its last line must be finished by (the fight starting,
-- the scream, the prompts, the stroke, the banner).
local scenes: { { name: string, scene: Bosses.Scene, by: number } } = {
    { name = "intro", scene = definition.intro, by = definition.intro.marks.roar },
    { name = "rage", scene = definition.rage, by = definition.rage.marks.scream },
    { name = "yielded", scene = definition.yielded, by = definition.yielded.marks.prompt },
    { name = "execute", scene = definition.execute, by = definition.execute.marks.swing },
    { name = "spare", scene = definition.spare, by = definition.spare.marks.banner },
}

test("Every line is given time to be said in full before the next one", function()
    for _, entry in scenes do
        local lines = entry.scene.lines
        for i, line in lines do
            local spoken = Voices.spokenSeconds(line.text, line.speaker)
            assert(line.seconds >= spoken - 0.05, `{entry.name}: "{line.text}" needs {spoken} s, has {line.seconds}`)
            local nextLine = lines[i + 1]
            if nextLine ~= nil then
                assert(
                    line.at + spoken <= nextLine.at,
                    `{entry.name}: "{line.text}" runs into the next line ({line.at + spoken} > {nextLine.at})`
                )
            end
        end
        local last = lines[#lines]
        if last ~= nil then
            local ends = last.at + Voices.spokenSeconds(last.text, last.speaker)
            assert(ends <= entry.by, `{entry.name}: the last line ends at {ends}, after {entry.by}`)
        end
        assert(entry.by <= entry.scene.seconds, `{entry.name}: the scene ends before its last mark`)
    end
end)

test("The fight waits for its cutscenes", function()
    assert(definition.awakenSeconds == definition.intro.seconds, "the intro")
    assert(definition.phaseChangeSeconds == definition.rage.seconds, "the phase change")
    local plea = Voices.spokenSeconds(definition.plea.text, definition.plea.speaker)
    assert(definition.pleaSeconds >= plea, `the plea needs {plea} s`)
end)

test("A scene's marks come in order", function()
    local intro = definition.intro.marks
    assert(intro.look < intro.rise and intro.rise < intro.turn and intro.turn < intro.faced, "intro")
    assert(intro.faced < intro.roar and intro.roar < definition.intro.seconds, "intro roar")
    local rage = definition.rage.marks
    assert(rage.rise < rage.weapon and rage.weapon < rage.eyes and rage.eyes < rage.scream, "rage")
    local spare = definition.spare.marks
    assert(spare.presence < spare.chains and spare.chains < spare.drag and spare.drag < spare.ash, "spare")
    assert(spare.ash < spare.banner and spare.banner < definition.spare.seconds, "spare banner")
    local execute = definition.execute.marks
    assert(execute.raise < execute.swing and execute.swing < execute.strike, "execute")
end)

test("Longer lines take longer to say, and pauses add time", function()
    local short = Voices.spokenSeconds("Enough.", "Warden")
    local long = Voices.spokenSeconds("Enough... Tear them apart.", "Warden")
    assert(long > short + 1, "longer")
    assert(Voices.spokenSeconds("a... b", "Lion") > Voices.spokenSeconds("a b", "Lion"), "a pause")
end)
