--!strict

--[[
    Small client-side ambience:
    - turns parts that have a "SpinSecondsPerTurn" attribute (the Camp waterwheel);
    - pulses everything tagged "HeartPulse" (the Caverns' crystals, pools and the
      Luminous Heart) in time with the Heart's beat: Neon parts brighten and dim, and
      their lights swell. Only while the camera is underground, so it costs nothing above.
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
