--!strict

--[[
    Moment 2, the first awakening: a short personal cinematic (GDD v2 quality bar).
    The core lights, the body rises, flowers spread, and the Restorer's Blade is awarded on screen.

    It plays on a non-collidable clone that only this player sees, while the real
    Colossus is hidden for them (Technical rules: "awakening cinematics"). Shared
    collision never moves, so nobody else is affected. Skipping jumps to the end;
    rewards were already granted by the server, so replaying or skipping changes nothing.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Gauntlets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Gauntlets"))

local Cinematic = require(script.Parent.Cinematic)
local Look = require(script.Parent.Look)
local UiScale = require(script.Parent.UiScale)

local CORE_TEAL = Color3.fromHex("#3EF2D0")

local RISE_STUDS = 4
local ORBIT_DISTANCE = 44
local ORBIT_HEIGHT = 15
local ORBIT_SWEEP = math.rad(50)
local ORBIT_SECONDS = 14

export type Options = {
    -- Called once, when the flowers should spread (also when the player skips).
    onBloom: () -> (),
    -- The gauntlet tier to award on screen, if any.
    awardTier: number?,
}

local AwakeningCinematic = {}

-- A clone with no tags, prompts or collision, so no other system treats it as the real thing.
local function cinematicClone(root: Model): Model
    local clone = root:Clone()
    clone.Name = `{root.Name}_Cinematic`
    for _, tag in CollectionService:GetTags(clone) do
        CollectionService:RemoveTag(clone, tag)
    end
    for _, descendant in clone:GetDescendants() do
        for _, tag in CollectionService:GetTags(descendant) do
            CollectionService:RemoveTag(descendant, tag)
        end
        if descendant:IsA("ProximityPrompt") or descendant:IsA("BillboardGui") then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = false
            descendant.CanQuery = false
            descendant.CanTouch = false
        end
    end
    return clone
end

local function setHidden(root: Model, hidden: boolean)
    for _, descendant in root:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.LocalTransparencyModifier = if hidden then 1 else 0
        end
    end
end

local function lightCore(clone: Model)
    for _, descendant in clone:GetDescendants() do
        if descendant:IsA("BasePart") then
            local awakened = descendant:GetAttribute("AwakenedColor")
            if descendant:GetAttribute("CoreGlow") == true or typeof(awakened) == "Color3" then
                local color = if typeof(awakened) == "Color3" then awakened else CORE_TEAL
                descendant.Material = Enum.Material.Neon
                TweenService:Create(descendant, TweenInfo.new(1.2), { Color = color, Transparency = 0 }):Play()
            end
        elseif descendant:IsA("PointLight") then
            descendant.Enabled = true
            descendant.Brightness = 0
            local flare = TweenService:Create(descendant, TweenInfo.new(0.8), { Brightness = 8, Range = 28 })
            flare:Play()
            flare.Completed:Connect(function()
                TweenService:Create(descendant, TweenInfo.new(1), { Brightness = 3 }):Play()
            end)
        end
    end
end

local function moveVertically(clone: Model, base: CFrame, studs: number, seconds: number, style: Enum.EasingStyle)
    local height = Instance.new("NumberValue")
    height.Value = clone:GetPivot().Position.Y - base.Position.Y
    height.Changed:Connect(function(value: number)
        clone:PivotTo(base + Vector3.new(0, value, 0))
    end)
    local tween = TweenService:Create(height, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), {
        Value = studs,
    })
    tween.Completed:Connect(function()
        height:Destroy()
    end)
    tween:Play()
end

-- What a scene gives you, said large. (Shared with GuardianAwakening.)
function AwakeningCinematic.award(gui: ScreenGui, words: Look.BannerWords)
    local banner = Look.banner(gui, words, UiScale.now() * 1.1, "GemOn")
    banner.AnchorPoint = Vector2.new(0.5, 0.5)
    banner.Position = UDim2.fromScale(0.5, 0.45)
    Look.fade(banner, 0, 0)
    Look.fade(banner, 1, 0.8)
end

-- For other awakening scenes (GuardianAwakening): the same untagged, non-colliding copy,
-- and hiding the real model for this player while it plays.
AwakeningCinematic.cloneFor = cinematicClone
AwakeningCinematic.setHidden = setHidden

-- Plays the cinematic for this Colossus and returns once it has finished or been skipped.
function AwakeningCinematic.play(root: Model, options: Options)
    local bloomed = false
    local function bloom()
        if not bloomed then
            bloomed = true
            options.onBloom()
        end
    end

    local shot = Cinematic.begin()
    if shot == nil then
        bloom()
        return
    end

    local home = shot.camera.CFrame
    local clone = cinematicClone(root)
    clone.Parent = workspace
    setHidden(root, true)

    local base = clone:GetPivot()
    local centre = base.Position + Vector3.new(0, 10, 0)
    -- The Groundskeeper faces its own +Z.
    local front = base:VectorToWorldSpace(Vector3.new(0, 0, 1))
    local function orbit(elapsed: number): CFrame
        local angle = -ORBIT_SWEEP / 2 + ORBIT_SWEEP * math.min(elapsed / ORBIT_SECONDS, 1)
        local direction = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(front)
        return CFrame.lookAt(centre + direction * ORBIT_DISTANCE + Vector3.new(0, ORBIT_HEIGHT, 0), centre)
    end

    local ok = true
    shot:tween(orbit(0), 1.2)
    ok = shot:wait(1.2)
    if ok then
        shot:follow(orbit)
        shot:caption("A thousand years of silence...")
        ok = shot:wait(2.2)
    end
    if ok then
        shot:caption("...and the core flickers to life.")
        lightCore(clone)
        ok = shot:wait(2)
    end
    if ok then
        shot:caption("Roots tear. Old stone remembers how to move.")
        moveVertically(clone, base, RISE_STUDS, 1.6, Enum.EasingStyle.Back)
        ok = shot:wait(2.3)
    end
    if ok then
        moveVertically(clone, base, 0, 0.8, Enum.EasingStyle.Bounce)
        ok = shot:wait(0.8)
    end
    if ok then
        shot:caption("The Groundskeeper wakes, and his garden wakes with him.")
        bloom()
        ok = shot:wait(2.8)
    end
    local awardTier = options.awardTier
    if ok and awardTier ~= nil then
        shot:caption(nil)
        local gauntlet = Gauntlets.get(awardTier)
        AwakeningCinematic.award(shot.gui, {
            over = "Relic granted",
            title = gauntlet.displayName,
            under = { `Hits {gauntlet.damage}  ·  Mining power {gauntlet.miningPower}x` },
        })
        ok = shot:wait(2.8)
    end
    if ok then
        shot:caption(nil)
        shot:tween(home, 1)
        shot:wait(1)
    end

    bloom()
    shot:finish()
    clone:Destroy()
    setHidden(root, false)
end

return AwakeningCinematic
