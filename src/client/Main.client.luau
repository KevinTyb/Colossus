--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local GameConfig = require(Config:WaitForChild("GameConfig"))

local player = Players.LocalPlayer

print("[Client] " .. GameConfig.Name .. " initialised")
print("[Client] Welcome, " .. player.Name)

local NetworkingExercise = require(script.Parent.Controllers.NetworkingExercise)

NetworkingExercise.Start()
