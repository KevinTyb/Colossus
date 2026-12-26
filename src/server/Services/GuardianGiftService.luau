--!strict

--[[
    The Guardian's daily gift (rules: Shared/Restoration/GuardianGift). The player asks for it at
    the bowl at his feet (tag "GuardianBowl", World/GuardianBowl) once its light has fallen
    (client GuardianGiftController); here it is checked that they stand there and that one waits.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GuardianGift = require(Shared.Restoration.GuardianGift)
local GuardianGifts = require(Shared.Config.GuardianGifts)
local Inventory = require(Shared.Inventory.Inventory)
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Net.Remotes)

local ExpeditionService = require(script.Parent.ExpeditionService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Proximity = require(script.Parent.Proximity)

-- A little more than the prompt allows, for a slow connection.
local SLACK = 8

local GuardianGiftService = {}

local function atBowl(player: Player): boolean
    for _, bowl in CollectionService:GetTagged("GuardianBowl") do
        if bowl:IsA("BasePart") and Proximity.distanceTo(player, bowl) <= GuardianGifts.Reach + SLACK then
            return true
        end
    end
    return false
end

local function onRequest(player: Player)
    local data = PlayerDataService.getData(player)
    if data == nil or not atBowl(player) then
        return
    end
    local today = ExpeditionService.today()
    local capacity = PlayerDataService.getCapacity(player)
    if not GuardianGift.isWaiting(data.GuardianGift, data.Restoration, today) then
        return
    end
    if not GuardianGift.fits(GuardianGift.next(data.GuardianGift), data.Inventory, capacity) then
        PlayerDataService.notify(player, "Your storage is full. His gift waits", "Warning")
        return
    end
    local gift = GuardianGift.take(data.GuardianGift, data.Restoration, today)
    if gift == nil then
        return
    end
    for _, item: Items.ItemId in Items.order do
        local amount: number? = gift.items[item]
        if amount ~= nil and Inventory.add(data.Inventory, item, amount, capacity) < amount then
            PlayerDataService.notify(player, `Your {Items.get(item).displayName} storage is full`, "Warning")
        end
    end
    PlayerDataService.replicate(player)
end

function GuardianGiftService.start()
    Net.event(Remotes.GuardianGift).OnServerEvent:Connect(onRequest)
end

return GuardianGiftService
