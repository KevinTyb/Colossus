--!strict

--[[
    The Restorer's Blade aura (SwordMesh): its light spiral turns round the blade, and
    both the spiral and the faint shell grow brighter, and the spiral faster, as the
    player levels. Your own sword follows your level live; other players' swords use the
    level the server stamped on them (AuraLevel). Only the joints' Transform and local
    transparency change, so nothing replicates.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Progression =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Progression"))

local StateController = require(script.Parent.StateController)

local SWORD_NAME = "EngineeringGauntlet"
local MAX_LEVEL = 10

local SwordAuraController = {}

local myLevel = 1
local angles: { [Motor6D]: number } = {}

local function strength(level: number): number
    return math.clamp((level - 1) / (MAX_LEVEL - 1), 0, 1)
end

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
        if sword == nil or sword:GetAttribute("Style") ~= "Sword" then
            continue
        end
        local power = strength(levelFor(player, sword))
        local spiral = sword:FindFirstChild("AuraSpiral")
        if spiral ~= nil and spiral:IsA("BasePart") then
            spiral.Transparency = 0.75 - power * 0.55
            local motor = spiral:FindFirstChild("AuraSpin")
            if motor ~= nil and motor:IsA("Motor6D") then
                -- A slow turn at level 1, a quick climb by level 10.
                local angle = (angles[motor] or 0) + dt * (1.2 + power * 4.8)
                angles[motor] = angle % (math.pi * 2)
                motor.Transform = CFrame.Angles(0, 0, angle)
            end
        end
        local aura = sword:FindFirstChild("Aura")
        if aura ~= nil and aura:IsA("BasePart") then
            -- A gentle breathing glow on the shell.
            local breathe = math.sin(os.clock() * 2.2) * 0.04
            aura.Transparency = math.clamp(0.92 - power * 0.4 + breathe, 0, 1)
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
