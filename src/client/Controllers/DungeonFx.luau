--!strict

--[[
    What this screen alone draws in the dungeon: embers where a machine is about to come out, the
    light that offers the way up after a boss (DungeonController), and the light and fire of the
    blessings and twists (DungeonBlessings, DungeonTwistFx).
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local Look = require(script.Parent.Look)

local EMBER = Color3.fromHex("#FF8A3A")
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
-- Embers stay in the air this long after the last one has left the floor.
local EMBERS_LAST = 1.2

local DungeonFx = {}

local function patch(name: string, at: Vector3, size: number): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
    part.Transparency = 1
    part.Size = Vector3.new(size, 0.2, size)
    part.Position = at + Vector3.new(0, 0.1, 0)
    return part
end

local function rising(
    parent: Part,
    color: Color3,
    size: number,
    lifetime: NumberRange,
    speed: NumberRange,
    rate: number
)
    local grains = Instance.new("ParticleEmitter")
    grains.Texture = SPARK
    grains.Color = ColorSequence.new(color)
    grains.LightEmission = 1
    grains.LightInfluence = 0
    grains.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.15, size),
        NumberSequenceKeypoint.new(1, 0),
    })
    grains.Lifetime = lifetime
    grains.Speed = speed
    grains.EmissionDirection = Enum.NormalId.Top
    grains.SpreadAngle = Vector2.new(5, 5)
    grains.Rate = rate
    grains.Parent = parent
    return grains
end

local function lamp(parent: Instance, color: Color3, range: number, brightness: number)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = range
    light.Brightness = brightness
    light.Shadows = false
    light.Parent = parent
end

-- Embers stand up from the floor for so many seconds, half in the colour of the place.
function DungeonFx.embers(at: Vector3, seconds: number, metal: Color3)
    local part = patch("DungeonEmbers", at, 5)
    local grains = rising(part, EMBER:Lerp(metal, 0.5), 1.1, NumberRange.new(0.5, 1), NumberRange.new(9, 16), 70)
    lamp(part, EMBER, 14, 2)
    part.Parent = workspace
    task.delay(seconds, function()
        grains.Enabled = false
    end)
    Debris:AddItem(part, seconds + EMBERS_LAST)
end

-- The Guardian's light on the floor, with a prompt at eye height. Destroy it to put it out.
function DungeonFx.wayUp(at: Vector3, reach: number, words: string, onUsed: () -> ()): Part
    local part = patch("DungeonLight", at, 3)
    rising(part, Look.Light, 0.7, NumberRange.new(1.8, 3), NumberRange.new(2.4, 4), 26)
    lamp(part, Look.Light, 24, 1.8)
    local eye = Instance.new("Attachment")
    eye.Position = Vector3.new(0, 3.4, 0)
    eye.Parent = part
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Go back up"
    prompt.ObjectText = words
    prompt.HoldDuration = 0.4
    prompt.MaxActivationDistance = reach
    prompt.RequiresLineOfSight = false
    prompt.Parent = eye
    prompt.Triggered:Connect(onUsed)
    part.Parent = workspace
    return part
end

-- Light that stands on the floor, for a thing over it. Destroy it to put it out.
function DungeonFx.glow(name: string, at: Vector3, size: number, color: Color3): Part
    local part = patch(name, at, size)
    rising(part, color, 0.45, NumberRange.new(1.2, 2.2), NumberRange.new(1.6, 2.8), 12)
    lamp(part, color, 16, 1.5)
    part.Parent = workspace
    return part
end

-- A burst of sparks, once.
function DungeonFx.sparks(at: Vector3, color: Color3, count: number)
    local part = patch("DungeonSparks", at, 1)
    local grains = rising(part, color, 0.9, NumberRange.new(0.3, 0.7), NumberRange.new(16, 30), 0)
    grains.SpreadAngle = Vector2.new(80, 80)
    grains.Drag = 3
    part.Parent = workspace
    grains:Emit(count)
    Debris:AddItem(part, 1)
end

local function flamesOn(body: BasePart, color: Color3): ParticleEmitter
    local flames = Instance.new("ParticleEmitter")
    flames.Name = "Burning"
    flames.Texture = SPARK
    flames.Color = ColorSequence.new(color)
    flames.LightEmission = 1
    flames.LightInfluence = 0
    flames.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(1, 0),
    })
    flames.Lifetime = NumberRange.new(0.4, 0.8)
    flames.Speed = NumberRange.new(3, 7)
    flames.EmissionDirection = Enum.NormalId.Top
    flames.SpreadAngle = Vector2.new(25, 25)
    flames.Rate = 28
    flames.Parent = body
    return flames
end

-- This part burns for so many seconds. Struck again, it burns on.
function DungeonFx.burning(body: BasePart, color: Color3, seconds: number)
    local there = body:FindFirstChild("Burning")
    local flames = if there ~= nil and there:IsA("ParticleEmitter") then there else flamesOn(body, color)
    local ends = os.clock() + seconds
    flames:SetAttribute("Ends", ends)
    task.delay(seconds, function()
        if flames:GetAttribute("Ends") == ends then
            flames.Enabled = false
            flames.Name = "BurntOut"
            Debris:AddItem(flames, 1)
        end
    end)
end

-- Flames over this much of the floor, for so many seconds.
function DungeonFx.flames(at: Vector3, radius: number, seconds: number)
    local part = patch("DungeonFire", at, radius * 1.7)
    local flames = rising(part, EMBER, 1.8, NumberRange.new(0.4, 0.8), NumberRange.new(5, 10), radius * 7)
    flames.SpreadAngle = Vector2.new(12, 12)
    lamp(part, EMBER, radius * 3, 1.6)
    part.Parent = workspace
    task.delay(seconds, function()
        flames.Enabled = false
    end)
    Debris:AddItem(part, seconds + 0.8)
end

-- A little light of this colour goes up round you: health came back.
function DungeonFx.mended(color: Color3)
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root ~= nil and root:IsA("BasePart") then
        local part = patch("DungeonMended", root.Position - Vector3.yAxis * 2.5, 3)
        local grains = rising(part, color, 0.5, NumberRange.new(0.5, 0.9), NumberRange.new(4, 7), 0)
        part.Parent = workspace
        grains:Emit(10)
        Debris:AddItem(part, 1.2)
    end
end

return DungeonFx
