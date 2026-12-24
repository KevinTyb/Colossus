--!strict

--[[
    Draws each player's own restoration state on the shared Colossus geometry.

    The server never changes how components look, because restoration is personal.
    This controller reads the "Restored..." attributes the world builder put on each
    part and applies them locally for components this player has repaired. It also
    enables only the prompts that make sense for this player, and starts the
    awakening cinematic.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local QuestItems = require(Shared:WaitForChild("Config"):WaitForChild("QuestItems"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))
local Archive = require(Shared:WaitForChild("World"):WaitForChild("Archive"))

local AwakeningCinematic = require(script.Parent.AwakeningCinematic)
local DialogueController = require(script.Parent.DialogueController)
local GuardianAwakening = require(script.Parent.GuardianAwakening)
local RepairCinematic = require(script.Parent.RepairCinematic)
local StateController = require(script.Parent.StateController)

type StateSnapshot = Remotes.StateSnapshot

type Original = {
    color: Color3,
    material: Enum.Material,
    transparency: number,
}

local ColossusController = {}

local originals: { [BasePart]: Original } = {}
local originalPivots: { [Model]: CFrame } = {}
-- While a Colossus's cinematic plays, its awakened look waits for the cinematic to reveal it.
local cinematicPlaying: { [string]: boolean } = {}
-- A Colossus that wakes on its last repair: set when that repair arrives, until its
-- cinematic starts, so the awakened look can't show before the scene.
local awakeningDue: { [string]: boolean } = {}
-- Where each part that turns when awake (a raised head) stood while dormant.
local dormantFrames: { [BasePart]: CFrame } = {}
local markSeen: RemoteEvent? = nil
-- Whether this client last drew each component repaired, so a fresh repair (not one
-- loaded on joining) can play its scene. Colossi whose repairs have a scene:
local knownRestored: { [Instance]: boolean } = {}
local repairScenePlaying: { [Instance]: boolean } = {}
local REPAIR_SCENES: { [string]: boolean } = { Guardian = true }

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
    if repairScenePlaying[model] then
        return
    end
    local fresh = restored and knownRestored[model] == false and REPAIR_SCENES[colossusId] == true
    knownRestored[model] = restored
    if fresh and component.last == true and Colossi.get(colossusId).awakensOnLastRepair == true then
        -- The awakening plays instead of the repair scene.
        fresh = false
        if not cinematicPlaying[colossusId] then
            awakeningDue[colossusId] = true
            task.delay(5, function()
                awakeningDue[colossusId] = nil
            end)
        end
    end
    if fresh and model:IsA("Model") then
        repairScenePlaying[model] = true
        setPromptsEnabled(model, "RepairPrompt", false)
        local count = Restoration.restoredCount(state.restoration, colossusId)
        local total = #Colossi.get(colossusId).components
        task.spawn(RepairCinematic.play, model, `{component.displayName} repaired ({count}/{total})`, function()
            repairScenePlaying[model] = nil
            local latest = StateController.get()
            if latest ~= nil then
                applyComponent(model, latest)
            end
        end)
        return
    end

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
    local available = Restoration.offersQuestItem(state.restoration, state.questItems, questItemId)
        and (part:GetAttribute("NeedsArchiveStudy") ~= true or Archive.isStudyOpen(state.flags))
    part.Transparency = if available then rememberOriginal(part).transparency else 1
    part.CanCollide = available
    setPromptsEnabled(part, "PickupPrompt", available)
end

--[[
    The awakened look, from the attributes the world builder set: AwakenedColor (lit
    Neon), AwakenedHidden (gone) and AwakenedTurnX with AwakenedPivot (turned about
    the X axis at that point, such as a lifted head). `awake` false puts the dormant
    look back, for a replay that starts from sleep.
]]
local function setAwakenedLook(colossusRoot: Model, awake: boolean, animate: boolean?)
    for _, descendant in colossusRoot:GetDescendants() do
        if not descendant:IsA("BasePart") then
            continue
        end
        local color = descendant:GetAttribute("AwakenedColor")
        local hidden = descendant:GetAttribute("AwakenedHidden") == true
        local turn = descendant:GetAttribute("AwakenedTurnX")
        local pivot = descendant:GetAttribute("AwakenedPivot")
        if typeof(color) == "Color3" or hidden then
            local original = rememberOriginal(descendant)
            if not awake then
                descendant.Color = original.color
                descendant.Material = original.material
                descendant.Transparency = original.transparency
            elseif typeof(color) == "Color3" then
                if animate then
                    TweenService:Create(descendant, TweenInfo.new(1.2), { Color = color }):Play()
                else
                    descendant.Color = color
                end
                descendant.Material = Enum.Material.Neon
            end
            if awake and hidden then
                descendant.Transparency = 1
            end
        end
        if type(turn) == "number" and typeof(pivot) == "Vector3" then
            local existing: CFrame? = dormantFrames[descendant]
            local dormant: CFrame = if existing ~= nil then existing else descendant.CFrame
            dormantFrames[descendant] = dormant
            local hinge = CFrame.new(pivot)
            descendant.CFrame = if awake
                then hinge * CFrame.Angles(math.rad(turn), 0, 0) * hinge:Inverse() * dormant
                else dormant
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
    if colossusId == "Guardian" then
        GuardianAwakening.applyWorld(awake and not cinematicPlaying[colossusId] and not awakeningDue[colossusId])
    end
    if not awake or cinematicPlaying[colossusId] or awakeningDue[colossusId] then
        return
    end
    setAwakenedLook(colossusRoot, true, animate)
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

-- Plays the awakening cinematic, then shows the awakened Colossus.
local function playAwakening(colossusId: string, replay: boolean?)
    if not Colossi.isColossusId(colossusId) then
        return
    end
    local id: Colossi.ColossusId = colossusId :: Colossi.ColossusId
    local awardTier = Colossi.get(id).awakeningGauntletTier
    for _, root in colossusRoots() do
        if root:GetAttribute("ColossusId") == id and not cinematicPlaying[id] then
            cinematicPlaying[id] = true
            awakeningDue[id] = nil
            if replay then
                -- Back to sleep for the length of the scene (the real model is hidden
                -- while it plays, and the copy starts from this look).
                setAwakenedLook(root, false)
            end
            if id == "Guardian" then
                GuardianAwakening.play(root, { replay = replay })
            else
                AwakeningCinematic.play(root, {
                    -- The awakening's reward bursts out as XP orbs (from the server), so
                    -- nothing extra blooms here.
                    onBloom = function() end,
                    awardTier = awardTier,
                })
            end
            cinematicPlaying[id] = nil
            local state = StateController.get()
            if state ~= nil then
                applyAwakened(root, state, false)
            end
            if id == "Groundskeeper" and not replay and markSeen ~= nil then
                markSeen:FireServer("SeenGroundskeeperAwakening")
            end
            if id == "Groundskeeper" and not replay then
                -- He wakes confused, and speaks to you (Config/Dialogue).
                DialogueController.talk("Groundskeeper", true)
            end
        end
    end
end

-- Plays a Colossus's awakening again (the Restorer's Lodge), if this player woke it.
function ColossusController.replay(colossusId: Colossi.ColossusId)
    local state = StateController.get()
    if state == nil or not Restoration.isAwakened(state.restoration, colossusId) then
        return
    end
    task.spawn(playAwakening, colossusId, true)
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

    markSeen = remotes:WaitForChild(Remotes.MarkSeen) :: RemoteEvent
    local awakened = remotes:WaitForChild(Remotes.Awakened) :: RemoteEvent
    awakened.OnClientEvent:Connect(function(colossusId: any)
        if type(colossusId) == "string" then
            task.spawn(playAwakening, colossusId)
        end
    end)
end

return ColossusController
