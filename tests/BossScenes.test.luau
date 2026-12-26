--!strict

local Bosses = require("../src/shared/Config/Bosses")
local Music = require("../src/shared/Config/Music")
local SwordPoses = require("../src/shared/Combat/SwordPoses")
local TestHelpers = require("./TestHelpers")
local Voices = require("../src/shared/Config/Voices")
local WardenScenes = require("../src/shared/Config/WardenScenes")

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
    { name = "the Warden's intro", scene = WardenScenes.intro, by = WardenScenes.intro.seconds },
    { name = "the Warden's change", scene = WardenScenes.change, by = WardenScenes.change.seconds },
    { name = "the Warden's end", scene = WardenScenes.fall, by = WardenScenes.fall.marks.crumble },
}

test("Every line is given time to be said in full before the next one", function()
    for _, entry in scenes do
        local lines = entry.scene.lines
        for i, line in lines do
            local spoken = Voices.spokenSeconds(line.text, line.speaker, line.style)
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
            local ends = last.at + Voices.spokenSeconds(last.text, last.speaker, last.style)
            assert(ends <= entry.by, `{entry.name}: the last line ends at {ends}, after {entry.by}`)
        end
        assert(entry.by <= entry.scene.seconds, `{entry.name}: the scene ends before its last mark`)
    end
end)

test("The Warden's intro runs in order", function()
    local marks = WardenScenes.intro.marks
    local order = { "glide", "stop", "kindle", "fall", "slam", "close", "lift", "eyes", "rise" }
    for i = 2, #order do
        assert(marks[order[i - 1]] < marks[order[i]], `{order[i - 1]} comes before {order[i]}`)
    end
    assert(marks.rise + 2 <= WardenScenes.intro.seconds, "time to stand up")
    -- He tells them to kneel once he is standing over them.
    local last = WardenScenes.intro.lines[#WardenScenes.intro.lines]
    assert(last.at >= marks.rise + 2, "on his feet first")
    -- His first words are left hanging before he falls.
    local first = WardenScenes.intro.lines[1]
    assert(first.at + Voices.spokenSeconds(first.text, first.speaker) + 2 <= marks.kindle, "a pause before he falls")
end)

test("The Warden's change runs in order", function()
    local change = WardenScenes.change
    local marks = change.marks
    local order = {
        "set",
        "seen",
        "flick",
        "press",
        "turn",
        "climb",
        "aloft",
        "chains",
        "hooked",
        "tear",
        "spread",
        "face",
        "hood",
        "ripped",
        "eyes",
        "split",
        "grown",
        "wake",
        "reveal",
        "dive",
    }
    for i = 2, #order do
        assert(marks[order[i - 1]] < marks[order[i]], `{order[i - 1]} comes before {order[i]}`)
    end
    assert(marks.dive < change.seconds, "it ends after he dives")
    local function ends(i: number): number
        local line = change.lines[i]
        return line.at + Voices.spokenSeconds(line.text, line.speaker, line.style)
    end
    -- Each line belongs to its moment: your blade in his fingers, his weight on you, the hand.
    assert(change.lines[1].at > marks.seen and ends(1) <= marks.flick, "said with your blade held")
    assert(change.lines[2].at > marks.press and ends(2) <= marks.turn, "said while you kneel")
    assert(change.lines[3].at > marks.split and ends(3) <= marks.reveal, "said before the hand is shown")
    -- Everyone is moved while the screen is black.
    assert(marks.set >= WardenScenes.cut.out, "black before anyone is moved")
end)

test("The music rises where the Warden's change does", function()
    local marks = WardenScenes.change.marks
    local song = WardenScenes.song
    local starts = marks.reveal - song.lifts
    assert(starts > marks.hood and starts < marks.ripped + 0.5, "it starts as he opens his hood")
    assert(math.abs(starts + song.enters - marks.eyes) < 0.25, "his eyes open with its first notes")
    -- The strings are loudest 29.25 s in, and stop there.
    local rising: Music.PlaylistId = "WardenRising"
    local strings = Music.playlists[rising].tracks[1]
    local peak = marks.press + 29.25 - (strings.from or 0)
    assert(math.abs(peak - marks.spread) < 0.25, `they peak at {peak}, as his wings open`)
end)

test("The Warden's end runs in order", function()
    local fall = WardenScenes.fall
    local marks = fall.marks
    local order = {
        "set",
        "seen",
        "burst",
        "land",
        "crumble",
        "crumbled",
        "still",
        "chains",
        "hooked",
        "fingers",
        "look",
        "turn",
        "reach",
        "stone",
        "stoned",
        "strain",
        "arms",
        "legs",
        "neck",
        "rests",
        "close",
        "black",
        "dawn",
        "light",
        "stairs",
        "risen",
    }
    for i = 2, #order do
        assert(marks[order[i - 1]] < marks[order[i]], `{order[i - 1]} comes before {order[i]}`)
    end
    assert(marks.stairs - marks.light >= 4, "time for the light to go by")
    assert(marks.risen - marks.stairs >= 6 and marks.risen + 1.5 < fall.seconds, "the stairs take their time")
    local function ends(i: number): number
        local line = fall.lines[i]
        return line.at + Voices.spokenSeconds(line.text, line.speaker, line.style)
    end
    -- He won't have it until his wings go; and after that he says nothing (Kevin, 26 Dec 2026).
    assert(#fall.lines == 1, "one line")
    assert(fall.lines[1].at > marks.land and ends(1) <= marks.crumble, "said before his wings go")
    -- The stone comes up him slowly, and he stands still in it before he is pulled apart.
    assert(marks.stoned - marks.stone >= 6 and marks.strain - marks.stoned >= 1, "slowly")
    assert(marks.set >= WardenScenes.cut.out, "black before anyone is moved")
end)

test("Your part in the Warden's change lasts as long as the scene needs", function()
    local change = WardenScenes.change
    local marks = change.marks
    assert(SwordPoses.Caught.duration > marks.flick, "held until he throws you")
    assert(marks.flick + SwordPoses.Flung.duration >= marks.press, "no gap before you are pressed down")
    assert(math.abs(marks.press + SwordPoses.Forced.duration - change.seconds) < 0.01, "down until the fight goes on")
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

test("Timed pauses split a line into parts and are left out of the words shown", function()
    local parts = Voices.parts("Hm...? [1] What... [0.8] are you?")
    assert(#parts == 3, "three parts")
    assert(parts[1].text == "Hm...?" and parts[1].pause == 0, "first part")
    assert(parts[2].text == "What..." and parts[2].pause == 1, "second part")
    assert(parts[3].text == "are you?" and parts[3].pause == 0.8, "third part")
    assert(Voices.plain("Hm...? [1] What... [0.8] are you?") == "Hm...? What... are you?", "shown words")
    assert(#Voices.parts("Enough!") == 1, "a line with no pauses is one part")
    local paused = Voices.spokenSeconds("a [2] b", "Lion")
    assert(paused >= Voices.spokenSeconds("a b", "Lion") + 1.9, "pauses add time")
end)

test("A bellow is its own voice; the Warden sounds nothing like the Lion", function()
    local lion = Voices.forSpeaker("Lion")
    local bellow = Voices.forSpeaker("Lion", "Bellow")
    local warden = Voices.forSpeaker("Warden")
    assert(bellow ~= lion and bellow.volume >= lion.volume, "the bellow is louder")
    assert(Voices.forSpeaker("Warden", "Bellow") == warden, "no bellow of his own: his voice")
    assert(warden.pitch >= 0, "the Warden is not pitched down")
    assert(warden.voiceId ~= lion.voiceId, "a different man")
end)

test("Longer lines take longer to say, and pauses add time", function()
    local short = Voices.spokenSeconds("Enough.", "Warden")
    local long = Voices.spokenSeconds("Enough... Tear them apart.", "Warden")
    assert(long > short + 1, "longer")
    assert(Voices.spokenSeconds("a... b", "Lion") > Voices.spokenSeconds("a b", "Lion"), "a pause")
end)

TestHelpers.finish("BossScenes")
