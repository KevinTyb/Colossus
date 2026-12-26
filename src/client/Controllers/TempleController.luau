--!strict

--[[
    Opens this player's own Temple of the Restorers doors by level (Shared/World/Temple):
    - "TempleDoor" leaves (with Hinge and Swing attributes) swing inwards at level 7.
    - "TempleVaultChains" fall away and the "TempleVaultDoor" (the chained door to the
      spiral stair up to the Warden's Vault) sinks into the floor at level 8.
    The first time it happens it animates; after that, and on joining, they are simply
    open. Other players keep their own doors, and the server never moves these parts: so
    each time one of them comes back into sight from far away (from the Camp, or the
    Warden's field) it is shut again, and is opened again here.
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

local TempleController = {}

local doorsOpen = false
local vaultOpen = false
local seenState = false
-- Where each of them was made, shut.
local shut: { [BasePart]: CFrame } = {}

local function setPassable(part: BasePart)
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
end

local function shutAt(part: BasePart): CFrame
    local at = shut[part] or part.CFrame
    shut[part] = at
    return at
end

local function swing(instance: Instance, animate: boolean)
    if not instance:IsA("BasePart") then
        return
    end
    local hinge = instance:GetAttribute("Hinge")
    local sign = instance:GetAttribute("Swing")
    if typeof(hinge) ~= "Vector3" or type(sign) ~= "number" then
        return
    end
    setPassable(instance)
    local pivot = CFrame.new(hinge)
    local start = shutAt(instance)
    local goal = pivot * CFrame.Angles(0, math.rad(SWING_DEGREES * sign), 0) * pivot:Inverse() * start
    if not animate then
        instance.CFrame = goal
        return
    end
    -- CFrame tweens move in a straight line, so swing it by steps round the hinge.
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
    if not instance:IsA("BasePart") then
        return
    end
    setPassable(instance)
    local goal: { [string]: any } = { CFrame = shutAt(instance) - Vector3.new(0, drop, 0) }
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

-- How far a sealed door sinks: its Drop attribute, else far enough for the old Vault door.
local function dropOf(instance: Instance): number
    local drop = instance:GetAttribute("Drop")
    return if type(drop) == "number" then drop else VAULT_DROP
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
            sink(door, animate, dropOf(door), false)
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
        seenState = true
    end)
    -- With streaming on, the doors can arrive after the state does, and more than once.
    CollectionService:GetInstanceAddedSignal("TempleDoor"):Connect(function(instance: Instance)
        if doorsOpen then
            swing(instance, false)
        end
    end)
    for _, tag in { "TempleVaultDoor", "TempleVaultChains" } do
        CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
            if vaultOpen then
                sink(
                    instance,
                    false,
                    if tag == "TempleVaultDoor" then dropOf(instance) else 6,
                    tag ~= "TempleVaultDoor"
                )
            end
        end)
    end
end

return TempleController
