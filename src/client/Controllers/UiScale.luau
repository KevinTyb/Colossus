--!strict

--[[
    Scales a ScreenGui down on small screens (phones), following HudLayout, and keeps
    it updated when the screen rotates or resizes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"):WaitForChild("HudLayout"))

local UiScale = {}

function UiScale.attach(screen: ScreenGui)
    local scale = Instance.new("UIScale")
    scale.Parent = screen
    local function apply()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            local viewport = camera.ViewportSize
            scale.Scale = HudLayout.compute(viewport.X, viewport.Y).scale
        end
    end
    local function watchCamera()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
        end
        apply()
    end
    watchCamera()
    workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
end

return UiScale
