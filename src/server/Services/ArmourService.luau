--!strict

--[[
    The dungeon's armour (rules and chances: Shared/Dungeon/Armour). Every boss a player beats
    down there leaves something (DungeonService asks for it here): a piece they don't have goes
    into their save, and onto them if they wear nothing in its place; one they have breaks up
    into resources. What they wear they choose in the Journal, and everybody sees it on them.

    Studio aids (Workspace attributes):
    - TestArmour: the rarity of what every boss leaves (such as Epic; empty: as usual).
    - TestArmourSets: at least so many of the four weekly sets are open.
    - TestArmourAll: tick it to be given every piece there is. It unticks itself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Armour = require(Shared.Dungeon.Armour)
local ArmourBody = require(Shared.Dungeon.ArmourBody)
local ArmourLooks = require(Shared.Config.ArmourLooks)
local ArmourSets = require(Shared.Dungeon.ArmourSets)
local Inventory = require(Shared.Inventory.Inventory)
local Items = require(Shared.Config.Items)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Remotes = require(Shared.Net.Remotes)
local WeeklyGoods = require(Shared.Expeditions.WeeklyGoods)

local ExpeditionService = require(script.Parent.ExpeditionService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)

type PlayerData = PlayerDataSchema.PlayerData
-- What the player's own screen shows: the piece's key (nil: only resources), whether they had
-- it before, whether they wear it now, and how many pieces of its set they have.
export type Left = { key: string?, isNew: boolean, isWorn: boolean, count: number }

local TEST, TEST_ALL, TEST_SETS = "TestArmour", "TestArmourAll", "TestArmourSets"
-- Finding one of these is told to everybody.
local TOLD: { [Armour.RarityId]: boolean? } = { Legendary = true, Restorer = true }

local ArmourService = {}

local random = Random.new()

-- This week, and in Studio how many of the weekly sets are open at least.
local function week(): Armour.Week
    local many = if RunService:IsStudio() then workspace:GetAttribute(TEST_SETS) else nil
    return {
        number = WeeklyGoods.weekOf(ExpeditionService.today()),
        tryOut = if type(many) == "number" then many else nil,
    }
end

local function dress(player: Player)
    local data = PlayerDataService.getData(player)
    local character = player.Character
    if data ~= nil and character ~= nil then
        ArmourBody.dress(character, data.Armour.worn)
    end
end

-- As much of it as fits.
function ArmourService.pay(player: Player, resources: Inventory.Cost)
    local data = PlayerDataService.getData(player)
    if data == nil then
        return
    end
    local capacity = PlayerDataService.getCapacity(player)
    local full: { string } = {}
    for _, item: Items.ItemId in Items.order do
        local amount: number? = resources[item]
        if amount ~= nil and Inventory.add(data.Inventory, item, amount, capacity) < amount then
            table.insert(full, Items.get(item).displayName)
        end
    end
    if #full > 0 then
        PlayerDataService.notify(player, `Your storage is full: {table.concat(full, ", ")}`, "Warning")
    end
end

local function tellOthers(finder: Player, piece: Armour.Piece)
    local text = `{finder.DisplayName} has found a {piece.rarity} piece in the dungeon: {ArmourLooks.name(piece)}`
    for _, player in Players:GetPlayers() do
        if player ~= finder then
            PlayerDataService.notify(player, text, "Info")
        end
    end
end

-- What the boss on this floor leaves for the player who beat it. Resources come `times` over.
-- Nil if their save is gone.
function ArmourService.drop(player: Player, floor: number, times: number): Left?
    local data = PlayerDataService.getData(player)
    if data == nil then
        return nil
    end
    local function roll(): number
        return random:NextNumber()
    end
    local wanted = if RunService:IsStudio() then workspace:GetAttribute(TEST) else nil
    local drop = if Armour.isRarity(wanted)
        then Armour.give(data.Armour, Armour.pieceOf(wanted :: any, week(), roll))
        else Armour.drop(data.Armour, week(), floor, roll)
    local piece = drop.piece
    if drop.resources ~= nil then
        local all: Inventory.Cost = {}
        for item: Items.ItemId, amount in drop.resources do
            all[item] = amount * times
        end
        ArmourService.pay(player, all)
    end
    local key: string?, isWorn, count = nil, false, 0
    if piece ~= nil then
        key, count = Armour.key(piece), Armour.count(data.Armour, piece.set)
        if drop.isNew and data.Armour.worn[piece.slot] == nil then
            isWorn = Armour.wear(data.Armour, Armour.key(piece))
            dress(player)
        end
        if drop.isNew and TOLD[piece.rarity] then
            tellOthers(player, piece)
        end
    end
    PlayerDataService.replicate(player)
    return { key = key, isNew = drop.isNew, isWorn = isWorn, count = count }
end

local function onRequest(player: Player, action: unknown, what: unknown)
    local data = PlayerDataService.getData(player)
    if data == nil or type(what) ~= "string" then
        return
    end
    if action == "Wear" then
        if not Armour.wear(data.Armour, what) then
            return
        end
    elseif action == "Off" and Armour.isSlot(what) then
        Armour.takeOff(data.Armour, what :: any)
    else
        return
    end
    dress(player)
    PlayerDataService.replicate(player)
end

local function watch(player: Player)
    local function onCharacter(character: Model)
        character:WaitForChild("Humanoid")
        task.wait()
        dress(player)
        -- (Hats and clothes can come a moment later than the rest.)
        character.ChildAdded:Connect(function(child: Instance)
            local data = PlayerDataService.getData(player)
            if data ~= nil and child:IsA("Accessory") then
                child:WaitForChild("Handle", 5)
                ArmourBody.cover(character, data.Armour.worn)
            end
        end)
    end
    player.CharacterAdded:Connect(onCharacter)
    -- The limbs have their final size once the whole look is there.
    player.CharacterAppearanceLoaded:Connect(function()
        dress(player)
    end)
    if player.Character ~= nil then
        task.spawn(onCharacter, player.Character)
    end
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    if workspace:GetAttribute(TEST) == nil then
        workspace:SetAttribute(TEST, "")
    end
    if workspace:GetAttribute(TEST_SETS) == nil then
        workspace:SetAttribute(TEST_SETS, 0)
    end
    if workspace:GetAttribute(TEST_ALL) == nil then
        workspace:SetAttribute(TEST_ALL, false)
    end
    workspace:GetAttributeChangedSignal(TEST_ALL):Connect(function()
        local first = Players:GetPlayers()[1]
        local data = if first ~= nil then PlayerDataService.getData(first) else nil
        if workspace:GetAttribute(TEST_ALL) ~= true then
            return
        end
        workspace:SetAttribute(TEST_ALL, false)
        if data ~= nil then
            for _, set in ArmourSets.all do
                for _, piece in Armour.ofSet(set.id) do
                    data.Armour.owned[Armour.key(piece)] = true
                end
            end
            PlayerDataService.replicate(first)
        end
    end)
end

function ArmourService.start()
    Net.event(Remotes.Armour).OnServerEvent:Connect(onRequest)
    PlayerDataService.onLoaded(dress)
    Players.PlayerAdded:Connect(watch)
    for _, player in Players:GetPlayers() do
        watch(player)
    end
    watchStudioAids()
end

return ArmourService
