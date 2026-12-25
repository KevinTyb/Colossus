--!strict

--[[
    The Warden's field on this screen (M4, docs 15-Warden.md): its own night instead of
    the valley's sky, black smoke round its edges, ash drifting up, and in phase 2 the
    storm.

    Phase 1 is close to black. Once the storm begins (the WardenArena part's StormAt),
    the dark lifts to a deep violet and each lightning strike shows a side of what
    stands round the field (Shared/World/WardenArena works out when and which, the same
    for everyone). A strike is one flash that dies away, never a strobe, and it is far
    softer for a player whose device asks for reduced motion.

    Being on the field at all is what turns this on, so dying or leaving always brings
    the valley's sky back. The server (WardenService) moves the player behind the black
    screen drawn here.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local WardenArena = require(Shared:WaitForChild("World"):WaitForChild("WardenArena"))

local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenIntro = require(script.Parent.WardenIntro)
local WeatherController = require(script.Parent.WeatherController)

local hex = Color3.fromHex
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- Phase 1: only what is near you, and him.
local DARK: WeatherController.Look = {
    brightness = 0.35,
    exposure = 0,
    ambient = hex("#15121C"),
    outdoor = hex("#1D1927"),
    atmosphereColor = hex("#0B0910"),
    decay = hex("#050407"),
    density = 0.62,
    haze = 2.4,
}
-- Phase 2 between strikes: a deep violet you can fight in.
local STORM: WeatherController.Look = {
    brightness = 0.9,
    exposure = 0.05,
    ambient = hex("#2A2440"),
    outdoor = hex("#3A3358"),
    atmosphereColor = hex("#231C3C"),
    decay = hex("#120E22"),
    density = 0.5,
    haze = 2.2,
}
-- The top of a strike.
local FLASH: WeatherController.Look = {
    brightness = 3.4,
    exposure = 0.3,
    ambient = hex("#6E749E"),
    outdoor = hex("#A4AEDC"),
    atmosphereColor = hex("#A9B4EA"),
    decay = hex("#5B5F92"),
    density = 0.3,
    haze = 1.6,
}
-- Seconds the dark takes to lift as the storm begins (and to close in again after).
local STORM_BLEND_SECONDS = 1.6
-- How much of a strike is left for a player who asks for reduced motion.
local SOFT_FLASH = 0.35
-- Thunder follows its strike by this long.
local THUNDER_DELAY = 0.7
local FADE_SECONDS = 0.8
-- How long to wait for the field to be there before the intro.
local ARRIVE_SECONDS = 6

local WardenArenaController = {}

type Piece = { side: number, from: number, shown: number }

local pieces: { [BasePart]: Piece } = {}
local black: Frame? = nil
local inside = false
local stormBlend = 0
local flash = 0
local strike: WardenArena.Strike? = nil
local folder: Folder? = nil
local ash: BasePart? = nil
local lamp: PointLight? = nil
local bolt: { BasePart } = {}

local function lerp(a: number, b: number, k: number): number
    return a + (b - a) * k
end

local function blend(a: WeatherController.Look, b: WeatherController.Look, k: number): WeatherController.Look
    return {
        brightness = lerp(a.brightness, b.brightness, k),
        exposure = lerp(a.exposure, b.exposure, k),
        ambient = a.ambient:Lerp(b.ambient, k),
        outdoor = a.outdoor:Lerp(b.outdoor, k),
        atmosphereColor = a.atmosphereColor:Lerp(b.atmosphereColor, k),
        decay = a.decay:Lerp(b.decay, k),
        density = lerp(a.density, b.density, k),
        haze = lerp(a.haze, b.haze, k),
    }
end

local function look(): WeatherController.Look
    return blend(blend(DARK, STORM, stormBlend), FLASH, flash)
end

local function arenaBox(): BasePart?
    for _, instance in CollectionService:GetTagged("WardenArena") do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

local function tagged(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

-- What stands round the field is hidden on this screen until a strike shows it.
local function trackPiece(instance: Instance)
    if not instance:IsA("BasePart") then
        return
    end
    local side, from = instance:GetAttribute("Side"), instance:GetAttribute("FromStrike")
    pieces[instance] = {
        side = if type(side) == "number" then side else 0,
        from = if type(from) == "number" then from else 1,
        shown = 0,
    }
    instance.LocalTransparencyModifier = 1
end

local function showPieces()
    local current = strike
    -- Solid while the flash is bright, then gone with the last of it.
    local light = math.clamp(flash * 2.6, 0, 1)
    for part, piece in pieces do
        local shown = if current ~= nil
                and light > 0
                and WardenArena.shows(current, piece.side, piece.from)
            then light
            else 0
        if math.abs(shown - piece.shown) > 0.004 or (shown == 0 and piece.shown ~= 0) then
            piece.shown = shown
            part.LocalTransparencyModifier = 1 - shown
        end
    end
end

local function quietPart(name: string, size: Vector3, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Transparency = 1
    part.Size = size
    part.Parent = parent
    return part
end

-- Black smoke rolling along the field's broken edges, three banks to a side.
local function buildSmoke(centre: CFrame, parent: Instance)
    for side = 0, 3 do
        for i = -1, 1 do
            local bank = quietPart("WardenSmoke", Vector3.new(70, 1, 24), parent)
            bank.CFrame = centre * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(i * 84, -10, 134)
            local smoke = Instance.new("ParticleEmitter")
            smoke.Texture = SMOKE
            smoke.Color = ColorSequence.new(hex("#17131C"), hex("#08060A"))
            smoke.LightEmission = 0
            smoke.LightInfluence = 0.5
            smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 26), NumberSequenceKeypoint.new(1, 58) })
            smoke.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.25, 0.3),
                NumberSequenceKeypoint.new(0.7, 0.4),
                NumberSequenceKeypoint.new(1, 1),
            })
            smoke.Lifetime = NumberRange.new(9, 13)
            smoke.Speed = NumberRange.new(1.5, 3.5)
            smoke.SpreadAngle = Vector2.new(35, 35)
            smoke.Rotation = NumberRange.new(0, 360)
            smoke.RotSpeed = NumberRange.new(-5, 5)
            smoke.EmissionDirection = Enum.NormalId.Top
            smoke.Rate = 1.1
            smoke.Parent = bank
            smoke:Emit(8)
        end
    end
end

-- Ash drifting up out of the stone, wherever you stand.
local function buildAsh(parent: Instance): BasePart
    local part = quietPart("WardenAsh", Vector3.new(110, 1, 110), parent)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SMOKE
    emitter.Color = ColorSequence.new(hex("#8A8294"), hex("#4A4452"))
    emitter.LightEmission = 0.15
    emitter.LightInfluence = 0.3
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.12, 0.05),
        NumberSequenceKeypoint.new(1, 0.28, 0.1),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.15, 0.2),
        NumberSequenceKeypoint.new(0.8, 0.35),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(7, 11)
    emitter.Speed = NumberRange.new(1.4, 3.4)
    emitter.SpreadAngle = Vector2.new(14, 14)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-40, 40)
    emitter.EmissionDirection = Enum.NormalId.Top
    emitter.Rate = 34
    emitter.Parent = part
    return part
end

local function clearBolt()
    for _, part in bolt do
        part:Destroy()
    end
    table.clear(bolt)
end

-- A jagged bolt coming down behind whatever this strike shows.
local function throwBolt(centre: CFrame, now: WardenArena.Strike, parent: Instance)
    clearBolt()
    local sides = WardenArena.Sides
    local toward = Vector3.new(0, 0, -1)
    if now.side == sides.Thumb then
        toward = Vector3.new(1, 0, -0.25)
    elseif now.side == sides.Door then
        toward = Vector3.new(0.2, 0, 1)
    elseif now.side == sides.Giant then
        toward = Vector3.new(-1, 0, -0.15)
    end
    local rng = Random.new(now.index * 31)
    local across = Vector3.new(-toward.Z, 0, toward.X)
    local foot = toward.Unit * rng:NextNumber(290, 340) + across * rng:NextNumber(-70, 70)
    local function run(from: Vector3, to: Vector3, count: number, width: number, stray: number)
        local last = from
        for i = 1, count do
            local k = i / count
            local at = from:Lerp(to, k)
            if i < count then
                at += Vector3.new(rng:NextNumber(-stray, stray), rng:NextNumber(-8, 8), rng:NextNumber(-stray, stray))
            end
            local a, b = centre:PointToWorldSpace(last), centre:PointToWorldSpace(at)
            local part = quietPart("WardenBolt", Vector3.new(width, width, (b - a).Magnitude + width), parent)
            part.Material = Enum.Material.Neon
            part.Color = hex("#E4E9FF")
            part.Transparency = 0
            part.CFrame = CFrame.lookAt((a + b) / 2, b)
            table.insert(bolt, part)
            last = at
        end
    end
    local top = foot + Vector3.new(rng:NextNumber(-60, 60), 430, rng:NextNumber(-60, 60))
    run(top, foot + Vector3.new(0, -50, 0), 10, 2.6, 22)
    local fork = top:Lerp(foot, 0.45)
    run(fork, fork + Vector3.new(rng:NextNumber(-90, 90), -150, rng:NextNumber(-90, 90)), 5, 1.4, 16)
end

local function enterField(box: BasePart)
    inside = true
    stormBlend, flash, strike = 0, 0, nil
    local made = Instance.new("Folder")
    made.Name = "WardenNight"
    made.Parent = workspace
    folder = made
    local centre = box.CFrame * CFrame.new(0, -box.Size.Y / 2, 0)
    buildSmoke(centre, made)
    ash = buildAsh(made)
    WeatherController.setRealm(look)
end

local function leaveField()
    inside = false
    WeatherController.setRealm(nil)
    clearBolt()
    flash, strike = 0, nil
    showPieces()
    if folder ~= nil then
        folder:Destroy()
        folder = nil
    end
    ash = nil
    if lamp ~= nil then
        lamp:Destroy()
        lamp = nil
    end
end

-- A faint light on you, so the ground near you always shows.
local function carryLamp(root: BasePart)
    local held = lamp
    if held ~= nil and held.Parent ~= root then
        held:Destroy()
        held = nil
    end
    if held == nil then
        local made = Instance.new("PointLight")
        made.Name = "WardenLamp"
        made.Color = hex("#C9BCD8")
        made.Range = 34
        made.Shadows = false
        made.Parent = root
        lamp = made
        held = made
    end
    if held ~= nil then
        held.Brightness = lerp(1.1, 0.5, stormBlend)
    end
end

local function updateStorm(box: BasePart, dt: number)
    local stormAt = box:GetAttribute("StormAt")
    local on = type(stormAt) == "number"
    local step = dt / STORM_BLEND_SECONDS
    stormBlend = math.clamp(stormBlend + (if on then step else -step), 0, 1)
    if type(stormAt) ~= "number" then
        strike = nil
        flash = 0
        clearBolt()
        return
    end
    local elapsed = workspace:GetServerTimeNow() - stormAt
    local now = WardenArena.strikeAt(elapsed, strike)
    if now ~= nil then
        local fresh = strike == nil or strike.index ~= now.index
        local since = elapsed - now.at
        local soft = if GuiService.ReducedMotionEnabled then SOFT_FLASH else 1
        flash = WardenArena.flash(since) * now.power * soft
        if fresh and since < 0.5 and folder ~= nil then
            throwBolt(box.CFrame * CFrame.new(0, -box.Size.Y / 2, 0), now, folder)
            local power = now.power
            task.delay(THUNDER_DELAY, function()
                local camera = workspace.CurrentCamera
                if inside and camera ~= nil then
                    SoundPlayer.play(Sfx.warden.thunder, camera.CFrame.Position, power)
                    SoundPlayer.play(Sfx.warden.thunderRoll, camera.CFrame.Position, power)
                end
            end)
        end
        for _, part in bolt do
            part.Transparency = math.clamp(1 - flash * 1.6, 0, 1)
        end
        if flash <= 0 then
            clearBolt()
        end
    end
    strike = now
end

local function update(dt: number)
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local box = arenaBox()
    local on = false
    if box ~= nil and root ~= nil and root:IsA("BasePart") then
        local at = root.Position
        on = WardenArena.contains(at.X, at.Y, at.Z)
    end
    if not on or box == nil or root == nil or not root:IsA("BasePart") then
        if inside then
            leaveField()
        end
        return
    end
    if not inside then
        enterField(box)
    end
    updateStorm(box, dt)
    showPieces()
    carryLamp(root)
    local camera = workspace.CurrentCamera
    if ash ~= nil and camera ~= nil then
        local at = camera.CFrame.Position
        ash.Position = Vector3.new(at.X, box.Position.Y - box.Size.Y / 2 + 0.6, at.Z)
    end
end

local function fade(toBlack: boolean)
    local frame = black
    if frame ~= nil then
        TweenService:Create(frame, TweenInfo.new(FADE_SECONDS), {
            BackgroundTransparency = if toBlack then 0 else 1,
        }):Play()
    end
end

local function arrive()
    local deadline = os.clock() + ARRIVE_SECONDS
    local entry, spot
    -- The field has to be here, and this screen has to have noticed it's on it.
    while os.clock() < deadline do
        entry, spot = tagged("WardenEntry"), tagged("WardenSpot")
        if entry ~= nil and spot ~= nil and inside then
            break
        end
        task.wait(0.05)
    end
    local character = Players.LocalPlayer.Character
    local place = folder
    if entry == nil or spot == nil or character == nil or place == nil then
        fade(false)
        return
    end
    SoundPlayer.play(Sfx.warden.door, entry.Position)
    -- A breath in the dark before anything can be seen.
    task.wait(0.8)
    WardenIntro.play(character, entry.CFrame, spot.CFrame, place, function()
        fade(false)
    end)
end

local function buildBlack()
    local gui = Instance.new("ScreenGui")
    gui.Name = "WardenFade"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    -- Over everything, the scene's bars too.
    gui.DisplayOrder = 30
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundColor3 = Color3.new(0, 0, 0)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.Parent = gui
    black = frame
end

function WardenArenaController.start(remotes: Folder)
    buildBlack()
    for _, instance in CollectionService:GetTagged("WardenScenery") do
        trackPiece(instance)
    end
    CollectionService:GetInstanceAddedSignal("WardenScenery"):Connect(trackPiece)
    CollectionService:GetInstanceRemovedSignal("WardenScenery"):Connect(function(instance: Instance)
        if instance:IsA("BasePart") then
            pieces[instance] = nil
        end
    end)
    local event = remotes:WaitForChild(Remotes.WardenVault) :: RemoteEvent
    event.OnClientEvent:Connect(function(kind: unknown)
        if kind == "Enter" or kind == "Leave" then
            fade(true)
        elseif kind == "Arrived" then
            arrive()
        elseif kind == "Left" then
            -- A moment for the valley's sky to be back.
            task.wait(0.4)
            fade(false)
        end
    end)
    RunService.Heartbeat:Connect(update)
end

return WardenArenaController
