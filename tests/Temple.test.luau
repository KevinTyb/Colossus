--!strict

local Levels = require("../src/shared/Config/Levels")
local Temple = require("../src/shared/World/Temple")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test

test("The temple doors open at level 7 and the Vault at level 8", function()
    local at7 = Levels.XpToReach[7]
    local at8 = Levels.XpToReach[8]
    assert(not Temple.doorsOpen(at7 - 1), "level 6 is shut out")
    assert(Temple.doorsOpen(at7), "level 7 enters")
    assert(not Temple.vaultOpen(at8 - 1), "level 7 can't open the Vault")
    assert(Temple.vaultOpen(at8), "level 8 opens it")
end)

test("The Vault door opens only once the Gate Lion is beaten", function()
    assert(not Temple.vaultDoorOpens({}), "shut before the Gate Lion")
    assert(Temple.vaultDoorOpens({ GateLionDefeated = true }), "open after")
end)

TestHelpers.finish("Temple")
