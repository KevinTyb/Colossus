--!strict

--[[
    Switches the player's own movement controls (keys, thumbstick, touch) off and on:
    while they talk to someone, while a scene walks them, or while something holds them
    down in a fight (`hold`; no dash, no jump and no blow either).
]]

local Players = game:GetService("Players")

local Cinematic = require(script.Parent.Cinematic)

local PlayerControls = {}

-- When the hold on you ends (os.clock).
local heldUntil = 0

function PlayerControls.setEnabled(enabled: boolean)
    local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
    local module = if scripts ~= nil then scripts:FindFirstChild("PlayerModule") else nil
    if module == nil or not module:IsA("ModuleScript") then
        return
    end
    local ok, playerModule = pcall(require :: any, module)
    if ok and playerModule ~= nil then
        local controls = playerModule:GetControls()
        if enabled then
            controls:Enable()
        else
            controls:Disable()
        end
    end
end

-- Holds you where you are for `seconds`.
function PlayerControls.hold(seconds: number)
    local ends = os.clock() + seconds
    heldUntil = math.max(heldUntil, ends)
    PlayerControls.setEnabled(false)
    task.delay(seconds, function()
        if os.clock() >= heldUntil - 0.01 and not Cinematic.isPlaying() then
            PlayerControls.setEnabled(true)
        end
    end)
end

-- Lets go of you before that.
function PlayerControls.free()
    heldUntil = 0
    if not Cinematic.isPlaying() then
        PlayerControls.setEnabled(true)
    end
end

function PlayerControls.isHeld(): boolean
    return os.clock() < heldUntil
end

return PlayerControls
