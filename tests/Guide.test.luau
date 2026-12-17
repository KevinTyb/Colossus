--!strict

local Guide = require("../src/shared/Config/Guide")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("Every control names keyboard, gamepad and touch input", function()
    assert(#Guide.Controls > 0, "has controls")
    for _, control in Guide.Controls do
        for _, field in { control.action, control.keyboard, control.gamepad, control.touch } do
            assert(type(field) == "string" and #field > 0, `{control.action} has every input`)
        end
    end
end)

test("Covers the core actions", function()
    local actions: { [string]: boolean } = {}
    for _, control in Guide.Controls do
        actions[control.action] = true
    end
    for _, action in { "Move", "Sprint", "Scan" } do
        assertEqual(actions[action], true, `explains {action}`)
    end
end)

test("Sections have titles and lines, and everything is frozen", function()
    assert(table.isfrozen(Guide), "guide frozen")
    assert(table.isfrozen(Guide.Controls), "controls frozen")
    for _, section in Guide.Sections do
        assert(#section.title > 0, "section title")
        assert(#section.lines > 0, `{section.title} has lines`)
        assert(table.isfrozen(section), `{section.title} frozen`)
    end
end)

TestHelpers.finish("Guide")
