--!strict

--[[
    How fights sound and the effects of the enemies' second attacks, on this screen.

    Sounds (Config/Sfx): footsteps while a creature walks, a growl when it spots a
    player, its attack, its fall, and a clang when a punch lands on it.

    Second attacks (sent by the server on the EnemyFx remote):
    - Scavenger charge: a screech and a glowing outline while it crouches, then a
      whoosh and a dust trail as it dashes.
    - Sentinel slam: a roar as it crouches, a whoosh as it leaps, a warning circle on
      the ground where it will land (filling up as it falls), then a thud and rumble,
      a shockwave ring rolling out from its feet, a dust burst and a camera shake for
      anyone close.
    Everything here is local decoration; the server decides who gets hurt.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enemies = require(Shared:WaitForChild("Config"):WaitForChild("Enemies"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

-- Footsteps are only worked out for creatures this close to the camera.
local STEP_DISTANCE = 100
-- A creature growls at most this often, so a chase that keeps restarting isn't noisy.
local SPOT_COOLDOWN = 6
local WARNING = Color3.fromHex("#FF9A3D")
local DUST = Color3.fromHex("#CDBFA4")
local WAVE = Color3.fromHex("#E9DEC6")
local RING_SEGMENTS = 28

type Tracked = {
    model: Model,
    root: BasePart,
    sounds: Sfx.CreatureSounds,
    scale: number,
    lastPosition: Vector3,
    walked: number,
    state: string,
    lastSpotAt: number,
}

local EnemyFxController = {}

local tracked: { [Model]: Tracked } = {}
local effects: Folder? = nil
local shakeUntil = 0
local shakeLength = 0
local shakeStrength = 0

local function effectsFolder(): Folder
    local existing = effects
    if existing ~= nil and existing.Parent ~= nil then
        return existing
    end
    local folder = Instance.new("Folder")
    folder.Name = "ClientEffects"
    folder.Parent = workspace
    effects = folder
    return folder
end

local function effectPart(name: string, color: Color3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Color = color
    part.Material = Enum.Material.SmoothPlastic
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    return part
end

-- The ground under `position`, ignoring creatures, players and our own effects.
local function groundAt(position: Vector3): Vector3
    local ignore: { Instance } = { effectsFolder() }
    local enemiesFolder = workspace:FindFirstChild("Enemies")
    if enemiesFolder ~= nil then
        table.insert(ignore, enemiesFolder)
    end
    for _, player in Players:GetPlayers() do
        if player.Character ~= nil then
            table.insert(ignore, player.Character)
        end
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true
    local result = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), params)
    return if result ~= nil then result.Position else position
end

-- A flat disc lying on the ground (a cylinder turned on its side).
local function disc(name: string, centre: Vector3, diameter: number, color: Color3, transparency: number): Part
    local part = effectPart(name, color)
    part.Shape = Enum.PartType.Cylinder
    part.Material = Enum.Material.Neon
    part.Transparency = transparency
    part.Size = Vector3.new(0.12, diameter, diameter)
    part.CFrame = CFrame.new(centre + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
    part.Parent = effectsFolder()
    return part
end

local function shake(strength: number, seconds: number)
    if strength <= 0 then
        return
    end
    local now = os.clock()
    -- A new shake only takes over if it is stronger than what's left of the current one.
    local left = if now < shakeUntil then shakeStrength * (shakeUntil - now) / shakeLength else 0
    if strength > left then
        shakeStrength = strength
        shakeLength = seconds
        shakeUntil = now + seconds
    end
end

local function localRoot(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function dust(at: Vector3, count: number, speed: number, size: number)
    local attachment = Instance.new("Attachment")
    attachment.WorldPosition = at + Vector3.new(0, 0.5, 0)
    attachment.Parent = workspace.Terrain
    local emitter = Instance.new("ParticleEmitter")
    emitter.Color = ColorSequence.new(DUST)
    emitter.LightEmission = 0
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, size * 0.5),
        NumberSequenceKeypoint.new(1, size * 1.6),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.35),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(0.6, 1.1)
    emitter.Speed = NumberRange.new(speed * 0.6, speed)
    emitter.SpreadAngle = Vector2.new(180, 10)
    emitter.EmissionDirection = Enum.NormalId.Top
    emitter.Acceleration = Vector3.new(0, 2, 0)
    emitter.Drag = 3
    emitter.Rate = 0
    emitter.Parent = attachment
    emitter:Emit(count)
    task.delay(1.4, function()
        attachment:Destroy()
    end)
end

-- Sentinel slam telegraph: a faint circle of the full reach, and a brighter one that
-- fills it as the Sentinel falls, so the moment it lands reads clearly.
local function slamWarning(position: Vector3, seconds: number, radius: number)
    local ground = groundAt(position)
    local outer = disc("SlamReach", ground, radius * 2, WARNING, 0.82)
    local inner = disc("SlamFill", ground + Vector3.new(0, 0.02, 0), radius * 0.4, WARNING, 0.6)
    TweenService:Create(inner, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Size = Vector3.new(0.12, radius * 2, radius * 2),
    }):Play()
    task.delay(seconds + 0.05, function()
        outer:Destroy()
        inner:Destroy()
    end)
end

-- The slam lands: a ring of dust and stone rolls out from the Sentinel's feet.
local function shockwave(position: Vector3, radius: number)
    local ground = groundAt(position)
    local duration = 0.45
    for i = 1, RING_SEGMENTS do
        local angle = (i / RING_SEGMENTS) * math.pi * 2
        local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
        local function segment(r: number): CFrame
            local point = ground + direction * r + Vector3.new(0, 0.4, 0)
            return CFrame.lookAt(point, point + direction)
        end
        local startLength = 2 * math.pi * 1.5 / RING_SEGMENTS + 0.3
        local endLength = 2 * math.pi * radius / RING_SEGMENTS + 0.3
        local part = effectPart("Shockwave", WAVE)
        part.Size = Vector3.new(startLength, 1.4, 0.7)
        part.Transparency = 0.15
        part.CFrame = segment(1.5)
        part.Parent = effectsFolder()
        TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            CFrame = segment(radius),
            Size = Vector3.new(endLength, 0.3, 0.4),
            Transparency = 1,
        }):Play()
        task.delay(duration + 0.05, function()
            part:Destroy()
        end)
    end
    -- A quick flash of the whole area it reached.
    local flash = disc("SlamFlash", ground, radius * 2, WAVE, 0.55)
    TweenService:Create(flash, TweenInfo.new(0.35), { Transparency = 1 }):Play()
    task.delay(0.4, function()
        flash:Destroy()
    end)
    dust(ground, 40, radius * 1.6, 2.2)

    -- The camera shakes for anyone close; hardest right under it.
    local root = localRoot()
    if root ~= nil then
        local distance = (root.Position - ground).Magnitude
        local reach = radius * 3
        if distance < reach then
            shake(0.9 * (1 - distance / reach), 0.5)
        end
    end
end

local function windupGlow(model: Model, seconds: number)
    local highlight = Instance.new("Highlight")
    highlight.Name = "SpecialWindup"
    highlight.FillColor = WARNING
    highlight.FillTransparency = 0.85
    highlight.OutlineColor = WARNING
    highlight.OutlineTransparency = 0.6
    highlight.DepthMode = Enum.HighlightDepthMode.Occluded
    highlight.Parent = model
    -- Flickers faster and faster as the wind-up runs out.
    local started = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.RenderStepped:Connect(function()
        local t = os.clock() - started
        if t >= seconds or highlight.Parent == nil then
            connection:Disconnect()
            highlight:Destroy()
            return
        end
        local rate = 6 + 18 * (t / seconds)
        local pulse = (math.sin(t * rate) + 1) / 2
        highlight.OutlineTransparency = 0.2 + pulse * 0.6
        highlight.FillTransparency = 0.7 + pulse * 0.25
    end)
end

local function dashTrail(root: BasePart, seconds: number)
    local attachment = Instance.new("Attachment")
    attachment.Position = Vector3.new(0, -root.Size.Y / 2, 0)
    attachment.Parent = root
    local emitter = Instance.new("ParticleEmitter")
    emitter.Color = ColorSequence.new(DUST)
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(1, 2.5),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.4),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(0.4, 0.7)
    emitter.Speed = NumberRange.new(1, 3)
    emitter.SpreadAngle = Vector2.new(60, 60)
    emitter.Rate = 40
    emitter.Drag = 2
    emitter.Parent = attachment
    task.delay(seconds, function()
        emitter.Enabled = false
        task.wait(0.8)
        attachment:Destroy()
    end)
end

local function soundsFor(model: Model): Sfx.CreatureSounds?
    local kind = model:GetAttribute("EnemyType")
    if not Enemies.isEnemyTypeId(kind) then
        return nil
    end
    return Sfx.forCreature(kind :: Enemies.EnemyTypeId)
end

local function onEnemyFx(model: unknown, kind: unknown, position: unknown, seconds: unknown, radius: unknown)
    if typeof(model) ~= "Instance" or not (model :: Instance):IsA("Model") then
        return
    end
    local enemy = model :: Model
    local root = enemy.PrimaryPart
    local sounds = soundsFor(enemy)
    if root == nil or sounds == nil then
        return
    end
    local time = if type(seconds) == "number" then seconds else 0.6
    local reach = if type(radius) == "number" then radius else 10
    local at = if typeof(position) == "Vector3" then position :: Vector3 else root.Position

    if kind == "SpecialWindup" then
        if sounds.specialWindup ~= nil then
            SoundPlayer.play(sounds.specialWindup, root)
        end
        windupGlow(enemy, time)
        if enemy:GetAttribute("EnemyType") == "Scavenger" then
            -- Scraping its feet, ready to go.
            dust(at - Vector3.new(0, root.Size.Y / 2, 0), 8, 4, 0.8)
        end
    elseif kind == "Charge" then
        if sounds.special ~= nil then
            SoundPlayer.play(sounds.special, root)
        end
        dashTrail(root, time)
    elseif kind == "SlamLeap" then
        if sounds.special ~= nil then
            SoundPlayer.play(sounds.special, root)
        end
        slamWarning(at, time, reach)
    elseif kind == "Slam" then
        local impact: { Sfx.Sound } = sounds.impact or {}
        for _, s in impact do
            SoundPlayer.play(s, at)
        end
        shockwave(at, reach)
    end
end

local function track(instance: Instance)
    if not instance:IsA("Model") or tracked[instance] ~= nil then
        return
    end
    local model = instance
    local root = model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 5)
    local sounds = soundsFor(model)
    if root == nil or not root:IsA("BasePart") or sounds == nil then
        return
    end
    local scale = model:GetAttribute("Scale")
    local entry: Tracked = {
        model = model,
        root = root,
        sounds = sounds,
        scale = if type(scale) == "number" then scale else 1,
        lastPosition = root.Position,
        walked = 0,
        state = tostring(model:GetAttribute("State")),
        lastSpotAt = -math.huge,
    }
    tracked[model] = entry

    model:GetAttributeChangedSignal("State"):Connect(function()
        local state = tostring(model:GetAttribute("State"))
        local previous = entry.state
        entry.state = state
        if state == "Chase" and previous == "Idle" then
            local now = os.clock()
            if now - entry.lastSpotAt >= SPOT_COOLDOWN then
                entry.lastSpotAt = now
                SoundPlayer.play(sounds.spot, root)
            end
        elseif state == "Chase" and previous == "Windup" then
            SoundPlayer.play(sounds.attack, root)
        elseif state == "Defeated" then
            if sounds.defeat ~= nil then
                SoundPlayer.play(sounds.defeat, root.Position)
            end
            tracked[model] = nil
        end
    end)

    -- A clang each time a punch lands.
    local lastHealth = model:GetAttribute("Health")
    model:GetAttributeChangedSignal("Health"):Connect(function()
        local health = model:GetAttribute("Health")
        if type(health) == "number" and type(lastHealth) == "number" and health < lastHealth then
            SoundPlayer.play(Sfx.punchHit, root)
        end
        lastHealth = health
    end)

    model.Destroying:Connect(function()
        tracked[model] = nil
    end)
end

local function footsteps()
    local camera = workspace.CurrentCamera
    for model, entry in tracked do
        if model.Parent == nil then
            tracked[model] = nil
            continue
        end
        local position = entry.root.Position
        local moved = Vector3.new(position.X - entry.lastPosition.X, 0, position.Z - entry.lastPosition.Z).Magnitude
        entry.lastPosition = position
        local step = entry.sounds.step
        -- No steps in mid-air (a leap) or for creatures far away.
        if
            step == nil
            or entry.root.Anchored
            or (camera ~= nil and (camera.CFrame.Position - position).Magnitude > STEP_DISTANCE)
        then
            entry.walked = 0
            continue
        end
        -- Jumps of more than a few studs a frame are teleports, not walking.
        if moved > 6 then
            continue
        end
        entry.walked += moved
        local every = Sfx.stepDistance(entry.sounds, entry.scale)
        if entry.walked >= every then
            entry.walked = 0
            -- Bigger creatures step louder.
            SoundPlayer.play(step, entry.root, math.clamp(entry.scale, 0.6, 1.5))
        end
    end
end

local function applyShake()
    local now = os.clock()
    if now >= shakeUntil then
        return
    end
    local camera = workspace.CurrentCamera
    if camera == nil then
        return
    end
    local amount = shakeStrength * (shakeUntil - now) / shakeLength
    local t = now * 30
    camera.CFrame = camera.CFrame
        * CFrame.Angles(
            math.rad(math.noise(t, 0.3) * 2.5 * amount),
            math.rad(math.noise(t, 7.1) * 2.5 * amount),
            math.rad(math.noise(t, 13.7) * 1.5 * amount)
        )
end

function EnemyFxController.start(remotes: Folder)
    local remote = remotes:WaitForChild(Remotes.EnemyFx) :: RemoteEvent
    remote.OnClientEvent:Connect(onEnemyFx)

    for _, model in CollectionService:GetTagged("Enemy") do
        task.spawn(track, model)
    end
    CollectionService:GetInstanceAddedSignal("Enemy"):Connect(function(model: Instance)
        task.spawn(track, model)
    end)
    RunService.Heartbeat:Connect(footsteps)
    -- Straight after the camera scripts move the camera, so the shake adds to it.
    RunService:BindToRenderStep("EnemyFxShake", Enum.RenderPriority.Camera.Value + 1, applyShake)
end

return EnemyFxController
