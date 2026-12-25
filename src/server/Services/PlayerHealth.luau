--!strict

--[[
    Every blow that lands on a player goes through here.

    Studio aid: tick the Workspace attribute InfiniteHealth to test a whole fight without
    falling. Blows still hurt, so you can see what hits you, but the one that would knock
    you out fills your health up again instead. It does nothing in the live game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Health = require(ReplicatedStorage.Shared.Combat.Health)

local INFINITE = "InfiniteHealth"

local PlayerHealth = {}

function PlayerHealth.hurt(humanoid: Humanoid, damage: number)
    if RunService:IsStudio() and workspace:GetAttribute(INFINITE) == true then
        humanoid.Health = Health.neverOut(humanoid.Health, humanoid.MaxHealth, damage)
    else
        humanoid:TakeDamage(damage)
    end
end

function PlayerHealth.start()
    -- There to be ticked.
    if RunService:IsStudio() and workspace:GetAttribute(INFINITE) == nil then
        workspace:SetAttribute(INFINITE, false)
    end
end

return PlayerHealth
