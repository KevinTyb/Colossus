--!strict

--[[
    The Guardian's daily gift on this player's screen (rules: Restoration/GuardianGift). While one
    waits, grains of light fall from his Core into the bowl at his feet, which can be seen from
    afar, and the bowl shines. Taking it plays GuardianGiftScene; the server gives what is in it
    (GuardianGiftService).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianGift = require(Shared:WaitForChild("Restoration"):WaitForChild("GuardianGift"))
local GuardianGifts = require(Shared:WaitForChild("Config"):WaitForChild("GuardianGifts"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Cinematic = require(script.Parent.Cinematic)
local ExpeditionDay = require(script.Parent.ExpeditionDay)
local GuardianGiftScene = require(script.Parent.GuardianGiftScene)
local HudFeed = require(script.Parent.HudFeed)
local StateController = require(script.Parent.StateController)

local LIGHT = Color3.fromHex("#7CF5DC")
-- How fast the grains fall (studs a second), and how many there are in one second.
local FALLS, GRAINS = 15, 5
-- What his Core is, in the art and without it.
local CORES = { "GD_Core_Heart", "VV_Guardian_Core_Dormant" }
-- The word on arriving waits this long, so it doesn't come in the middle of everything else.
local WORD_AFTER = 8

type Shine = { bowl: BasePart, glow: BasePart?, color: Color3, material: Enum.Material, extras: { Instance } }

local GuardianGiftController = {}

local remote: RemoteEvent? = nil
local shine: Shine? = nil
local isPlaying = false
-- The day this player was last told that a gift waits.
local toldDay = -1

local function findPlace(bowl: BasePart): GuardianGiftScene.Place?
    local hollow = bowl:GetAttribute("Hollow")
    if typeof(hollow) ~= "Vector3" then
        return nil
    end
    for _, system in CollectionService:GetTagged("ColossusComponent") do
        local guardian = if system:GetAttribute("ColossusId") == "Guardian" then system.Parent else nil
        if guardian == nil or not guardian:IsA("Model") then
            continue
        end
        for _, name in CORES do
            local core = guardian:FindFirstChild(name, true)
            if core ~= nil and core:IsA("BasePart") then
                local glow = bowl:FindFirstChild("Glow")
                return {
                    guardian = guardian,
                    -- (He looks along +Z: just in front of it.)
                    core = core.Position + Vector3.zAxis * (core.Size.Z / 2 + 1.2),
                    hollow = hollow,
                    glow = if glow ~= nil and glow:IsA("BasePart") then glow else nil,
                }
            end
        end
    end
    return nil
end

local function isWaiting(): boolean
    local state = StateController.get()
    return state ~= nil and GuardianGift.isWaiting(state.guardianGift, state.restoration, ExpeditionDay.today())
end

local function putOut()
    local old = shine
    shine = nil
    if old == nil then
        return
    end
    for _, extra in old.extras do
        extra:Destroy()
    end
    if old.glow ~= nil then
        old.glow.Material = old.material
        TweenService:Create(old.glow, TweenInfo.new(1), { Color = old.color }):Play()
    end
end

local function give()
    if remote ~= nil then
        remote:FireServer()
    end
end

local function takeIt(bowl: BasePart)
    local state, place = StateController.get(), findPlace(bowl)
    if state == nil or isPlaying or not isWaiting() then
        return
    end
    local gift = GuardianGift.next(state.guardianGift)
    if not GuardianGift.fits(gift, state.inventory, state.capacity) then
        HudFeed.say("Your storage is full. His gift waits", "Warning")
        return
    end
    isPlaying = true
    putOut()
    if place == nil or not GuardianGiftScene.play(place, gift, give) then
        give()
    end
    if gift.isSpecial then
        HudFeed.say("Ancient Alloy, once in every seven gifts", "Success")
    end
    -- (Until the server has answered it would still seem to wait.)
    task.wait(1)
    isPlaying = false
end

-- The grains fall straight down: from over the bowl, at the height of his Core.
local function fallingLight(place: GuardianGiftScene.Place): Instance
    local from = Vector3.new(place.hollow.X, place.core.Y, place.hollow.Z)
    local source = Instance.new("Part")
    source.Name = "GuardianLight"
    source.Size = Vector3.new(0.6, 0.2, 0.6)
    source.Anchored = true
    source.CanCollide, source.CanTouch, source.CanQuery = false, false, false
    source.Transparency = 1
    source.Position = from
    local grains = Instance.new("ParticleEmitter")
    grains.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    grains.Color = ColorSequence.new(LIGHT)
    grains.LightEmission = 1
    grains.LightInfluence = 0
    grains.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.06, 1.5),
        NumberSequenceKeypoint.new(1, 0.8),
    })
    grains.Lifetime = NumberRange.new((from.Y - place.hollow.Y) / FALLS)
    grains.Speed = NumberRange.new(FALLS)
    grains.EmissionDirection = Enum.NormalId.Bottom
    grains.SpreadAngle = Vector2.zero
    grains.Rate = GRAINS
    grains.Parent = source
    source.Parent = workspace
    return source
end

local function light(bowl: BasePart)
    local place = findPlace(bowl)
    if place == nil then
        return
    end
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Accept"
    prompt.ObjectText = "The Guardian's gift"
    prompt.MaxActivationDistance = GuardianGifts.Reach
    prompt.RequiresLineOfSight = false
    prompt.Triggered:Connect(function()
        takeIt(bowl)
    end)
    prompt.Parent = bowl
    local extras: { Instance } = { prompt, fallingLight(place) }
    local glow = place.glow
    if glow ~= nil then
        local lamp = Instance.new("PointLight")
        lamp.Color = LIGHT
        lamp.Range = 12
        lamp.Brightness = 1.6
        lamp.Shadows = false
        lamp.Parent = glow
        table.insert(extras, lamp)
    end
    shine = {
        bowl = bowl,
        glow = glow,
        color = if glow ~= nil then glow.Color else LIGHT,
        material = if glow ~= nil then glow.Material else Enum.Material.SmoothPlastic,
        extras = extras,
    }
    if glow ~= nil then
        glow.Material = Enum.Material.Neon
        TweenService:Create(glow, TweenInfo.new(1), { Color = LIGHT }):Play()
    end
end

local function update()
    local waits = isWaiting() and not isPlaying and not Cinematic.isPlaying()
    local now = shine
    if now ~= nil and (not waits or now.bowl.Parent == nil) then
        putOut()
    elseif now == nil and waits then
        for _, bowl in CollectionService:GetTagged("GuardianBowl") do
            if bowl:IsA("BasePart") and shine == nil then
                light(bowl)
            end
        end
    end
    local today = ExpeditionDay.today()
    if waits and toldDay ~= today then
        toldDay = today
        HudFeed.say("A light is falling from the Guardian's Core. He has something for you", "Info")
    end
end

function GuardianGiftController.start(remotes: Folder)
    remote = remotes:WaitForChild(Remotes.GuardianGift) :: RemoteEvent
    -- The bowl comes and goes with the distance, scenes begin and end, and the day can turn.
    task.spawn(function()
        task.wait(WORD_AFTER)
        while true do
            update()
            task.wait(0.5)
        end
    end)
end

return GuardianGiftController
