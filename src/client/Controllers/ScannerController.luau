--!strict

--[[
    The gauntlet's scanner: press Q (keyboard), Y (gamepad) or the Scan button (touch).

    A scan sends a pulse out from the player, highlights nearby deposits, Colossus
    components, quest items, landmarks (the Caverns shaft) and discoveries, and
    shows info cards for the closest ones. The server reveals hidden deposits in
    range; this controller hides deposits this player hasn't revealed yet, the same
    way ColossusController draws personal restoration.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Colossi = require(Config:WaitForChild("Colossi"))
local Discoveries = require(Config:WaitForChild("Discoveries"))
local Expeditions = require(Config:WaitForChild("Expeditions"))
local Gauntlets = require(Config:WaitForChild("Gauntlets"))
local Items = require(Config:WaitForChild("Items"))
local Journal = require(Shared:WaitForChild("Discoveries"):WaitForChild("Journal"))
local PlayerFlags = require(Config:WaitForChild("PlayerFlags"))
local QuestItems = require(Config:WaitForChild("QuestItems"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ResourceNodes = require(Config:WaitForChild("ResourceNodes"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))
local ScannerConfig = require(Config:WaitForChild("ScannerConfig"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local Look = require(script.Parent.Look)
local Screens = require(script.Parent.Screens)
local StateController = require(script.Parent.StateController)
local TouchButtons = require(script.Parent.TouchButtons)
local UiScale = require(script.Parent.UiScale)

type StateSnapshot = Remotes.StateSnapshot
type Kind = "Resource" | "Component" | "QuestItem" | "Landmark" | "Discovery"
-- `part` is measured from; `adornee` is what gets highlighted (a whole component model).
type Found = { part: BasePart, adornee: Instance, kind: Kind, distance: number, title: string, detail: string }

local ACTION = "Scan"
local TEAL = Color3.fromHex("#3EF2D0")
local BRASS = Color3.fromHex("#E8C27A")
local WHITE = Color3.fromHex("#F4EBD8")
local GOLD = Color3.fromHex("#FFD86B")
local KIND_COLOURS: { [Kind]: Color3 } = {
    Resource = TEAL,
    Component = BRASS,
    QuestItem = WHITE,
    Landmark = TEAL,
    Discovery = GOLD,
}

local ScannerController = {}

local scanRemote: RemoteEvent? = nil
local lastScan = -math.huge
local activeHighlights: { Highlight } = {}
local hiddenOriginals: { [BasePart]: number } = {}
local cards: Frame? = nil
local scanGeneration = 0

local function rootPart(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root ~= nil and root:IsA("BasePart") then
        return root
    end
    return nil
end

-- Deposits that only appear from a level (advanced veins), by node type.
local function levelGate(part: Instance): number
    local typeName = part:GetAttribute("NodeType")
    if ResourceNodes.isNodeTypeId(typeName) then
        return ResourceNodes.get(typeName :: ResourceNodes.NodeTypeId).revealLevel
    end
    return 1
end

local function isRevealed(part: Instance, state: StateSnapshot): boolean
    if Progression.levelForXp(state.xp) < levelGate(part) then
        return false
    end
    local flag = part:GetAttribute("RevealFlag")
    if not PlayerFlags.isFlagId(flag) then
        return true
    end
    return state.flags[flag :: PlayerFlags.FlagId] == true
end

-- Hides deposits this player hasn't revealed, and shows them once revealed.
local function applyHidden(state: StateSnapshot)
    for _, node in CollectionService:GetTagged("ResourceNode") do
        if node:IsA("BasePart") and (node:GetAttribute("RevealFlag") ~= nil or levelGate(node) > 1) then
            local revealed = isRevealed(node, state)
            local original = hiddenOriginals[node]
            if original == nil then
                original = node.Transparency
                hiddenOriginals[node] = original
            end
            node.Transparency = if revealed then original else 1
            node.CanCollide = revealed
            for _, child in node:GetChildren() do
                if child:IsA("ProximityPrompt") or child:IsA("Light") then
                    child.Enabled = revealed
                elseif child:IsA("BasePart") then
                    -- Pieces of the node's art (such as a crystal's glow) hide with it.
                    local childOriginal = hiddenOriginals[child]
                    if childOriginal == nil then
                        childOriginal = child.Transparency
                        hiddenOriginals[child] = childOriginal
                    end
                    child.Transparency = if revealed then childOriginal else 1
                end
            end
        end
    end
end

local function describe(part: BasePart, tag: string, state: StateSnapshot): (Kind?, string, string)
    if tag == "ResourceNode" then
        local typeName = part:GetAttribute("NodeType")
        if not ResourceNodes.isNodeTypeId(typeName) or not isRevealed(part, state) then
            return nil, "", ""
        end
        local node = ResourceNodes.get(typeName :: ResourceNodes.NodeTypeId)
        local yield = Gauntlets.yieldFor(node.yield, state.gauntletTier)
        local item = Items.get(node.item).displayName
        return "Resource", node.displayName, `{node.scanInfo} {yield} {item} per mine.`
    elseif tag == "ColossusComponent" then
        local colossusId = part:GetAttribute("ColossusId")
        local componentId = part:GetAttribute("ComponentId")
        if not Colossi.isColossusId(colossusId) or type(componentId) ~= "string" then
            return nil, "", ""
        end
        local component = Colossi.findComponent(colossusId :: Colossi.ColossusId, componentId)
        if component == nil then
            return nil, "", ""
        end
        if Restoration.isRestored(state.restoration, colossusId :: Colossi.ColossusId, component.id) then
            return "Component", component.displayName, "Repaired."
        end
        return "Component", component.displayName, `Damaged. Needs {Colossi.describeRequirement(component)}.`
    elseif tag == "Discovery" then
        local id = part:GetAttribute("DiscoveryId")
        if not Discoveries.isDiscoveryId(id) then
            return nil, "", ""
        end
        local found = state.discoveries ~= nil and Journal.has(state.discoveries, id :: Discoveries.DiscoveryId)
        if found then
            return "Discovery", Discoveries.get(id :: Discoveries.DiscoveryId).displayName, "In your Journal."
        end
        return "Discovery", "Unknown relic", "Something old and important. Examine it to add it to your Journal."
    elseif tag == "ScanLandmark" then
        -- Places worth a card (the Caverns shaft): text from attributes, gone once a flag is set.
        local hideFlag = part:GetAttribute("ScanHideFlag")
        if PlayerFlags.isFlagId(hideFlag) and state.flags[hideFlag :: PlayerFlags.FlagId] == true then
            return nil, "", ""
        end
        local title = part:GetAttribute("ScanTitle")
        local detail = part:GetAttribute("ScanDetail")
        if type(title) ~= "string" or type(detail) ~= "string" then
            return nil, "", ""
        end
        return "Landmark", title, detail
    elseif tag == "ExpeditionPiece" then
        return "QuestItem", "Lost piece", "The expedition board pays for it. Pick it up."
    elseif tag == "NetworkPylon" then
        local pylon = part.Parent
        local spot = if pylon ~= nil then pylon:GetAttribute("Spot") else nil
        local view = ExpeditionDay.view("Restore")
        if pylon == nil or view == nil or pylon:GetAttribute("Area") ~= view.job.area or type(spot) ~= "number" then
            return nil, "", ""
        elseif not ExpeditionDay.isOpen("Restore", spot) then
            return nil, "", ""
        end
        return "Component", "Broken pylon", `Damaged. Needs {Expeditions.describeCost(view.job)}.`
    elseif tag == "QuestItemPickup" then
        local id = part:GetAttribute("QuestItemId")
        if not QuestItems.isQuestItemId(id) or part.Transparency >= 1 then
            return nil, "", ""
        end
        local questItem = QuestItems.get(id :: QuestItems.QuestItemId)
        return "QuestItem", questItem.displayName, questItem.description
    end
    return nil, "", ""
end

-- A component is a Model; scan it through its primary part.
local function scanPart(instance: Instance): BasePart?
    if instance:IsA("BasePart") then
        return instance
    elseif instance:IsA("Model") then
        return instance.PrimaryPart
    end
    return nil
end

local function findNearby(origin: Vector3, state: StateSnapshot): { Found }
    local found: { Found } = {}
    for _, tag in
        {
            "ResourceNode",
            "ColossusComponent",
            "QuestItemPickup",
            "ScanLandmark",
            "Discovery",
            "ExpeditionPiece",
            "NetworkPylon",
        }
    do
        for _, instance in CollectionService:GetTagged(tag) do
            local part = scanPart(instance)
            if part ~= nil then
                local distance = (part.Position - origin).Magnitude
                if distance <= ScannerConfig.Radius then
                    local kind: Kind?, title, detail = describe(part, tag, state)
                    if kind ~= nil then
                        local entry: Found = {
                            part = part,
                            adornee = instance,
                            kind = kind,
                            distance = distance,
                            title = title,
                            detail = detail,
                        }
                        table.insert(found, entry)
                    end
                end
            end
        end
    end
    table.sort(found, function(a, b)
        return a.distance < b.distance
    end)
    return found
end

local function clearHighlights()
    for _, highlight in activeHighlights do
        highlight:Destroy()
    end
    table.clear(activeHighlights)
    local container = cards
    if container ~= nil then
        for _, child in container:GetChildren() do
            if child:IsA("Frame") then
                child:Destroy()
            end
        end
    end
end

-- One line about something the scan found: a mark in its colour, what it is, how far, and more.
local function showCard(container: Frame, entry: Found, order: number)
    local card = Look.holder("Found", container)
    card.LayoutOrder = order
    card.Size = UDim2.fromScale(1, 0)
    Look.smoke(card, "Smoke", 34, 16, 0.6)
    local words = Look.holder("Words", card)
    words.Position = UDim2.fromOffset(24, 0)
    words.Size = UDim2.new(1, -24, 0, 0)
    words.AutomaticSize = Enum.AutomaticSize.Y
    Look.list(words, 0)
    Look.follow(card, words, "Y")
    -- Teal for what the valley holds, brass for what somebody made.
    local isPlain = entry.kind == "Resource" or entry.kind == "Landmark"
    local mark = Look.icon(card, if isPlain then "IconMark" else "Gem", if isPlain then 14 else 34)
    mark.AnchorPoint = Vector2.new(0.5, 0.5)
    mark.Position = UDim2.fromOffset(9, 13)
    local far = `<font color="#{Look.Quiet:ToHex()}">{math.floor(entry.distance)} studs</font>`
    Look.text(words, `{entry.title}  {far}`, "Name", { size = 19, order = 1, edged = true })
    Look.text(words, entry.detail, "Quiet", { size = 16, order = 2, edged = true })
    Look.fade(card, 0, 0)
    Look.fade(card, 1, 0.25)
end

-- Draws highlights and cards for what's in range. Runs again if new state arrives during a scan.
local function drawScan(state: StateSnapshot)
    local root = rootPart()
    if root == nil then
        return
    end
    clearHighlights()
    local found = findNearby(root.Position, state)
    for i, entry in found do
        if i > ScannerConfig.MaxHighlights then
            break
        end
        local highlight = Instance.new("Highlight")
        highlight.Adornee = entry.adornee
        highlight.FillColor = KIND_COLOURS[entry.kind]
        highlight.FillTransparency = 0.6
        highlight.OutlineColor = KIND_COLOURS[entry.kind]
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = entry.part
        table.insert(activeHighlights, highlight)
    end
    local container = cards
    if container ~= nil then
        for i = 1, math.min(#found, ScannerConfig.MaxInfoCards) do
            showCard(container, found[i], i)
        end
    end
end

local function pulse(origin: Vector3)
    local sphere = Instance.new("Part")
    sphere.Name = "ScannerPulse"
    sphere.Shape = Enum.PartType.Ball
    sphere.Anchored = true
    sphere.CanCollide = false
    sphere.CanQuery = false
    sphere.CanTouch = false
    sphere.CastShadow = false
    sphere.Material = Enum.Material.ForceField
    sphere.Color = TEAL
    sphere.Size = Vector3.new(4, 4, 4)
    sphere.Position = origin
    sphere.Parent = workspace
    local diameter = ScannerConfig.Radius * 2
    local grow = TweenService:Create(
        sphere,
        TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = Vector3.new(diameter, diameter, diameter), Transparency = 1 }
    )
    grow:Play()
    grow.Completed:Connect(function()
        sphere:Destroy()
    end)
end

-- Sends out a scan, unless the last one was a moment ago.
function ScannerController.scan()
    local now = os.clock()
    local root = rootPart()
    local state = StateController.get()
    if now - lastScan < ScannerConfig.ClientCooldownSeconds or root == nil or state == nil then
        return
    end
    lastScan = now
    if scanRemote ~= nil then
        scanRemote:FireServer()
    end
    pulse(root.Position)
    scanGeneration += 1
    local generation = scanGeneration
    drawScan(state)
    task.delay(ScannerConfig.HighlightSeconds, function()
        if generation == scanGeneration then
            scanGeneration += 1
            clearHighlights()
        end
    end)
end

local function onAction(_name: string, inputState: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if inputState == Enum.UserInputState.Begin then
        ScannerController.scan()
    end
    return Enum.ContextActionResult.Pass
end

local function buildCards()
    local gui = Instance.new("ScreenGui")
    gui.Name = "ScannerCards"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    Screens.add(gui)
    UiScale.attach(gui)
    -- Under your health, where nothing else is.
    local frame = Look.holder("Cards", gui)
    frame.Position = UDim2.fromOffset(20, 124)
    frame.Size = UDim2.fromOffset(330, 300)
    Look.list(frame, 14)
    cards = frame
end

function ScannerController.start(remotes: Folder)
    scanRemote = remotes:WaitForChild(Remotes.Scan) :: RemoteEvent
    buildCards()

    ContextActionService:BindAction(ACTION, onAction, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
    TouchButtons.add("Scan", "IconScan", onAction)

    local function reapply()
        local state = StateController.get()
        if state ~= nil then
            applyHidden(state)
        end
    end
    StateController.subscribe(function(state)
        applyHidden(state)
        -- A scan that just revealed a deposit should highlight it straight away.
        if os.clock() - lastScan < ScannerConfig.HighlightSeconds and #activeHighlights > 0 then
            drawScan(state)
        end
    end)
    -- With streaming on, deposits and their prompts can arrive after the state does.
    CollectionService:GetInstanceAddedSignal("ResourceNode"):Connect(function(instance: Instance)
        reapply()
        instance.ChildAdded:Connect(reapply)
    end)
    for _, instance in CollectionService:GetTagged("ResourceNode") do
        instance.ChildAdded:Connect(reapply)
    end
end

return ScannerController
