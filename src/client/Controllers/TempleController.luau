--!strict

--[[
    Opens this player's own Temple of the Restorers doors by level (Shared/World/Temple):
    - "TempleDoor" leaves (with Hinge and Swing attributes) swing inwards at level 7.
    - "TempleVaultChains" fall away and the "TempleVaultDoor" sinks into the floor at
      level 8.
    - "UndercroftSideDoor" (the bronze door of the stair house down to the Gate Lion's
      Undercroft) sinks into the floor once they have the Control Blueprint.
    The first time it happens it animates; after that, and on joining, they are simply
    open. Other players keep their own doors, and the server never moves these parts.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Temple = require(Shared:WaitForChild("World"):WaitForChild("Temple"))

local StateController = require(script.Parent.StateController)

local SWING_DEGREES = 100
local DOOR_SECONDS = 3
local VAULT_DROP = 25
local SIDE_DOOR_DROP = 12

local TempleController = {}

local doorsOpen = false
local vaultOpen = false
local undercroftOpen = false
local seenState = false
local done: { [Instance]: boolean } = {}

local function setPassable(part: BasePart)
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
end

local function swing(instance: Instance, animate: boolean)
    if done[instance] or not instance:IsA("BasePart") then
        return
    end
    local hinge = instance:GetAttribute("Hinge")
    local sign = instance:GetAttribute("Swing")
    if typeof(hinge) ~= "Vector3" or type(sign) ~= "number" then
        return
    end
    done[instance] = true
    setPassable(instance)
    local pivot = CFrame.new(hinge)
    local goal = pivot * CFrame.Angles(0, math.rad(SWING_DEGREES * sign), 0) * pivot:Inverse() * instance.CFrame
    if not animate then
        instance.CFrame = goal
        return
    end
    -- CFrame tweens move in a straight line, so swing it by steps round the hinge.
    local start = instance.CFrame
    local value = Instance.new("NumberValue")
    value.Changed:Connect(function(t: number)
        local angle = math.rad(SWING_DEGREES * sign * t)
        instance.CFrame = pivot * CFrame.Angles(0, angle, 0) * pivot:Inverse() * start
    end)
    local tween = TweenService:Create(
        value,
        TweenInfo.new(DOOR_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
        { Value = 1 }
    )
    tween.Completed:Connect(function()
        value:Destroy()
    end)
    tween:Play()
end

local function sink(instance: Instance, animate: boolean, drop: number, fade: boolean)
    if done[instance] or not instance:IsA("BasePart") then
        return
    end
    done[instance] = true
    setPassable(instance)
    local goal: { [string]: any } = { CFrame = instance.CFrame - Vector3.new(0, drop, 0) }
    if fade then
        goal.Transparency = 1
    end
    if not animate then
        instance.CFrame = goal.CFrame
        instance.Transparency = 1
        return
    end
    TweenService:Create(instance, TweenInfo.new(if fade then 1.4 else 5, Enum.EasingStyle.Quad), goal):Play()
    if not fade then
        task.delay(5, function()
            instance.Transparency = 1
        end)
    end
end

local function openDoors(animate: boolean)
    for _, leaf in CollectionService:GetTagged("TempleDoor") do
        swing(leaf, animate)
    end
end

local function openVault(animate: boolean)
    for _, chain in CollectionService:GetTagged("TempleVaultChains") do
        sink(chain, animate, 6, true)
    end
    -- The door waits for its chains to fall, then grinds down into the floor.
    local delay = if animate then 1.2 else 0
    task.delay(delay, function()
        for _, door in CollectionService:GetTagged("TempleVaultDoor") do
            sink(door, animate, VAULT_DROP, false)
        end
    end)
end

function TempleController.start()
    StateController.subscribe(function(state: Remotes.StateSnapshot)
        if not doorsOpen and Temple.doorsOpen(state.xp) then
            doorsOpen = true
            openDoors(seenState)
        end
        if not vaultOpen and Temple.vaultOpen(state.xp) then
            vaultOpen = true
            openVault(seenState)
        end
        if not undercroftOpen and Temple.undercroftOpen(state.questItems, state.restoration) then
            undercroftOpen = true
            for _, door in CollectionService:GetTagged("UndercroftSideDoor") do
                sink(door, seenState, SIDE_DOOR_DROP, false)
            end
        end
        seenState = true
    end)
    CollectionService:GetInstanceAddedSignal("UndercroftSideDoor"):Connect(function(instance: Instance)
        if undercroftOpen then
            sink(instance, false, SIDE_DOOR_DROP, false)
        end
    end)
    -- With streaming on, the doors can arrive after the state does.
    CollectionService:GetInstanceAddedSignal("TempleDoor"):Connect(function(instance: Instance)
        if doorsOpen then
            swing(instance, false)
        end
    end)
    for _, tag in { "TempleVaultDoor", "TempleVaultChains" } do
        CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
            if vaultOpen then
                sink(instance, false, if tag == "TempleVaultDoor" then VAULT_DROP else 6, tag ~= "TempleVaultDoor")
            end
        end)
    end
end

return TempleController
