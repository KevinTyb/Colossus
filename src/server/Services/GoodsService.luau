--!strict

--[[
    The Salvager's weekly goods (rules and prices: Shared/Expeditions/WeeklyGoods). A player buys
    at his counter; here it is checked that they stand there, that he has it this week, and that
    they can pay. Which of their colours the blade wears they may choose anywhere.

    The Studio aid TestExpeditionDay (ExpeditionService) turns the weeks too: 7 more, and he has
    next week's goods.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BladeColours = require(Shared.Config.BladeColours)
local ExpeditionBoard = require(Shared.Expeditions.ExpeditionBoard)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Remotes = require(Shared.Net.Remotes)
local WeeklyGoods = require(Shared.Expeditions.WeeklyGoods)

local ExpeditionService = require(script.Parent.ExpeditionService)
local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)

type PlayerData = PlayerDataSchema.PlayerData

local GoodsService = {}

local function wear(player: Player, data: PlayerData, choice: BladeColours.Choice)
    data.Wearing.colour = choice
    PlayerDataService.replicate(player)
    GauntletService.refresh(player)
end

local function buy(player: Player, data: PlayerData, colour: BladeColours.ColourId)
    if not ExpeditionService.atCounter(player) or not ExpeditionBoard.isUnlocked(data.Restoration) then
        return
    end
    local week = WeeklyGoods.weekOf(ExpeditionService.today())
    local refusal = WeeklyGoods.buy(data.Goods, data.Inventory, week, colour)
    if refusal == "NotEnough" then
        PlayerDataService.notify(player, "You don't have enough for that yet", "Warning")
    elseif refusal == nil then
        PlayerDataService.notify(player, `{BladeColours.get(colour).name} is yours, and on your blade`, "Success")
        wear(player, data, colour)
    end
end

-- (Only for those who know what it is for.)
local function buyMending(player: Player, data: PlayerData)
    if not ExpeditionService.atCounter(player) or data.Dungeon.runs == 0 then
        return
    end
    local refusal = WeeklyGoods.buyMending(data.Goods, data.Inventory)
    if refusal == "NotEnough" then
        PlayerDataService.notify(player, "You don't have enough for that yet", "Warning")
    elseif refusal == nil then
        PlayerDataService.notify(player, "A second mending is yours. It goes down with you by itself", "Success")
        PlayerDataService.replicate(player)
    end
end

local function onRequest(player: Player, action: unknown, choice: unknown)
    local data = PlayerDataService.getData(player)
    if data == nil then
        return
    end
    if action == "Buy" and choice == WeeklyGoods.MendingId then
        buyMending(player, data)
        return
    end
    if not BladeColours.isChoice(choice) then
        return
    end
    if action == "Buy" and choice ~= "Own" then
        buy(player, data, choice :: any)
    elseif action == "Wear" and data.Wearing.colour ~= choice then
        if choice == "Own" or WeeklyGoods.owns(data.Goods, choice :: any) then
            wear(player, data, choice :: any)
        end
    end
end

function GoodsService.start()
    Net.event(Remotes.Goods).OnServerEvent:Connect(onRequest)
end

return GoodsService
