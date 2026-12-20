--!strict

--[[
    Draws this player's own Sealed Archive (Shared/World/Archive):
    - "ArchiveNode" parts light teal once powered, and their prompt goes away.
    - "ArchiveStudyDoor" parts slide down into the floor once all three nodes are
      powered (the first time; on rejoining they are simply gone).
    - "VaultSeal" parts shatter once this player broke the seal.
    Other players see their own state, and the server never moves these parts.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Archive = require(Shared:WaitForChild("World"):WaitForChild("Archive"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local StateController = require(script.Parent.StateController)

local TEAL = Color3.fromHex("#3EF2D0")

local ArchiveController = {}

local studyOpen = false
local sealBroken = false
local seenState = false
local nodeLooks: { [BasePart]: { color: Color3, material: Enum.Material } } = {}

local function setNode(part: BasePart, powered: boolean)
    local original = nodeLooks[part]
    if original == nil then
        original = { color = part.Color, material = part.Material }
        nodeLooks[part] = original
    end
    part.Color = if powered then TEAL else original.color
    part.Material = if powered then Enum.Material.Neon else original.material
    for _, child in part:GetDescendants() do
        if child:IsA("Light") then
            child.Enabled = powered
        elseif child:IsA("ProximityPrompt") then
            child.Enabled = not powered
        end
    end
end

local function applyNodes(state: Remotes.StateSnapshot)
    for _, part in CollectionService:GetTagged("ArchiveNode") do
        local node = part:GetAttribute("NodeId")
        if part:IsA("BasePart") and Archive.isNodeId(node) then
            setNode(part, Archive.isPowered(state.flags, node :: Archive.NodeId))
        end
    end
end

-- Hides a part for this player; animated, it slides `drop` studs down (a door) or
-- tumbles and fades (seal shards) first.
local function hide(instance: Instance, animate: boolean, drop: number, tumble: boolean)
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
    local goal = instance.CFrame * CFrame.new(0, -drop, 0)
    if tumble then
        goal = goal * CFrame.Angles(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
    end
    TweenService:Create(
        instance,
        TweenInfo.new(if tumble then 0.9 else 2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { CFrame = goal, Transparency = 1 }
    ):Play()
end

local function hideTag(tag: string, animate: boolean, drop: number, tumble: boolean)
    for _, instance in CollectionService:GetTagged(tag) do
        hide(instance, animate, drop, tumble)
    end
end

function ArchiveController.start()
    StateController.subscribe(function(state: Remotes.StateSnapshot)
        applyNodes(state)
        if Archive.isStudyOpen(state.flags) and not studyOpen then
            studyOpen = true
            hideTag("ArchiveStudyDoor", seenState, 12, false)
        end
        if state.flags[Archive.SealFlag] == true and not sealBroken then
            sealBroken = true
            hideTag("VaultSeal", seenState, 6, true)
        end
        seenState = true
    end)
    -- With streaming on, parts can arrive after the state does.
    local function reapply()
        local state = StateController.get()
        if state ~= nil then
            applyNodes(state)
        end
    end
    CollectionService:GetInstanceAddedSignal("ArchiveNode"):Connect(reapply)
    CollectionService:GetInstanceAddedSignal("ArchiveStudyDoor"):Connect(function(instance: Instance)
        if studyOpen then
            hide(instance, false, 0, false)
        end
    end)
    CollectionService:GetInstanceAddedSignal("VaultSeal"):Connect(function(instance: Instance)
        if sealBroken then
            hide(instance, false, 0, false)
        end
    end)
end

return ArchiveController
