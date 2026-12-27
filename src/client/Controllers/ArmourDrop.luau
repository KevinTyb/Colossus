--!strict

--[[
    What a boss of the dungeon leaves, on this player's own screen: the piece rises out of the
    floor in the light of its rarity, turns there for a moment, and comes to you like water. One
    you have already falls apart instead, and only its light comes.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Armour = require(Shared:WaitForChild("Dungeon"):WaitForChild("Armour"))
local ArmourBody = require(Shared:WaitForChild("Dungeon"):WaitForChild("ArmourBody"))

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RISES, HANGS, COMES, APART = 1.5, 2.1, 0.9, 0.9
-- How high its middle hangs, how big it is there, and how fast it turns (turns a second).
local HIGH, BIG, TURNS = 5, 1.5, 0.22
-- The rarer, the more light: how much, from Common to Restorer.
local MUCH = { 0.5, 0.65, 0.85, 1.1, 1.5, 1.7 }

local ArmourDrop = {}

local function soft(k: number): number
    local t = math.clamp(k, 0, 1)
    return t * t * (3 - 2 * t)
end

local function rankOf(id: Armour.RarityId): number
    for i, rarity in Armour.rarities do
        if rarity.id == id then
            return i
        end
    end
    return 1
end

-- Sparks and a lamp in its colour. They go where the piece goes.
local function lightFor(at: Vector3, color: Color3, much: number): Part
    local part = Instance.new("Part")
    part.Name = "ArmourLight"
    part.Anchored = true
    part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
    part.Transparency = 1
    part.Size = Vector3.new(3, 0.2, 3)
    part.Position = at
    local grains = Instance.new("ParticleEmitter")
    grains.Texture = SPARK
    grains.Color = ColorSequence.new(color)
    grains.LightEmission, grains.LightInfluence = 1, 0
    grains.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.2, 0.5 * much),
        NumberSequenceKeypoint.new(1, 0),
    })
    grains.Lifetime = NumberRange.new(0.8, 1.6)
    grains.Speed = NumberRange.new(3, 8)
    grains.EmissionDirection = Enum.NormalId.Top
    grains.SpreadAngle = Vector2.new(14, 14)
    grains.Rate = 45 * much
    grains.Parent = part
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = 12 + 10 * much
    lamp.Brightness = 1.5 + 2 * much
    lamp.Shadows = false
    lamp.Parent = part
    part.Parent = workspace
    return part
end

local function rootNow(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- `at` is on the floor. Returns at once; it is over in about five seconds.
function ArmourDrop.show(piece: Armour.Piece, isNew: boolean, at: Vector3)
    local rarity = Armour.rarity(piece.rarity)
    local color = Color3.fromHex(rarity.colorHex)
    local much = MUCH[rankOf(piece.rarity)]
    local light = lightFor(at, color, much)
    local model = ArmourBody.piece(piece)
    model:ScaleTo(0.2)
    local edge = Instance.new("Highlight")
    edge.FillTransparency = 1
    edge.OutlineColor = color
    edge.DepthMode = Enum.HighlightDepthMode.Occluded
    edge.Parent = model
    model.Parent = workspace

    local parts: { BasePart } = {}
    for _, part in model:GetChildren() do
        if part:IsA("BasePart") then
            table.insert(parts, part)
        end
    end
    local began = os.clock()
    local top = at + Vector3.new(0, HIGH, 0)
    local fell = false
    local ways: { Vector3 } = {}
    local stepping: RBXScriptConnection
    local function finish()
        stepping:Disconnect()
        model:Destroy()
        local grains = light:FindFirstChildOfClass("ParticleEmitter")
        if grains ~= nil then
            grains.Enabled = false
        end
        local lamp = light:FindFirstChildOfClass("PointLight")
        if lamp ~= nil then
            lamp.Enabled = false
        end
        Debris:AddItem(light, 2)
    end
    stepping = RunService.RenderStepped:Connect(function(dt: number)
        local t = os.clock() - began
        local turn = CFrame.Angles(0, t * TURNS * math.pi * 2, 0)
        if t < RISES + HANGS then
            local k = soft(t / RISES)
            -- It breathes a little while it hangs there.
            local sway = math.sin(math.max(0, t - RISES) * 2.2) * 0.18
            model:ScaleTo(0.2 + (BIG - 0.2) * k)
            model:PivotTo(CFrame.new(at:Lerp(top, k) + Vector3.new(0, sway, 0)) * turn)
            light.Position = at:Lerp(top, k * 0.4)
            return
        end
        if not isNew and not fell then
            -- It falls apart: every part goes its own way.
            fell = true
            for i, part in parts do
                local out = part.Position - top
                ways[i] = (if out.Magnitude > 0.05 then out.Unit else Vector3.yAxis) * 5 + Vector3.new(0, 2, 0)
            end
        end
        local root = rootNow()
        local goal = if root ~= nil then root.Position else top
        if isNew then
            local k = (t - RISES - HANGS) / COMES
            if k >= 1 then
                finish()
                return
            end
            local eased = k * k * (2 - k)
            -- In a bow over to you, growing small.
            local over = Vector3.new(0, math.sin(eased * math.pi) * 2.5, 0)
            model:ScaleTo(BIG + (0.15 - BIG) * eased)
            model:PivotTo(CFrame.new(top:Lerp(goal, eased) + over) * turn)
            light.Position = top:Lerp(goal, eased) + over
        else
            local k = (t - RISES - HANGS) / APART
            if k >= 1 then
                finish()
                return
            end
            for i, part in parts do
                part.Position += ways[i] * dt * (1 - k)
                part.Transparency = soft(k)
            end
            edge.OutlineTransparency = soft(k)
            light.Position = top:Lerp(goal, soft(k))
        end
    end)
end

return ArmourDrop
