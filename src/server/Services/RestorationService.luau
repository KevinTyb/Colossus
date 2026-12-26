--!strict

--[[
    Restoration, quest item pickups and awakening, all through ProximityPrompts.

    World tags (set by the greybox builder, or by hand in Studio):
    - "ColossusComponent": a Model or BasePart with ColossusId and ComponentId attributes.
    - "QuestItemPickup":  a BasePart with a QuestItemId attribute.
    - "ColossusAwaken":   a BasePart with a ColossusId attribute.

    Restoration state is personal, so the server never changes how these look.
    It sends each player their state and their client draws it.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Colossi = require(Shared.Config.Colossi)
local ExpeditionBoard = require(Shared.Expeditions.ExpeditionBoard)
local Gauntlets = require(Shared.Config.Gauntlets)
local Items = require(Shared.Config.Items)
local Recipes = require(Shared.Config.Recipes)
local QuestItems = require(Shared.Config.QuestItems)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local Remotes = require(Shared.Net.Remotes)
local Archive = require(Shared.World.Archive)
local Restoration = require(Shared.Restoration.Restoration)

local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local XpOrbService = require(script.Parent.XpOrbService)
local Proximity = require(script.Parent.Proximity)

local PROMPT_DISTANCE = 16
local setUp: { [Instance]: boolean } = {}

local RestorationService = {}

-- A ground-level stand-in for a prompt that would sit high on a Colossus: a part
-- named PromptPoint inside a component Model, or an ObjectValue named PromptPoint
-- under the tagged part.
local function promptPoint(instance: Instance): BasePart?
    local child = instance:FindFirstChild("PromptPoint")
    if child ~= nil and child:IsA("BasePart") then
        return child
    end
    if child ~= nil and child:IsA("ObjectValue") and child.Value ~= nil and child.Value:IsA("BasePart") then
        return child.Value
    end
    return nil
end

local function promptAnchor(instance: Instance): BasePart?
    local point = promptPoint(instance)
    if point ~= nil then
        return point
    end
    if instance:IsA("BasePart") then
        return instance
    end
    if instance:IsA("Model") then
        return instance.PrimaryPart
    end
    return nil
end

local function readColossusId(instance: Instance): Colossi.ColossusId?
    local value = instance:GetAttribute("ColossusId")
    if Colossi.isColossusId(value) then
        return value :: Colossi.ColossusId
    end
    warn(`[RestorationService] {instance:GetFullName()} has an unknown ColossusId: {tostring(value)}`)
    return nil
end

local function onPickup(player: Player, anchor: BasePart, questItemId: QuestItems.QuestItemId)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, anchor) > PROMPT_DISTANCE then
        return
    end
    if not Restoration.offersQuestItem(data.Restoration, data.QuestItems, questItemId) then
        return
    end
    -- Items in the Archive's inner study wait until its three nodes are powered.
    if anchor:GetAttribute("NeedsArchiveStudy") == true and not Archive.isStudyOpen(data.Flags) then
        return
    end
    if QuestItemSet.grant(data.QuestItems, questItemId) then
        PlayerDataService.notify(player, `Recovered the {QuestItems.get(questItemId).displayName}`, "Success")
        PlayerDataService.replicate(player)
    end
end

-- The awakening's XP bursts out as orbs on the ground between the player and the
-- Colossus, in a few clusters, for the player to gather (like a defeated enemy's XP).
local AWAKENING_ORB_CLUSTERS = 8
local AWAKENING_RING_RADIUS = 10

-- The awakening XP bursts out in a ring of orb clusters round the Colossus's feet,
-- which then drift to the player.
local function dropAwakeningXp(player: Player, centre: Vector3, xp: number)
    local share = math.floor(xp / AWAKENING_ORB_CLUSTERS)
    for i = 1, AWAKENING_ORB_CLUSTERS do
        local amount = if i == AWAKENING_ORB_CLUSTERS then xp - share * (AWAKENING_ORB_CLUSTERS - 1) else share
        local angle = (i / AWAKENING_ORB_CLUSTERS) * math.pi * 2
        local spot = centre + Vector3.new(math.sin(angle), 0, math.cos(angle)) * AWAKENING_RING_RADIUS
        XpOrbService.drop(player, Vector3.new(spot.X, centre.Y + 2, spot.Z), amount)
    end
end

-- Where a Colossus stands: the pivot of the Model holding the tagged part.
local function colossusFeet(instance: Instance): Vector3
    local node: Instance? = instance
    while node ~= nil do
        if node:IsA("Model") and node:GetAttribute("ColossusId") ~= nil and node.Parent ~= nil then
            local parent = node.Parent
            if not (parent:IsA("Model") and parent:GetAttribute("ColossusId") ~= nil) then
                return node:GetPivot().Position
            end
        end
        node = node.Parent
    end
    return if instance:IsA("BasePart") then instance.Position else Vector3.zero
end

-- Wakes the Colossus for this player, if every component is in, and hands out its
-- rewards. `xpAt` is where the XP orbs burst out. Returns whether it woke.
local function awaken(player: Player, colossusId: Colossi.ColossusId, xpAt: Vector3): boolean
    local data = PlayerDataService.getData(player)
    if data == nil then
        return false
    end
    local definition = Colossi.get(colossusId)
    local capacity = PlayerDataService.getCapacity(player)
    local ok, reason, granted = Restoration.awaken(data.Restoration, data.Inventory, colossusId, capacity)
    if not ok then
        if reason == "NotAllRestored" then
            local count = Restoration.restoredCount(data.Restoration, colossusId)
            local total = #definition.components
            PlayerDataService.notify(player, `Repair every component first ({count}/{total})`, "Warning")
        end
        return false
    end
    local flag = definition.awakenedFlag
    if flag ~= nil then
        data.Flags[flag :: any] = true
    end
    Net.event(Remotes.Awakened):FireClient(player, colossusId)
    local rewards: { string } = {}
    if granted ~= nil then
        for _, itemId: Items.ItemId in Items.order do
            local amount = granted[itemId]
            if amount ~= nil then
                table.insert(rewards, `{amount} {Items.get(itemId).displayName}`)
            end
        end
    end
    PlayerDataService.notify(player, `{definition.displayName} has awakened!`, "Success")
    if #rewards > 0 then
        PlayerDataService.notify(player, `Reward: {table.concat(rewards, ", ")}`, "Success")
    end
    local grantedTier = definition.awakeningGauntletTier
    if grantedTier ~= nil and grantedTier > data.GauntletTier then
        data.GauntletTier = grantedTier
        GauntletService.refresh(player)
        local gauntlet = Gauntlets.get(grantedTier)
        PlayerDataService.notify(
            player,
            `{gauntlet.displayName} unlocked: mining power {gauntlet.miningPower}x`,
            "Success"
        )
    end
    if colossusId == ExpeditionBoard.OpenedBy then
        PlayerDataService.notify(player, "The Expedition Hall in the Camp has work for you now.", "Info")
    end
    dropAwakeningXp(player, xpAt, definition.awakeningXp)
    PlayerDataService.replicate(player)
    return true
end

-- Where the player stands, on the ground (for orbs that burst out round them).
local function feetOf(player: Player, fallback: Vector3): Vector3
    local character = player.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root ~= nil and root:IsA("BasePart") then
        return root.Position - Vector3.new(0, 3, 0)
    end
    return fallback
end

local function onAwaken(player: Player, anchor: BasePart, colossusId: Colossi.ColossusId, source: Instance)
    if Proximity.distanceTo(player, anchor) > PROMPT_DISTANCE then
        return
    end
    local xpAt = if Colossi.get(colossusId).awakensOnLastRepair == true
        then feetOf(player, anchor.Position)
        else colossusFeet(source)
    awaken(player, colossusId, xpAt)
end

local function onRepair(player: Player, anchor: BasePart, colossusId: Colossi.ColossusId, componentId: string)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, anchor) > PROMPT_DISTANCE then
        return
    end
    local component = Colossi.findComponent(colossusId, componentId)
    if component == nil then
        return
    end

    local ok, reason = Restoration.restore(data.Restoration, data.Inventory, data.QuestItems, colossusId, componentId)
    if ok then
        local count = Restoration.restoredCount(data.Restoration, colossusId)
        local total = #Colossi.get(colossusId).components
        PlayerDataService.notify(player, `{component.displayName} repaired ({count}/{total})`, "Success")
        ProgressionService.award(player, data, component.xp)
        if count == total and Colossi.get(colossusId).awakensOnLastRepair == true then
            -- The last system wakes him there and then (the client plays the awakening,
            -- not the repair scene).
            awaken(player, colossusId, feetOf(player, anchor.Position))
            return
        end
        if count == total then
            PlayerDataService.notify(player, `{Colossi.get(colossusId).displayName} is ready to awaken`, "Success")
        end
        PlayerDataService.replicate(player)
    elseif reason == "NotEnough" then
        local crafted = false
        for itemId: Items.ItemId in component.cost do
            if Items.get(itemId).category == "Component" or Recipes.isRecipeId(itemId) then
                crafted = true
            end
        end
        local hint = if crafted then ". Craft parts at the Restorer's Forge in the Camp." else ""
        PlayerDataService.notify(player, `Needs {Colossi.describeRequirement(component)}{hint}`, "Warning")
    elseif reason == "OthersFirst" then
        local count = Restoration.restoredCount(data.Restoration, colossusId)
        local others = #Colossi.get(colossusId).components - 1
        PlayerDataService.notify(
            player,
            `The {component.displayName} goes in last. Repair the other systems first ({count}/{others}).`,
            "Warning"
        )
    elseif reason == "MissingQuestItem" and component.questItem ~= nil then
        local questItem = QuestItems.get(component.questItem)
        PlayerDataService.notify(player, `Needs the {questItem.displayName}. {questItem.hint}`, "Warning")
    end
end

local function setUpComponent(instance: Instance)
    if setUp[instance] then
        return
    end
    local anchor = promptAnchor(instance)
    local colossusId: Colossi.ColossusId? = readColossusId(instance)
    local componentId = instance:GetAttribute("ComponentId")
    if anchor == nil or colossusId == nil or type(componentId) ~= "string" then
        warn(`[RestorationService] {instance:GetFullName()} is not a valid ColossusComponent`)
        return
    end
    local component = Colossi.findComponent(colossusId, componentId)
    if component == nil then
        warn(`[RestorationService] {instance:GetFullName()} has an unknown ComponentId: {componentId}`)
        return
    end
    setUp[instance] = true
    local prompt = Proximity.createPrompt(anchor, "Repair", component.displayName, 1, PROMPT_DISTANCE)
    prompt.Name = "RepairPrompt"
    -- A Colossus whose repair posts stand apart (the Guardian) keeps one prompt at a time.
    if promptPoint(instance) ~= nil and instance:GetAttribute("OnePromptAtATime") ~= true then
        -- The points stand side by side: show every repair at once, not only the nearest.
        prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
    end
    prompt.Triggered:Connect(function(player: Player)
        onRepair(player, anchor, colossusId, componentId)
    end)
end

local function setUpPickup(instance: Instance)
    if setUp[instance] or not instance:IsA("BasePart") then
        return
    end
    local value = instance:GetAttribute("QuestItemId")
    if not QuestItems.isQuestItemId(value) then
        warn(`[RestorationService] {instance:GetFullName()} has an unknown QuestItemId: {tostring(value)}`)
        return
    end
    local questItemId: QuestItems.QuestItemId = value :: QuestItems.QuestItemId
    setUp[instance] = true
    local prompt =
        Proximity.createPrompt(instance, "Recover", QuestItems.get(questItemId).displayName, 1.5, PROMPT_DISTANCE)
    prompt.Name = "PickupPrompt"
    prompt.Triggered:Connect(function(player: Player)
        onPickup(player, instance, questItemId)
    end)
end

local function setUpAwaken(instance: Instance)
    if setUp[instance] or not instance:IsA("BasePart") then
        return
    end
    local colossusId: Colossi.ColossusId? = readColossusId(instance)
    if colossusId == nil then
        return
    end
    setUp[instance] = true
    local anchor = promptPoint(instance) or instance
    local prompt = Proximity.createPrompt(anchor, "Awaken", Colossi.get(colossusId).displayName, 2, PROMPT_DISTANCE + 4)
    prompt.Name = "AwakenPrompt"
    -- Hidden until this player's client sees every component restored.
    prompt.Enabled = false
    prompt.Triggered:Connect(function(player: Player)
        onAwaken(player, anchor, colossusId, instance)
    end)
end

local function watchTag(tag: string, callback: (Instance) -> ())
    for _, instance in CollectionService:GetTagged(tag) do
        callback(instance)
    end
    CollectionService:GetInstanceAddedSignal(tag):Connect(callback)
end

--[[
    Studio test aid: tick the Workspace bool TestGuardianAwakening and every player in
    the test has the Guardian's first six systems in, is not yet awake, and holds the
    Guardian Core, ready to set it at the Core post. It unticks itself, so tick it again
    to see the awakening once more. Never in a live server.
]]
local function watchStudioAid()
    if not RunService:IsStudio() then
        return
    end
    local ATTRIBUTE = "TestGuardianAwakening"
    workspace:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
        if workspace:GetAttribute(ATTRIBUTE) ~= true then
            return
        end
        workspace:SetAttribute(ATTRIBUTE, false)
        local guardianId: Colossi.ColossusId = "Guardian"
        local guardian = Colossi.get(guardianId)
        for _, player in Players:GetPlayers() do
            local data = PlayerDataService.getData(player)
            if data ~= nil then
                local progress: Restoration.ColossusProgress = { restored = {}, awakened = false }
                for _, component in guardian.components do
                    if component.last ~= true then
                        progress.restored[component.id] = true
                    end
                end
                data.Restoration[guardianId] = progress
                QuestItemSet.grant(data.QuestItems, "GuardianCore")
                PlayerDataService.notify(player, "Studio: the Guardian waits for his Core", "Success")
                PlayerDataService.replicate(player)
            end
        end
    end)
end

function RestorationService.start()
    watchStudioAid()
    watchTag("ColossusComponent", setUpComponent)
    watchTag("QuestItemPickup", setUpPickup)
    watchTag("ColossusAwaken", setUpAwaken)
end

return RestorationService
