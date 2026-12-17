--!strict

--[[
    Hides the rubble in the Quarry shaft for this player once they have cleared it
    (the ShaftCleared flag). The first time, the rubble drops into the shaft and fades;
    after that, and on rejoining, it is simply gone. Other players still see their own.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shaft = require(Shared:WaitForChild("World"):WaitForChild("Shaft"))

local StateController = require(script.Parent.StateController)

local ShaftController = {}

local cleared = false
-- Whether the first state has arrived: rubble cleared before this session just vanishes.
local seenState = false

local function hide(instance: Instance, animate: boolean)
    if not instance:IsA("BasePart") then
        return
    end
    instance.CanCollide = false
    instance.CanQuery = false
    instance.CanTouch = false
    for _, child in instance:GetChildren() do
        if child:IsA("Light") then
            child.Enabled = false
        end
    end
    if not animate then
        instance.Transparency = 1
        return
    end
    local drop = TweenService:Create(
        instance,
        TweenInfo.new(math.random() * 0.4 + 1, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { CFrame = instance.CFrame * CFrame.new(0, -12, 0), Transparency = 1 }
    )
    drop:Play()
end

local function hideAll(animate: boolean)
    for _, piece in CollectionService:GetTagged("ShaftRubble") do
        hide(piece, animate)
    end
end

function ShaftController.start()
    StateController.subscribe(function(state)
        local nowCleared = state.flags[Shaft.Flag] == true
        if nowCleared and not cleared then
            cleared = true
            hideAll(seenState)
        end
        seenState = true
    end)
    -- With streaming on, rubble can arrive after the state does.
    CollectionService:GetInstanceAddedSignal("ShaftRubble"):Connect(function(instance: Instance)
        if cleared then
            hide(instance, false)
        end
    end)
end

return ShaftController
