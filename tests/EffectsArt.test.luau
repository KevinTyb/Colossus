--!strict

local EffectsArt = require("../src/shared/Config/EffectsArt")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test

test("Effect textures are empty or proper asset ids", function()
    assert(EffectsArt.isValidTexture(EffectsArt.SlamCrackTexture), "slam crack")
    assert(EffectsArt.isValidTexture(EffectsArt.DustPuffTexture), "dust puff")
    assert(EffectsArt.isValidTexture(EffectsArt.RainStreakTexture), "rain streak")
    assert(EffectsArt.isValidTexture(EffectsArt.NightSkyTextureA), "night sky A")
    assert(EffectsArt.isValidTexture(EffectsArt.NightSkyTextureB), "night sky B")
    assert(EffectsArt.isValidTexture(""), "empty is allowed")
    assert(EffectsArt.isValidTexture("rbxassetid://9118617344"), "an asset id")
    assert(not EffectsArt.isValidTexture("9118617344"), "a bare number is not")
    assert(not EffectsArt.isValidTexture("http://www.roblox.com/asset/?id=1"), "old URL form is not")
end)

TestHelpers.finish("EffectsArt")
