--!strict

--[[
    The black screen a player is moved behind (the Vault door, the stairs of light), and that
    the Warden's scenes cut through. There is one, over everything else on the screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WardenScenes = require(Shared:WaitForChild("Config"):WaitForChild("WardenScenes"))

local BlackScreen = {}

local black: Frame? = nil

local function screen(): Frame
    local existing = black
    if existing ~= nil then
        return existing
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = "BlackScreen"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    -- Over everything, a scene's bars too.
    gui.DisplayOrder = 30
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundColor3 = Color3.new(0, 0, 0)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.Parent = gui
    black = frame
    return frame
end

-- Brings it down or lifts it, over so many seconds (nil: as going through a door does).
function BlackScreen.fade(toBlack: boolean, over: number?)
    local fades = WardenScenes.fade
    local seconds = over or if toBlack then fades.out else fades.back
    TweenService:Create(screen(), TweenInfo.new(seconds, Enum.EasingStyle.Sine), {
        BackgroundTransparency = if toBlack then 0 else 1,
    }):Play()
end

return BlackScreen
