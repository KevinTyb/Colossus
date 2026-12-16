--!strict

--[[
    Draws each player's own restoration state on the shared Colossus geometry.

    The server never changes how components look, because restoration is personal.
    This controller reads the "Restored..." attributes the world builder put on each
    part and applies them locally for components this player has repaired. It also
    enables only the prompts that make sense for this player, and plays the
    placeholder awakening.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local QuestItems = require(Shared:WaitForChild("Config"):WaitForChild("QuestItems"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))

local StateController = require(script.Parent.StateController)

type StateSnapshot = Remotes.StateSnapshot

type Original = {
    color: Color3,
    material: Enum.Material,
    transparency: number,
}

local FLOWER_COLOURS = { Color3.fromHex("#F4A3B8"), Color3.fromHex("#FFD36B"), Color3.fromHex("#8CCB5E") }
local FLOWER_RING_RADIUS = 20

local ColossusController = {}

local originals: { [BasePart]: Original } = {}
local originalPivots: { [Model]: CFrame } = {}
local flowerFolders: { [string]: Folder } = {}

local function rememberOriginal(part: BasePart): Original
    local existing: Original? = originals[part]
    if existing ~= nil then
        return existing
    end
    local created: Original = { color = part.Color, material = part.Material, transparency = part.Transparency }
    originals[part] = created
    return created
end

local function setPartRestored(part: BasePart, restored: boolean)
    local original = rememberOriginal(part)
    if restored then
        local color = part:GetAttribute("RestoredColor")
        local material = part:GetAttribute("RestoredMaterial")
        local transparency = part:GetAttribute("RestoredTransparency")
        part.Color = if typeof(color) == "Color3" then color else original.color
        part.Material = if type(material) == "string"
            then (Enum.Material :: any)[material] or original.material
            else original.material
        part.Transparency = if type(transparency) == "number" then transparency else original.transparency
    else
        part.Color = original.color
        part.Material = original.material
        part.Transparency = original.transparency
    end
    if part:GetAttribute("LightWhenRestored") == true then
        for _, child in part:GetChildren() do
            if child:IsA("Light") then
                child.Enabled = restored
            end
        end
    end
end

local function setModelRotated(model: Model, restored: boolean)
    local degrees = model:GetAttribute("RestoredRotationX")
    if type(degrees) ~= "number" then
        return
    end
    local existing: CFrame? = originalPivots[model]
    local original: CFrame = if existing ~= nil then existing else model:GetPivot()
    originalPivots[model] = original
    local target = if restored then original * CFrame.Angles(math.rad(degrees), 0, 0) else original
    model:PivotTo(target)
end

local function setPromptsEnabled(root: Instance, name: string, enabled: boolean)
    for _, descendant in root:GetDescendants() do
        if descendant:IsA("ProximityPrompt") and descendant.Name == name then
            descendant.Enabled = enabled
        end
    end
end

local function readColossusId(instance: Instance): Colossi.ColossusId?
    local value = instance:GetAttribute("ColossusId")
    if Colossi.isColossusId(value) then
        return value :: Colossi.ColossusId
    end
    return nil
end

local function applyComponent(model: Instance, state: StateSnapshot)
    local colossusId: Colossi.ColossusId? = readColossusId(model)
    local componentId = model:GetAttribute("ComponentId")
    if colossusId == nil or type(componentId) ~= "string" then
        return
    end
    local component = Colossi.findComponent(colossusId, componentId)
    if component == nil then
        return
    end
    local restored = Restoration.isRestored(state.restoration, colossusId, component.id)
    local awake = Restoration.isAwakened(state.restoration, colossusId)

    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") and descendant:GetAttribute("RestoredColor") ~= nil then
            setPartRestored(descendant, restored)
        elseif descendant:IsA("Model") then
            setModelRotated(descendant, restored)
        end
    end
    setPromptsEnabled(model, "RepairPrompt", not restored and not awake)
end

local function applyPickup(part: Instance, state: StateSnapshot)
    if not part:IsA("BasePart") then
        return
    end
    local value = part:GetAttribute("QuestItemId")
    if not QuestItems.isQuestItemId(value) then
        return
    end
    local questItemId: QuestItems.QuestItemId = value :: QuestItems.QuestItemId
    local available = state.questItems[questItemId] ~= true
        and Restoration.needsQuestItem(state.restoration, questItemId)
    part.Transparency = if available then rememberOriginal(part).transparency else 1
    part.CanCollide = available
    setPromptsEnabled(part, "PickupPrompt", available)
end

local function flowerRing(colossusRoot: Model, colossusId: string, animate: boolean)
    local existing: Folder? = flowerFolders[colossusId]
    if existing ~= nil then
        return
    end
    local folder = Instance.new("Folder")
    folder.Name = `{colossusId}_Flowers`
    folder.Parent = workspace
    flowerFolders[colossusId] = folder

    local centre = colossusRoot:GetPivot().Position
    local count = 36
    for i = 1, count do
        local angle = (i / count) * math.pi * 2
        local radius = FLOWER_RING_RADIUS + (i % 3) * 2
        local position = Vector3.new(centre.X + math.cos(angle) * radius, 0.8, centre.Z + math.sin(angle) * radius)
        local flower = Instance.new("Part")
        flower.Name = "VV_Prop_Flower_S"
        flower.Shape = Enum.PartType.Ball
        flower.Anchored = true
        flower.CanCollide = false
        flower.CanQuery = false
        flower.Material = Enum.Material.SmoothPlastic
        flower.Color = FLOWER_COLOURS[(i % #FLOWER_COLOURS) + 1]
        flower.Position = position
        local finalSize = Vector3.new(1.6, 1.6, 1.6)
        flower.Size = if animate then Vector3.new(0.1, 0.1, 0.1) else finalSize
        flower.Parent = folder
        if animate then
            TweenService:Create(
                flower,
                TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, i * 0.04),
                { Size = finalSize }
            ):Play()
        end
    end
end

local function applyAwakened(colossusRoot: Instance, state: StateSnapshot, animate: boolean)
    if not colossusRoot:IsA("Model") then
        return
    end
    local colossusId: Colossi.ColossusId? = readColossusId(colossusRoot)
    if colossusId == nil then
        return
    end
    local awake = Restoration.isAwakened(state.restoration, colossusId)
    local ready = Restoration.canAwaken(state.restoration, colossusId)
    setPromptsEnabled(colossusRoot, "AwakenPrompt", ready)
    if not awake then
        return
    end
    for _, descendant in colossusRoot:GetDescendants() do
        if descendant:IsA("BasePart") then
            local color = descendant:GetAttribute("AwakenedColor")
            if typeof(color) == "Color3" then
                rememberOriginal(descendant)
                if animate then
                    TweenService:Create(descendant, TweenInfo.new(1.2), { Color = color }):Play()
                else
                    descendant.Color = color
                end
                descendant.Material = Enum.Material.Neon
            end
        end
    end
    flowerRing(colossusRoot, colossusId, animate)
end

local function colossusRoots(): { Model }
    local roots: { Model } = {}
    local seen: { [Model]: boolean } = {}
    for _, component in CollectionService:GetTagged("ColossusComponent") do
        local root = component.Parent
        if root ~= nil and root:IsA("Model") and not seen[root] then
            seen[root] = true
            table.insert(roots, root)
        end
    end
    return roots
end

local function applyAll(state: StateSnapshot)
    for _, model in CollectionService:GetTagged("ColossusComponent") do
        applyComponent(model, state)
    end
    for _, part in CollectionService:GetTagged("QuestItemPickup") do
        applyPickup(part, state)
    end
    for _, root in colossusRoots() do
        applyAwakened(root, state, false)
    end
end

-- A teal pulse that grows from the core, then fades. Placeholder for the M2 cinematic.
local function playAwakening(colossusId: string)
    local state = StateController.get()
    for _, root in colossusRoots() do
        if root:GetAttribute("ColossusId") == colossusId then
            local centre = root:GetPivot().Position + Vector3.new(0, 10, 0)
            local pulse = Instance.new("Part")
            pulse.Name = "AwakeningPulse"
            pulse.Shape = Enum.PartType.Ball
            pulse.Anchored = true
            pulse.CanCollide = false
            pulse.CanQuery = false
            pulse.Material = Enum.Material.Neon
            pulse.Color = Color3.fromHex("#3EF2D0")
            pulse.Transparency = 0.2
            pulse.Size = Vector3.new(2, 2, 2)
            pulse.Position = centre
            pulse.Parent = workspace
            local grow = TweenService:Create(
                pulse,
                TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { Size = Vector3.new(70, 70, 70), Transparency = 1 }
            )
            grow:Play()
            grow.Completed:Connect(function()
                pulse:Destroy()
            end)
            if state ~= nil then
                applyAwakened(root, state, true)
            end
        end
    end
end

function ColossusController.start(remotes: Folder)
    StateController.subscribe(applyAll)

    -- With streaming on, parts and prompts can arrive after the state does.
    local function reapply()
        local state = StateController.get()
        if state ~= nil then
            applyAll(state)
        end
    end
    for _, tag in { "ColossusComponent", "QuestItemPickup", "ColossusAwaken" } do
        CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
            reapply()
            instance.DescendantAdded:Connect(function(descendant: Instance)
                if descendant:IsA("ProximityPrompt") then
                    reapply()
                end
            end)
        end)
        for _, instance in CollectionService:GetTagged(tag) do
            instance.DescendantAdded:Connect(function(descendant: Instance)
                if descendant:IsA("ProximityPrompt") then
                    reapply()
                end
            end)
        end
    end

    local awakened = remotes:WaitForChild(Remotes.Awakened) :: RemoteEvent
    awakened.OnClientEvent:Connect(function(colossusId: any)
        if type(colossusId) == "string" then
            -- Wait for the matching state update so the reveal uses the awakened state.
            task.delay(0.1, playAwakening, colossusId)
        end
    end)
end

return ColossusController
