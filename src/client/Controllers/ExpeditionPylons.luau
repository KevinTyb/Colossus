--!strict

--[[
    The old network's pylons, as this player sees them (server World/NetworkPylons builds them,
    broken and dark): those their job "Restore the Network" asks for spark, and can be mended.
    A mended one shines, and the light runs on to the next in the line. It stays so until
    other jobs hang on the board. The server checks each repair (ExpeditionService).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local ExpeditionBoard = require(Shared:WaitForChild("Expeditions"):WaitForChild("ExpeditionBoard"))
local Expeditions = require(Shared:WaitForChild("Config"):WaitForChild("Expeditions"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)

local TAG = "NetworkPylon"
local DARK, LIT = Color3.fromHex("#1F7A74"), Color3.fromHex("#7CF5DC")
local SPARK = Color3.fromHex("#FFD9A0")
local MEND_SECONDS = 1.2
local LINE_WIDTH, SAGS = 0.45, 5

type Look = "Dark" | "Broken" | "Lit"
type Pylon = {
    area: Areas.AreaId,
    spot: number,
    solid: BasePart,
    glow: BasePart,
    top: Attachment,
    look: Look,
    -- What it has only while it looks so.
    extras: { Instance },
}

local ExpeditionPylons = {}

local pylons: { [Model]: Pylon } = {}
local lines: { [string]: Beam } = {}

local function lamp(at: Attachment): PointLight
    local light = Instance.new("PointLight")
    light.Color = LIT
    light.Range = 22
    light.Brightness = 0
    light.Shadows = false
    light.Parent = at
    return light
end

local function sparks(at: Attachment): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    emitter.Color = ColorSequence.new(SPARK, LIT)
    emitter.LightEmission = 1
    emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
    emitter.Lifetime = NumberRange.new(0.3, 0.7)
    emitter.Speed = NumberRange.new(4, 9)
    emitter.SpreadAngle = Vector2.new(70, 70)
    emitter.Acceleration = Vector3.new(0, -22, 0)
    emitter.Rate = 7
    emitter.Parent = at
    return emitter
end

local function mendPrompt(pylon: Pylon, remote: RemoteEvent): ProximityPrompt
    local view = ExpeditionDay.view("Restore")
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Mend"
    prompt.ObjectText = if view ~= nil then `Pylon, {Expeditions.describeCost(view.job)}` else "Pylon"
    prompt.HoldDuration = MEND_SECONDS
    prompt.MaxActivationDistance = Expeditions.PylonReach
    prompt.RequiresLineOfSight = false
    prompt.Triggered:Connect(function()
        remote:FireServer("Spot", "Restore", pylon.spot)
    end)
    prompt.Parent = pylon.solid
    return prompt
end

-- `isNew` when it changed before the player's eyes, not because it only now came into sight.
local function show(pylon: Pylon, look: Look, isNew: boolean, remote: RemoteEvent)
    pylon.look = look
    for _, extra in pylon.extras do
        extra:Destroy()
    end
    table.clear(pylon.extras)
    local seconds = if isNew then 1.1 else 0
    TweenService:Create(pylon.glow, TweenInfo.new(seconds), { Color = if look == "Lit" then LIT else DARK }):Play()
    if look == "Broken" then
        table.insert(pylon.extras, sparks(pylon.top))
        table.insert(pylon.extras, mendPrompt(pylon, remote))
    elseif look == "Lit" then
        local light = lamp(pylon.top)
        table.insert(pylon.extras, light)
        TweenService:Create(light, TweenInfo.new(seconds), { Brightness = 2.2 }):Play()
        if isNew then
            local burst = sparks(pylon.top)
            burst.Rate = 0
            burst:Emit(26)
            table.insert(pylon.extras, burst)
            SoundPlayer.play(Sfx.sanctuary.stair, pylon.solid, 1.3, 0.75)
        end
    end
end

-- The light between two mended pylons, hanging a little like a rope.
local function drawLine(name: string, from: Pylon, to: Pylon, isNew: boolean)
    local beam = Instance.new("Beam")
    beam.Name = "NetworkLine"
    beam.Attachment0, beam.Attachment1 = from.top, to.top
    beam.Color = ColorSequence.new(LIT)
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.FaceCamera = true
    beam.Segments = 24
    beam.Transparency = NumberSequence.new(0.35)
    -- (Both attachments point down, so one end's curve is turned round.)
    beam.CurveSize0, beam.CurveSize1 = SAGS, -SAGS
    beam.Width0, beam.Width1 = 0, 0
    beam.Parent = from.solid
    TweenService:Create(beam, TweenInfo.new(if isNew then 1.6 else 0), {
        Width0 = LINE_WIDTH,
        Width1 = LINE_WIDTH,
    }):Play()
    lines[name] = beam
end

local function find(area: Areas.AreaId, spot: number): Pylon?
    for _, pylon in pylons do
        if pylon.area == area and pylon.spot == spot then
            return pylon
        end
    end
    return nil
end

local function wanted(pylon: Pylon): Look
    local state, view = StateController.get(), ExpeditionDay.view("Restore")
    if state == nil or view == nil or view.job.area ~= pylon.area then
        return "Dark"
    end
    if ExpeditionBoard.isMended(state.expeditions, pylon.area, pylon.spot, ExpeditionDay.today()) then
        return "Lit"
    end
    return if ExpeditionDay.isOpen("Restore", pylon.spot) then "Broken" else "Dark"
end

local function update(remote: RemoteEvent)
    for _, pylon in pylons do
        local look: Look = wanted(pylon)
        if look ~= pylon.look then
            show(pylon, look, pylon.look == "Broken", remote)
        end
    end
    for area: Areas.AreaId, set in Expeditions.pylons do
        for spot = 1, #set.spots - 1 do
            local name = `{area} {spot}`
            local from, to = find(area, spot), find(area, spot + 1)
            local isOn = from ~= nil and to ~= nil and from.look == "Lit" and to.look == "Lit"
            local line: Beam? = lines[name]
            if line ~= nil and (not isOn or line.Parent == nil) then
                line:Destroy()
                lines[name] = nil
                line = nil
            end
            if line == nil and isOn and from ~= nil and to ~= nil then
                drawLine(name, from, to, true)
            end
        end
    end
end

local function add(instance: Instance)
    if not instance:IsA("Model") or pylons[instance] ~= nil then
        return
    end
    local solid, glow = instance.PrimaryPart, instance:FindFirstChild("Glow")
    local area, spot = instance:GetAttribute("Area"), instance:GetAttribute("Spot")
    if solid == nil or glow == nil or not glow:IsA("BasePart") or type(spot) ~= "number" then
        return
    end
    local top = Instance.new("Attachment")
    top.Name = "Top"
    top.Parent = solid
    -- Its own right points down (see drawLine).
    top.WorldCFrame = CFrame.new(glow.Position) * CFrame.Angles(0, 0, -math.pi / 2)
    pylons[instance] = {
        area = area :: Areas.AreaId,
        spot = spot,
        solid = solid,
        glow = glow,
        top = top,
        look = "Dark",
        extras = {},
    }
end

function ExpeditionPylons.start(remote: RemoteEvent)
    for _, instance in CollectionService:GetTagged(TAG) do
        add(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
    CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance: Instance)
        pylons[instance :: Model] = nil
    end)
    StateController.subscribe(function()
        update(remote)
    end)
    -- They come and go with the distance, and the day can turn.
    task.spawn(function()
        while true do
            task.wait(1)
            update(remote)
        end
    end)
end

return ExpeditionPylons
