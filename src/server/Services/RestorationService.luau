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
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Colossi = require(Shared.Config.Colossi)
local Gauntlets = require(Shared.Config.Gauntlets)
local Items = require(Shared.Config.Items)
local QuestItems = require(Shared.Config.QuestItems)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local Remotes = require(Shared.Net.Remotes)
local Restoration = require(Shared.Restoration.Restoration)

local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local PROMPT_DISTANCE = 16
local setUp: { [Instance]: boolean } = {}

local RestorationService = {}

local function promptAnchor(instance: Instance): BasePart?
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
        if count == total then
            PlayerDataService.notify(player, `{Colossi.get(colossusId).displayName} is ready to awaken`, "Success")
        end
        ProgressionService.award(player, data, component.xp)
        PlayerDataService.replicate(player)
    elseif reason == "NotEnough" then
        local crafted = false
        for itemId: Items.ItemId in component.cost do
            if Items.get(itemId).category == "Component" then
                crafted = true
            end
        end
        local hint = if crafted then ". Craft parts at the Camp workbench." else ""
        PlayerDataService.notify(player, `Needs {Colossi.describeRequirement(component)}{hint}`, "Warning")
    elseif reason == "MissingQuestItem" and component.questItem ~= nil then
        local questItem = QuestItems.get(component.questItem)
        PlayerDataService.notify(player, `Needs the {questItem.displayName}. {questItem.hint}`, "Warning")
    end
end

local function onPickup(player: Player, anchor: BasePart, questItemId: QuestItems.QuestItemId)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, anchor) > PROMPT_DISTANCE then
        return
    end
    if not Restoration.needsQuestItem(data.Restoration, questItemId) then
        return
    end
    if QuestItemSet.grant(data.QuestItems, questItemId) then
        PlayerDataService.notify(player, `Recovered the {QuestItems.get(questItemId).displayName}`, "Success")
        PlayerDataService.replicate(player)
    end
end

local function onAwaken(player: Player, anchor: BasePart, colossusId: Colossi.ColossusId)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, anchor) > PROMPT_DISTANCE then
        return
    end
    local capacity = PlayerDataService.getCapacity(player)
    local ok, reason, granted = Restoration.awaken(data.Restoration, data.Inventory, colossusId, capacity)
    if ok then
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
        local name = Colossi.get(colossusId).displayName
        PlayerDataService.notify(player, `{name} has awakened!`, "Success")
        if #rewards > 0 then
            PlayerDataService.notify(player, `Reward: {table.concat(rewards, ", ")}`, "Success")
        end
        local grantedTier = Colossi.get(colossusId).awakeningGauntletTier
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
        ProgressionService.award(player, data, Colossi.get(colossusId).awakeningXp)
        PlayerDataService.replicate(player)
    elseif reason == "NotAllRestored" then
        local count = Restoration.restoredCount(data.Restoration, colossusId)
        local total = #Colossi.get(colossusId).components
        PlayerDataService.notify(player, `Repair every component first ({count}/{total})`, "Warning")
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
    local prompt =
        Proximity.createPrompt(instance, "Awaken", Colossi.get(colossusId).displayName, 2, PROMPT_DISTANCE + 4)
    prompt.Name = "AwakenPrompt"
    -- Hidden until this player's client sees every component restored.
    prompt.Enabled = false
    prompt.Triggered:Connect(function(player: Player)
        onAwaken(player, instance, colossusId)
    end)
end

local function watchTag(tag: string, callback: (Instance) -> ())
    for _, instance in CollectionService:GetTagged(tag) do
        callback(instance)
    end
    CollectionService:GetInstanceAddedSignal(tag):Connect(callback)
end

function RestorationService.start()
    watchTag("ColossusComponent", setUpComponent)
    watchTag("QuestItemPickup", setUpPickup)
    watchTag("ColossusAwaken", setUpAwaken)
end

return RestorationService
