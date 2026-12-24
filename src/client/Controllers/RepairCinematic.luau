--!strict

--[[
    A short personal scene when the player repairs one of the Guardian's systems: the
    camera turns to that part of him, its moss and vines tear loose and tumble into
    the Basin in a shower of leaves, the brass mends beneath shine through, and the
    repair post lights. About five seconds; Skip ends it at once.

    The pieces come from World/GuardianRepairs: VV_Guardian_Moss and VV_Guardian_Vine
    (with a Normal attribute: the way the surface faces), VV_Guardian_Mend and the
    PromptPoint, all inside the system's Model.
]]

local TweenService = game:GetService("TweenService")

local Cinematic = require(script.Parent.Cinematic)

local LEAF = Color3.fromHex("#9AB84A")
local LEAF_DEEP = Color3.fromHex("#2F6B45")

local RepairCinematic = {}

local function isFoliage(part: BasePart): boolean
    return part.Name == "VV_Guardian_Moss" or part.Name == "VV_Guardian_Vine"
end

-- A one-shot burst of leaves at a clump.
local function leafBurst(part: BasePart, normal: Vector3)
    local attachment = Instance.new("Attachment")
    attachment.WorldPosition = part.Position
    attachment.Parent = workspace.Terrain
    local emitter = Instance.new("ParticleEmitter")
    emitter.Color = ColorSequence.new(LEAF, LEAF_DEEP)
    emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.3) })
    emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
    emitter.Lifetime = NumberRange.new(1.4, 2.4)
    emitter.Speed = NumberRange.new(6, 12)
    emitter.SpreadAngle = Vector2.new(50, 50)
    emitter.Acceleration = Vector3.new(0, -14, 0)
    emitter.Drag = 1.2
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-200, 200)
    emitter.LightInfluence = 1
    emitter.EmissionDirection = Enum.NormalId.Top
    emitter.Enabled = false
    attachment.CFrame = CFrame.lookAt(attachment.Position, attachment.Position + normal)
        * CFrame.Angles(-math.pi / 2, 0, 0)
    emitter.Parent = attachment
    emitter:Emit(math.clamp(math.floor(part.Size.Magnitude * 1.5), 6, 18))
    task.delay(3, function()
        attachment:Destroy()
    end)
end

local function normalOf(part: BasePart): Vector3
    local value = part:GetAttribute("Normal")
    return if typeof(value) == "Vector3" then value else Vector3.new(0, 0, 1)
end

--[[
    Plays the scene for one system Model, then calls `reveal` (which applies the
    repaired look for good). If another cinematic is playing, it just reveals.
]]
-- The valve post's brass wheel turns a couple of times as the repair is made.
local function spinWheel(model: Model)
    local wheel = model:FindFirstChild("VV_RepairPost_Wheel", true)
    if wheel == nil or not wheel:IsA("BasePart") then
        return
    end
    local start = wheel.CFrame
    local pivot = wheel:GetPivot()
    local offset = pivot:ToObjectSpace(start)
    local turns = Instance.new("NumberValue")
    turns.Changed:Connect(function(value: number)
        wheel.CFrame = pivot * CFrame.Angles(0, 0, -value * 2 * math.pi) * offset
    end)
    local tween = TweenService:Create(turns, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Value = 2,
    })
    tween.Completed:Connect(function()
        wheel.CFrame = start
        turns:Destroy()
    end)
    tween:Play()
end

function RepairCinematic.play(model: Model, caption: string, reveal: () -> ())
    spinWheel(model)
    local foliage: { BasePart } = {}
    local others: { BasePart } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") and descendant:GetAttribute("RestoredColor") ~= nil then
            if isFoliage(descendant) then
                table.insert(foliage, descendant)
            else
                table.insert(others, descendant)
            end
        end
    end
    if #foliage == 0 then
        reveal()
        return
    end
    local shot = Cinematic.begin()
    if shot == nil then
        reveal()
        return
    end

    -- Frame the system: the middle of its moss, seen from the way it faces.
    local centre = Vector3.zero
    local facing = Vector3.zero
    for _, part in foliage do
        centre += part.Position
        facing += normalOf(part)
    end
    centre /= #foliage
    facing = Vector3.new(facing.X, math.max(facing.Y, 0) * 0.5, facing.Z)
    if facing.Magnitude < 0.1 then
        facing = Vector3.new(0, 0, 1)
    end
    facing = facing.Unit
    local spread = 0
    for _, part in foliage do
        spread = math.max(spread, (part.Position - centre).Magnitude)
    end
    local distance = math.clamp(spread * 2.2 + 22, 28, 90)
    local side = facing:Cross(Vector3.yAxis)
    side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
    local function view(t: number): CFrame
        -- A slow drift sideways while the moss falls.
        local eye = centre + facing * distance + side * (t * 2.2 - 4) + Vector3.new(0, distance * 0.18, 0)
        return CFrame.lookAt(eye, centre)
    end

    local home = shot.camera.CFrame
    local originals: { [BasePart]: CFrame } = {}
    for _, part in foliage do
        originals[part] = part.CFrame
    end

    shot:tween(view(0), 1.1)
    local ok = shot:wait(1.1)
    if ok then
        shot:follow(view)
        shot:caption(caption)
        ok = shot:wait(0.5)
    end
    local falling: { Tween } = {}
    if ok then
        -- Each clump tears loose a moment apart, tumbles outward and down, and fades.
        local rng = Random.new()
        for _, part in foliage do
            local normal = normalOf(part)
            local delayBy = rng:NextNumber(0, 0.8)
            task.delay(delayBy, function()
                if shot.skipped then
                    return
                end
                leafBurst(part, normal)
                local drop = part.Position.Y - 2
                local target = part.CFrame
                    * CFrame.Angles(rng:NextNumber(-1.5, 1.5), rng:NextNumber(-1.5, 1.5), rng:NextNumber(-1.5, 1.5))
                local fall = CFrame.new(normal * rng:NextNumber(4, 9) - Vector3.new(0, math.min(drop, 40), 0))
                local tween = TweenService:Create(
                    part,
                    TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
                    { CFrame = fall * target, Transparency = 1 }
                )
                table.insert(falling, tween)
                tween:Play()
            end)
        end
        ok = shot:wait(1.6)
    end
    if ok then
        -- The mends shine through and the post lights.
        for _, part in others do
            local colour = part:GetAttribute("RestoredColor")
            local transparency = part:GetAttribute("RestoredTransparency")
            local goal: { [string]: any } = {}
            if typeof(colour) == "Color3" then
                goal.Color = colour
            end
            if type(transparency) == "number" then
                goal.Transparency = transparency
            end
            TweenService:Create(part, TweenInfo.new(0.9), goal):Play()
        end
        ok = shot:wait(1.8)
    end
    shot:caption(nil)
    if ok then
        shot:tween(home, 0.9)
        shot:wait(0.9)
    end
    shot:finish()

    -- Put the clumps back where they grew (now hidden), then show the repaired look.
    for _, tween in falling do
        tween:Cancel()
    end
    for part, cframe in originals do
        part.CFrame = cframe
    end
    reveal()
end

return RepairCinematic
