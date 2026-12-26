--!strict

--[[
    The small light Echo sends towards something hidden (GDD "Ancient Resonance"): a splinter
    of crystal light that leaves its chest, flies a little way there and goes out, with a trail
    behind it. Only on this screen.
]]

local RunService = game:GetService("RunService")

local LIGHT = Color3.fromHex("#7CF5DC")
-- It flies this far (studs) at most, at this speed (studs a second), rising this much on the way.
local FAR, SPEED, RISES = 24, 13, 1.6
local WIDE = 0.26
-- It goes out over the last of its way.
local GOES_OUT = 0.25
local SHINES = 2
local TRAIL = 0.9

local EchoLight = {}

local function build(at: Vector3): BasePart
    local part = Instance.new("Part")
    part.Name = "EchoLight"
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = LIGHT
    part.Size = Vector3.new(0.32, 0.85, 0.32)
    part.CFrame = CFrame.new(at)
    local ends: { Attachment } = {}
    for _, side in { -1, 1 } do
        local attachment = Instance.new("Attachment")
        attachment.Position = Vector3.new(0, side * WIDE, 0)
        attachment.Parent = part
        table.insert(ends, attachment)
    end
    local trail = Instance.new("Trail")
    trail.Attachment0, trail.Attachment1 = ends[1], ends[2]
    trail.Color = ColorSequence.new(LIGHT)
    trail.LightEmission = 1
    trail.LightInfluence = 0
    trail.FaceCamera = true
    trail.Lifetime = TRAIL
    trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
    trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
    trail.Parent = part
    local lamp = Instance.new("PointLight")
    lamp.Color = LIGHT
    lamp.Range = 11
    lamp.Brightness = SHINES
    lamp.Shadows = false
    lamp.Parent = part
    return part
end

-- Sends one from `from` towards `at`.
function EchoLight.send(from: Vector3, at: Vector3)
    local way = at - from
    local far = math.min(way.Magnitude, FAR)
    if far < 1 then
        return
    end
    local direction = way.Unit
    local aside = Vector3.new(-direction.Z, 0, direction.X)
    local seconds = far / SPEED
    local part = build(from)
    part.Parent = workspace
    local lamp = part:FindFirstChildOfClass("PointLight")
    local began = os.clock()
    local running: RBXScriptConnection
    running = RunService.Heartbeat:Connect(function()
        local share = (os.clock() - began) / seconds
        if share >= 1 then
            running:Disconnect()
            part.Transparency = 1
            if lamp ~= nil then
                lamp:Destroy()
            end
            -- (The last of its trail goes out first.)
            task.delay(TRAIL, function()
                part:Destroy()
            end)
            return
        end
        -- Off quickly, and slower as it goes.
        local k = 1 - (1 - share) ^ 1.7
        local place = from
            + direction * (far * k)
            + Vector3.yAxis * (RISES * math.sin(math.pi * k))
            + aside * (0.35 * math.sin(k * 9) * k)
        part.CFrame = CFrame.new(place) * CFrame.Angles(share * 7, share * 11, 0)
        local out = math.clamp((share - 1 + GOES_OUT) / GOES_OUT, 0, 1)
        part.Transparency = out
        if lamp ~= nil then
            lamp.Brightness = SHINES * (1 - out)
        end
    end)
end

return EchoLight
