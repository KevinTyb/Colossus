--!strict

--[[
    What this screen alone draws in the Buried Foundry (DungeonController): embers where a
    machine is about to come out, and the light that offers the way up after a boss.
]]

local Debris = game:GetService("Debris")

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

return DungeonFx
