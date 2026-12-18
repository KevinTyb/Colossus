--!strict

--[[
    Small client-side ambience:
    - turns parts that have a "SpinSecondsPerTurn" attribute (the Camp waterwheel);
    - pulses everything tagged "HeartPulse" (the Caverns' crystals, pools and the
      Luminous Heart) in time with the Heart's beat: Neon parts brighten and dim, and
      their lights swell. Only while the camera is underground, so it costs nothing above.
    - makes everything tagged "CorruptGlow" (the magenta corruption in the Ruins) flicker
      unevenly, like something sick rather than the Heart's calm beat. Only nearby.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local HeartPulse = require(Shared:WaitForChild("World"):WaitForChild("HeartPulse"))

-- How dark a Neon crystal gets between beats, and how often the pulse updates.
local PULSE_DARK = Color3.fromHex("#0E5A52")
local PULSE_STEP = 1 / 30
-- Corruption flickers between this dark tone and its own colour, when the camera is this close.
local CORRUPT_DARK = Color3.fromHex("#4A1030")
local CORRUPT_DISTANCE = 260

type Pulsing = { color: Color3?, lights: { [Light]: number } }

local AmbientController = {}

function AmbientController.start()
    local spinners: { [BasePart]: { origin: CFrame, seconds: number } } = {}

    local function track(instance: Instance)
        if instance:IsA("BasePart") then
            local seconds = instance:GetAttribute("SpinSecondsPerTurn")
            if type(seconds) == "number" and seconds > 0 and spinners[instance] == nil then
                spinners[instance] = { origin = instance.CFrame, seconds = seconds }
            end
        end
    end

    for _, descendant in workspace:GetDescendants() do
        track(descendant)
    end
    workspace.DescendantAdded:Connect(track)

    -- Heart pulse: remember each part's own colour and light brightness.
    local pulsing: { [BasePart]: Pulsing } = {}
    local function trackPulse(instance: Instance)
        if not instance:IsA("BasePart") or pulsing[instance] ~= nil then
            return
        end
        local entry: Pulsing = {
            color = if instance.Material == Enum.Material.Neon then instance.Color else nil,
            lights = {},
        }
        for _, child in instance:GetChildren() do
            if child:IsA("Light") then
                entry.lights[child] = child.Brightness
            end
        end
        pulsing[instance] = entry
    end
    for _, instance in CollectionService:GetTagged("HeartPulse") do
        trackPulse(instance)
    end
    CollectionService:GetInstanceAddedSignal("HeartPulse"):Connect(trackPulse)
    CollectionService:GetInstanceRemovedSignal("HeartPulse"):Connect(function(instance: Instance)
        if instance:IsA("BasePart") then
            pulsing[instance] = nil
        end
    end)
    local sincePulse = 0
    RunService.Heartbeat:Connect(function(dt: number)
        sincePulse += dt
        local camera = workspace.CurrentCamera
        if sincePulse < PULSE_STEP or camera == nil or camera.CFrame.Position.Y > Areas.UndergroundY + 6 then
            return
        end
        sincePulse = 0
        local level = HeartPulse.level(workspace:GetServerTimeNow())
        for part, entry in pulsing do
            if entry.color ~= nil then
                part.Color = PULSE_DARK:Lerp(entry.color, level)
            end
            for light, brightness in entry.lights do
                light.Brightness = brightness * (0.4 + 0.9 * level)
            end
        end
    end)

    -- Corruption flicker: each part on its own noise track, so they never pulse together.
    type Corrupt = { color: Color3, seed: number, lights: { [Light]: number } }
    local corrupt: { [BasePart]: Corrupt } = {}
    local function trackCorrupt(instance: Instance)
        if not instance:IsA("BasePart") or corrupt[instance] ~= nil then
            return
        end
        local lights: { [Light]: number } = {}
        for _, child in instance:GetChildren() do
            if child:IsA("Light") then
                lights[child] = child.Brightness
            end
        end
        corrupt[instance] = { color = instance.Color, seed = math.random() * 100, lights = lights }
    end
    for _, instance in CollectionService:GetTagged("CorruptGlow") do
        trackCorrupt(instance)
    end
    CollectionService:GetInstanceAddedSignal("CorruptGlow"):Connect(trackCorrupt)
    CollectionService:GetInstanceRemovedSignal("CorruptGlow"):Connect(function(instance: Instance)
        if instance:IsA("BasePart") then
            corrupt[instance] = nil
        end
    end)
    local sinceFlicker = 0
    RunService.Heartbeat:Connect(function(dt: number)
        sinceFlicker += dt
        local camera = workspace.CurrentCamera
        if sinceFlicker < PULSE_STEP or camera == nil then
            return
        end
        sinceFlicker = 0
        local now = os.clock()
        local eye = camera.CFrame.Position
        for part, entry in corrupt do
            if part.Parent == nil then
                corrupt[part] = nil
            elseif (part.Position - eye).Magnitude < CORRUPT_DISTANCE then
                -- Slow swell with sudden dips.
                local swell = math.noise(now * 0.7, entry.seed) * 0.5 + 0.5
                local dip = if math.noise(now * 6, entry.seed + 50) > 0.35 then 0.45 else 1
                local level = math.clamp((0.45 + swell * 0.55) * dip, 0, 1)
                part.Color = CORRUPT_DARK:Lerp(entry.color, level)
                for light, brightness in entry.lights do
                    light.Brightness = brightness * (0.3 + level)
                end
            end
        end
    end)

    RunService.RenderStepped:Connect(function()
        local now = os.clock()
        for part, spin in spinners do
            if part.Parent == nil then
                spinners[part] = nil
            else
                part.CFrame = spin.origin * CFrame.Angles((now / spin.seconds) * math.pi * 2, 0, 0)
            end
        end
    end)
end

return AmbientController
