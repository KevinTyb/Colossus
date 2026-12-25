--!strict

--[[
    Switches the player's own movement controls (keys, thumbstick, touch) off and on:
    while they talk to someone, or while a scene walks them.
]]

local Players = game:GetService("Players")

local PlayerControls = {}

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

return PlayerControls
