--!strict

--[[
    What is on the screen while you play (health, tools, prompts, touch buttons) steps aside
    while something covers it: a scene, a talk or a big menu. Each thing that covers the screen
    says so here, and says so again when it is done.
]]

local Screens = {}

local guis: { ScreenGui } = {}
local covers: { [string]: boolean? } = {}
local listeners: { (boolean) -> () } = {}
local newcomers: { (string) -> () } = {}
local covered = false

-- Hides this gui while something covers the screen.
function Screens.add(gui: ScreenGui)
    table.insert(guis, gui)
    gui.Enabled = not covered
end

function Screens.isCovered(): boolean
    return covered
end

-- Calls back with true when something starts to cover the screen and false when it is clear.
function Screens.onChanged(callback: (boolean) -> ())
    table.insert(listeners, callback)
end

-- Calls back with the name of anything that begins to cover the screen, also over something else.
function Screens.onCover(callback: (string) -> ())
    table.insert(newcomers, callback)
end

-- `what` covers the screen, or no longer does.
function Screens.cover(what: string, on: boolean)
    if on and not covers[what] then
        for _, callback in newcomers do
            task.spawn(callback, what)
        end
    end
    covers[what] = if on then true else nil
    local now = next(covers) ~= nil
    if now == covered then
        return
    end
    covered = now
    for _, gui in guis do
        gui.Enabled = not now
    end
    for _, callback in listeners do
        task.spawn(callback, now)
    end
end

return Screens
