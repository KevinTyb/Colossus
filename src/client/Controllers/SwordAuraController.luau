--!strict

--[[
    The Restorer's Blade aura (SwordMesh): its spiral always turns round the blade, a
    little faster and brighter as the player levels, and spins up while an attack
    charges (SwordAnimation). The shell round the blade stays a faint haze. Your own
    sword follows your level live; other players' swords use the level the server
    stamped on them (AuraLevel). Only the joint's Transform and local transparency
    change, so nothing replicates.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local SwordConfig = require(Shared:WaitForChild("Config"):WaitForChild("SwordConfig"))

local StateController = require(script.Parent.StateController)
local SwordAnimation = require(script.Parent.SwordAnimation)

local SWORD_NAME = "EngineeringGauntlet"

local SwordAuraController = {}

local myLevel = 1
local angles: { [Instance]: number } = {}

local function levelFor(player: Player, sword: Instance): number
    if player == Players.LocalPlayer then
        return myLevel
    end
    local stamped = sword:GetAttribute("AuraLevel")
    return if type(stamped) == "number" then stamped else 1
end

local function update(dt: number)
    for _, player in Players:GetPlayers() do
        local character = player.Character
        local sword = if character ~= nil then character:FindFirstChild(SWORD_NAME) else nil
        if character == nil or sword == nil or sword:GetAttribute("Style") ~= "Sword" then
            continue
        end
        local power = SwordConfig.strength(levelFor(player, sword), Levels.MaxLevel)
        local charge = SwordAnimation.chargeOf(character)
        local spiral = sword:FindFirstChild("AuraSpiral")
        if spiral ~= nil and spiral:IsA("BasePart") then
            spiral.Transparency = math.max(SwordConfig.spiralTransparency(power) - charge * 0.25, 0)
            local motor = spiral:FindFirstChild("AuraSpin")
            if motor ~= nil and motor:IsA("Motor6D") then
                local angle = (angles[motor] or 0) + dt * SwordConfig.spinSpeed(power, charge)
                angles[motor] = angle % (math.pi * 2)
                motor.Transform = CFrame.Angles(0, 0, angle)
            end
        end
        local aura = sword:FindFirstChild("Aura")
        if aura ~= nil and aura:IsA("BasePart") then
            -- A slow breath on the haze, a little stronger while charging.
            local breathe = math.sin(os.clock() * 2.2) * 0.015
            aura.Transparency = math.clamp(SwordConfig.shellTransparency(power) + breathe - charge * 0.12, 0, 1)
        end
    end
    for motor in angles do
        if motor.Parent == nil then
            angles[motor] = nil
        end
    end
end

function SwordAuraController.start()
    StateController.subscribe(function(state)
        myLevel = Progression.levelForXp(state.xp)
    end)
    RunService.RenderStepped:Connect(update)
    return nil
end

return SwordAuraController
