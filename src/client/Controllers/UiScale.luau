--!strict

--[[
    Scales a ScreenGui to the screen, following HudLayout, and keeps
    it updated when the screen rotates or resizes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"):WaitForChild("HudLayout"))

local UiScale = {}

-- The scale for the screen as it is now.
function UiScale.now(): number
    local camera = workspace.CurrentCamera
    if camera == nil then
        return 1
    end
    return HudLayout.compute(camera.ViewportSize.X, camera.ViewportSize.Y).scale
end

-- `onFit` runs after each change, for anything that has to move with the screen.
function UiScale.attach(screen: ScreenGui, onFit: (() -> ())?)
    local scale = Instance.new("UIScale")
    scale.Parent = screen
    local function apply()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            local viewport = camera.ViewportSize
            scale.Scale = HudLayout.compute(viewport.X, viewport.Y).scale
            if onFit ~= nil then
                onFit()
            end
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
