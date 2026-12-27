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
      a shockwave ring rolling out from its feet, rocks thrown up, cracks in the
      ground, a dust burst and a camera shake for anyone close.
    The ring, rocks, cracks and dust use the FX kit art (Config/EffectsArt) when the
    place has it, and plain parts otherwise.
    Everything here is local decoration; the server decides who gets hurt.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EffectsArt = require(Shared:WaitForChild("Config"):WaitForChild("EffectsArt"))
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

local function fxKit(): Instance?
    local art = ReplicatedStorage:FindFirstChild("Art")
    return if art ~= nil then art:FindFirstChild(EffectsArt.KitName) else nil
end

-- A copy of a kit mesh, ready to use as an effect (or nil if the place has no kit).
local function kitPart(name: string): BasePart?
    local kit = fxKit()
    local found = if kit ~= nil then kit:FindFirstChild(name, true) else nil
    if found == nil or not found:IsA("BasePart") then
        return nil
    end
    local part = found:Clone()
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    -- The importer can bake a tilt into pivots; effects are placed by CFrame anyway.
    part.PivotOffset = CFrame.new()
    return part
end

local function kitRockNames(): { string }
    local names: { string } = {}
    local kit = fxKit()
    if kit == nil then
        return names
    end
    for _, descendant in kit:GetDescendants() do
        local prefix = EffectsArt.RockPrefix
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #prefix) == prefix then
            table.insert(names, descendant.Name)
        end
    end
    return names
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

-- How much of a shake is left for a player who asks for reduced motion.
local SOFT_SHAKE = 0.35

local function shake(wanted: number, seconds: number)
    if wanted <= 0 then
        return
    end
    local strength = if GuiService.ReducedMotionEnabled then wanted * SOFT_SHAKE else wanted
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
    if EffectsArt.DustPuffTexture ~= "" then
        emitter.Texture = EffectsArt.DustPuffTexture
        emitter.Rotation = NumberRange.new(0, 360)
        emitter.RotSpeed = NumberRange.new(-40, 40)
    end
    emitter.Parent = attachment
    emitter:Emit(count)
    task.delay(1.4, function()
        attachment:Destroy()
    end)
end

-- Bright splinters flying off something that was hit.
local function sparks(at: Vector3, count: number, color: Color3)
    local attachment = Instance.new("Attachment")
    attachment.WorldPosition = at
    attachment.Parent = workspace.Terrain
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.6), color)
    emitter.LightEmission = 1
    emitter.LightInfluence = 0
    emitter.Size = NumberSequence.new(0.8, 0)
    emitter.Lifetime = NumberRange.new(0.25, 0.55)
    emitter.Speed = NumberRange.new(14, 30)
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Acceleration = Vector3.new(0, -45, 0)
    emitter.Drag = 2
    emitter.Rate = 0
    emitter.Parent = attachment
    emitter:Emit(count)
    task.delay(1, function()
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

-- Fallback ring: plain blocks in a circle, rolling outwards.
local function segmentRing(ground: Vector3, radius: number, duration: number)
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
end

-- The kit's ring of stone shards, scaled out from the Sentinel's feet to the full reach.
local function meshRing(ring: BasePart, ground: Vector3, radius: number, duration: number): ()
    -- The art is 1 stud in radius; it starts at 1.5 studs and grows to the reach.
    local base = ring.Size
    local function sized(r: number, flatten: number): Vector3
        return Vector3.new(base.X * r, base.Y * math.max(r * 0.12, 1) * flatten, base.Z * r)
    end
    local spin = math.random() * math.pi * 2
    local function at(size: Vector3): CFrame
        return CFrame.new(ground + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, spin, 0)
    end
    local startSize = sized(1.5, 1)
    local endSize = sized(radius, 0.4)
    ring.Size = startSize
    ring.CFrame = at(startSize)
    ring.Parent = effectsFolder()
    TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = endSize,
        CFrame = at(endSize),
    }):Play()
    TweenService:Create(
        ring,
        TweenInfo.new(duration * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, duration * 0.5),
        {
            Transparency = 1,
        }
    ):Play()
    task.delay(duration + 0.05, function()
        ring:Destroy()
    end)
end

-- Rocks thrown up around the landing, falling back down and fading.
local function throwRocks(ground: Vector3, radius: number)
    local names = kitRockNames()
    local count = 7
    for i = 1, count do
        local rock: BasePart
        local name = if #names > 0 then names[math.random(1, #names)] else nil
        local fromKit = if name ~= nil then kitPart(name) else nil
        if fromKit ~= nil then
            rock = fromKit
        else
            local block = effectPart("Rock", Color3.fromHex("#8A7F72"))
            block.Material = Enum.Material.Slate
            block.Size = Vector3.one * 0.9
            rock = block
        end
        local size = 0.6 + math.random() * 0.9
        rock.Size = rock.Size * size
        local angle = (i / count) * math.pi * 2 + math.random() * 0.6
        local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
        local from = ground + direction * (1 + math.random() * 2)
        local to = ground + direction * radius * (0.4 + math.random() * 0.5)
        local height = 4 + math.random() * 5
        local spin = Vector3.new(math.random() * 8 - 4, math.random() * 8 - 4, math.random() * 8 - 4)
        local flight = 0.55 + math.random() * 0.25
        rock.CFrame = CFrame.new(from)
        rock.Parent = effectsFolder()
        local started = os.clock()
        local connection: RBXScriptConnection
        connection = RunService.Heartbeat:Connect(function()
            local t = (os.clock() - started) / flight
            if rock.Parent == nil then
                connection:Disconnect()
                return
            end
            if t >= 1 then
                connection:Disconnect()
                rock.CFrame = CFrame.new(to + Vector3.new(0, rock.Size.Y * 0.3, 0)) * rock.CFrame.Rotation
                TweenService
                    :Create(rock, TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.8), {
                        Transparency = 1,
                    })
                    :Play()
                task.delay(1.5, function()
                    rock:Destroy()
                end)
                return
            end
            local point = from:Lerp(to, t) + Vector3.new(0, height * 4 * t * (1 - t), 0)
            rock.CFrame = CFrame.new(point) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
        end)
    end
end

-- Cracks in the ground where it landed, fading after a moment.
local function crack(ground: Vector3, radius: number)
    if EffectsArt.SlamCrackTexture == "" then
        return
    end
    local part = effectPart("SlamCrack", Color3.new(1, 1, 1))
    part.Transparency = 1
    part.Size = Vector3.new(radius * 1.3, 0.05, radius * 1.3)
    part.CFrame = CFrame.new(ground + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
    local decal = Instance.new("Decal")
    decal.Texture = EffectsArt.SlamCrackTexture
    decal.Face = Enum.NormalId.Top
    decal.Parent = part
    part.Parent = effectsFolder()
    TweenService:Create(decal, TweenInfo.new(1.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 2.5), {
        Transparency = 1,
    }):Play()
    task.delay(3.8, function()
        part:Destroy()
    end)
end

-- The slam lands: a ring of dust and stone rolls out from the Sentinel's feet.
local function shockwave(position: Vector3, radius: number)
    local ground = groundAt(position)
    local duration = 0.45
    local ring = kitPart(EffectsArt.SlamRing)
    if ring ~= nil then
        meshRing(ring, ground, radius, duration)
    else
        segmentRing(ground, radius, duration)
    end
    throwRocks(ground, radius)
    crack(ground, radius)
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
    if EffectsArt.DustPuffTexture ~= "" then
        emitter.Texture = EffectsArt.DustPuffTexture
        emitter.Rotation = NumberRange.new(0, 360)
    end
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
    -- Bosses make their own sounds (BossController).
    if not instance:IsA("Model") or tracked[instance] ~= nil or instance:GetAttribute("Boss") == true then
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

-- Shared with the boss fight's effects, so there's one camera shake and one dust look.
-- `strength` 1 is a strong shake.
function EnemyFxController.shake(strength: number, seconds: number)
    shake(strength, seconds)
end

function EnemyFxController.dust(at: Vector3, count: number, speed: number, size: number)
    dust(at, count, speed, size)
end

function EnemyFxController.sparks(at: Vector3, count: number, color: Color3)
    sparks(at, count, color)
end

-- The orange circle that warns where a blow will land, filling up until it does.
function EnemyFxController.slamWarning(position: Vector3, seconds: number, radius: number)
    slamWarning(position, seconds, radius)
end

-- A ring of dust and stone rolling out from where a blow landed, with a shake.
function EnemyFxController.shockwave(position: Vector3, radius: number)
    shockwave(position, radius)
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
