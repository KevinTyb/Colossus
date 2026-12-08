--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local GameConfig = require(Config:WaitForChild("GameConfig"))

print("[Server] " .. GameConfig.Name .. " initialised")
print("[Server] Version: " .. GameConfig.Version)
print("[Server] Region: " .. GameConfig.StartingRegion)

local NetworkingExercise = require(script.Parent.Services.NetworkingExercise)

NetworkingExercise.Start()
