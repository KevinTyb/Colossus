--!strict

--[[
    Area banners and cave atmosphere.

    Entering a named area shows its name for a few seconds. Going down into the
    Luminous Caverns dims the light, turns the haze a deep teal and makes sounds echo,
    so the descent feels like going deeper; coming back up restores the valley's light.
    All of this is local to this player's screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dungeon = require(Shared:WaitForChild("Dungeon"):WaitForChild("Dungeon"))
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))

local Cinematic = require(script.Parent.Cinematic)
local Look = require(script.Parent.Look)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)
local WeatherController = require(script.Parent.WeatherController)

local CHECK_SECONDS = 0.4
local BANNER_SECONDS = 3.5
-- An area's banner doesn't repeat this soon, so walking along an edge doesn't flash it.
local BANNER_REPEAT_SECONDS = 30
local FADE_SECONDS = 0.7

local AreaController = {}

local listeners: { (Areas.AreaId?) -> () } = {}

local gui: ScreenGui? = nil
local bannerGeneration = 0
local underground = false
local valleyReverb = Enum.ReverbType.NoReverb

local function buildBanner()
    local screen = Instance.new("ScreenGui")
    screen.Name = "AreaBanner"
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.DisplayOrder = 5
    screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    UiScale.attach(screen)
    gui = screen
end

-- The area's name over a line of light, on a breath of smoke.
local function showBanner(area: Areas.AreaDefinition)
    local screen = gui
    if screen == nil then
        return
    end
    for _, child in screen:GetChildren() do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    bannerGeneration += 1
    local generation = bannerGeneration
    local state = StateController.get()
    local isAwake = state ~= nil and Restoration.isAwakened(state.restoration, "Guardian")
    local under = if isAwake then area.awakeSubtitle or area.subtitle else area.subtitle
    local banner = Look.banner(screen, { title = area.displayName, under = { under } }, 1)
    banner.AnchorPoint = Vector2.new(0.5, 0)
    banner.Position = UDim2.fromScale(0.5, 0.17)
    Look.fade(banner, 0, 0)
    Look.fade(banner, 1, FADE_SECONDS)
    task.delay(BANNER_SECONDS, function()
        if generation == bannerGeneration then
            Look.fade(banner, 0, FADE_SECONDS)
        end
    end)
end

local function setUnderground(below: boolean)
    if below == underground then
        return
    end
    underground = below
    -- The light and haze blend to the cave's (WeatherController); the echo changes here.
    WeatherController.setUnderground(below)
    if below then
        valleyReverb = SoundService.AmbientReverb
        SoundService.AmbientReverb = Enum.ReverbType.Cave
    else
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
                local inDungeon = Players.LocalPlayer:GetAttribute(Dungeon.Attribute) ~= nil
                setUnderground(
                    inDungeon or area ~= nil and (area.id == "Caverns" or area.id == "Vault" or area.id == "Undercroft")
                )
                local id: Areas.AreaId? = if area ~= nil then area.id else nil
                if id ~= current or not announced then
                    current = id
                    announced = true
                    for _, listener in listeners do
                        task.spawn(listener, id)
                    end
                    local last = if area ~= nil then shownAt[area.id] else nil
                    -- A scene playing on arrival (the Warden's intro) is its own welcome.
                    local quiet = Cinematic.isPlaying()
                    if area ~= nil and not quiet and (last == nil or os.clock() - last > BANNER_REPEAT_SECONDS) then
                        shownAt[area.id] = os.clock()
                        showBanner(area)
                    end
                end
            end
        end
    end)
end

return AreaController
