--!strict

local Levels = require("../src/shared/Config/Levels")
local SwordConfig = require("../src/shared/Config/SwordConfig")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("The aura grows one stage every two levels", function()
    assertEqual(SwordConfig.stageFor(1), 0, "level 1")
    assertEqual(SwordConfig.stageFor(2), 1, "level 2")
    assertEqual(SwordConfig.stageFor(3), 1, "level 3")
    assertEqual(SwordConfig.stageFor(9), 4, "level 9")
    assertEqual(SwordConfig.stageFor(Levels.MaxLevel), #SwordConfig.stages - 1, "top level")
    assertEqual(SwordConfig.stageFor(99), #SwordConfig.stages - 1, "capped")
end)

test("Each stage is brighter and climbs further up the blade", function()
    for i = 2, #SwordConfig.stages do
        local before, after = SwordConfig.stages[i - 1], SwordConfig.stages[i]
        assert(after.spiral < before.spiral, `stage {i - 1} brighter`)
        assert(after.reach > before.reach, `stage {i - 1} reaches further`)
        assert(after.shell <= before.shell, `stage {i - 1} haze no fainter`)
    end
    assert(SwordConfig.stages[1].spiral >= 0.85, "barely there at level 1")
    assert(SwordConfig.stages[#SwordConfig.stages].spiral >= 0.3, "the blade still shows at the top")
end)

test("Charging spins the aura faster", function()
    assert(SwordConfig.spinSpeed(5, 1) > SwordConfig.spinSpeed(5, 0), "charge spins it up")
end)

TestHelpers.finish("SwordConfig")
