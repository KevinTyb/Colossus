--!strict

--[[
    Area banners and cave atmosphere.

    Entering a named area shows its name for a few seconds. Going down into the
    Luminous Caverns dims the light, turns the haze a deep teal and makes sounds echo,
    so the descent feels like going deeper; coming back up restores the valley's light.
    All of this is local to this player's screen.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))

local UiScale = require(script.Parent.UiScale)

local CHECK_SECONDS = 0.4
local BANNER_SECONDS = 3.5
-- An area's banner doesn't repeat this soon, so walking along an edge doesn't flash it.
local BANNER_REPEAT_SECONDS = 30
local FADE = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CAVE_FADE = TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local WHITE = Color3.fromHex("#F4EBD8")
local TEAL = Color3.fromHex("#3EF2D0")
local INK = Color3.fromHex("#2B2A33")

-- The cave's light: dim, cool ambient and a thick teal haze.
local CAVE_LIGHTING = {
    Ambient = Color3.fromHex("#14303A"),
    OutdoorAmbient = Color3.fromHex("#1B3B44"),
    Brightness = 0.3,
    EnvironmentDiffuseScale = 0.15,
    EnvironmentSpecularScale = 0.3,
}
local CAVE_ATMOSPHERE = {
    Density = 0.5,
    Haze = 2.2,
    Color = Color3.fromHex("#1D5A57"),
    Decay = Color3.fromHex("#0A1C22"),
}

local AreaController = {}

local listeners: { (Areas.AreaId?) -> () } = {}

local title: TextLabel? = nil
local subtitle: TextLabel? = nil
local bannerGeneration = 0
local underground = false
local valleyLighting: { [string]: any }? = nil
local valleyAtmosphere: { [string]: any }? = nil
local valleyReverb = Enum.ReverbType.NoReverb

local function buildBanner()
    local gui = Instance.new("ScreenGui")
    gui.Name = "AreaBanner"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 5
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(gui)

    local function label(name: string, y: number, height: number, size: number, color: Color3): TextLabel
        local text = Instance.new("TextLabel")
        text.Name = name
        text.AnchorPoint = Vector2.new(0.5, 0)
        text.Position = UDim2.new(0.5, 0, 0.18, y)
        text.Size = UDim2.new(0.8, 0, 0, height)
        text.BackgroundTransparency = 1
        text.Font = Enum.Font.GothamBold
        text.TextSize = size
        text.TextColor3 = color
        text.TextTransparency = 1
        text.Text = ""
        local stroke = Instance.new("UIStroke")
        stroke.Color = INK
        stroke.Thickness = 2
        stroke.Transparency = 1
        stroke.Parent = text
        text.Parent = gui
        return text
    end
    title = label("Title", 0, 44, 36, WHITE)
    subtitle = label("Subtitle", 46, 24, 18, TEAL)
end

local function fadeLabel(text: TextLabel?, transparency: number)
    if text == nil then
        return
    end
    TweenService:Create(text, FADE, { TextTransparency = transparency }):Play()
    local stroke = text:FindFirstChildOfClass("UIStroke")
    if stroke ~= nil then
        TweenService:Create(stroke, FADE, { Transparency = transparency }):Play()
    end
end

local function showBanner(area: Areas.AreaDefinition)
    local titleLabel, subtitleLabel = title, subtitle
    if titleLabel == nil or subtitleLabel == nil then
        return
    end
    bannerGeneration += 1
    local generation = bannerGeneration
    titleLabel.Text = area.displayName
    subtitleLabel.Text = area.subtitle
    fadeLabel(titleLabel, 0)
    fadeLabel(subtitleLabel, 0)
    task.delay(BANNER_SECONDS, function()
        if generation == bannerGeneration then
            fadeLabel(titleLabel, 1)
            fadeLabel(subtitleLabel, 1)
        end
    end)
end

local function capture(instance: Instance, properties: { [string]: any }): { [string]: any }
    local saved: { [string]: any } = {}
    for key in properties do
        saved[key] = (instance :: any)[key]
    end
    return saved
end

local function setUnderground(below: boolean)
    if below == underground then
        return
    end
    underground = below
    local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
    if below then
        -- Remember the valley's light each time, in case it changed (a later day cycle).
        valleyLighting = capture(Lighting, CAVE_LIGHTING)
        valleyAtmosphere = if atmosphere ~= nil then capture(atmosphere, CAVE_ATMOSPHERE) else nil
        valleyReverb = SoundService.AmbientReverb
        TweenService:Create(Lighting, CAVE_FADE, CAVE_LIGHTING):Play()
        if atmosphere ~= nil then
            TweenService:Create(atmosphere, CAVE_FADE, CAVE_ATMOSPHERE):Play()
        end
        SoundService.AmbientReverb = Enum.ReverbType.Cave
    else
        if valleyLighting ~= nil then
            TweenService:Create(Lighting, CAVE_FADE, valleyLighting):Play()
        end
        if atmosphere ~= nil and valleyAtmosphere ~= nil then
            TweenService:Create(atmosphere, CAVE_FADE, valleyAtmosphere):Play()
        end
        SoundService.AmbientReverb = valleyReverb
    end
end

-- Calls back with the new area (nil between areas) whenever the player moves into another.
function AreaController.onChanged(callback: (Areas.AreaId?) -> ())
    table.insert(listeners, callback)
end

function AreaController.start()
    buildBanner()
    task.spawn(function()
        local current: Areas.AreaId? = nil
        local shownAt: { [string]: number } = {}
        -- The first check always reports, so music starts even out in the open valley.
        local announced = false
        while true do
            task.wait(CHECK_SECONDS)
            local character = Players.LocalPlayer.Character
            local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
            if root ~= nil and root:IsA("BasePart") then
                local position = root.Position
                local area = Areas.at(position.X, position.Y, position.Z)
                setUnderground(area ~= nil and area.id == "Caverns")
                local id: Areas.AreaId? = if area ~= nil then area.id else nil
                if id ~= current or not announced then
                    current = id
                    announced = true
                    for _, listener in listeners do
                        task.spawn(listener, id)
                    end
                    local last = if area ~= nil then shownAt[area.id] else nil
                    if area ~= nil and (last == nil or os.clock() - last > BANNER_REPEAT_SECONDS) then
                        shownAt[area.id] = os.clock()
                        showBanner(area)
                    end
                end
            end
        end
    end)
end

return AreaController
