--!strict

--[[
    The dungeon's armour (rules and chances: Shared/Dungeon/Armour). Every boss a player beats
    down there leaves something (DungeonService asks for it here): a piece they don't have goes
    into their save, and onto them if they wear nothing in its place; one they have breaks up
    into resources. What they wear they choose in the Journal, and everybody sees it on them.

    Studio aids (Workspace attributes):
    - TestArmour: the rarity of what every boss leaves (such as Epic; empty: as usual).
    - TestArmourAll: tick it to be given every piece there is. It unticks itself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Armour = require(Shared.Dungeon.Armour)
local ArmourBody = require(Shared.Dungeon.ArmourBody)
local ArmourLooks = require(Shared.Config.ArmourLooks)
local Dungeon = require(Shared.Dungeon.Dungeon)
local Inventory = require(Shared.Inventory.Inventory)
local Items = require(Shared.Config.Items)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Remotes = require(Shared.Net.Remotes)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)

type PlayerData = PlayerDataSchema.PlayerData
-- What the player's own screen shows: the piece's key (nil: only resources), whether they had
-- it before, and whether they wear it now.
export type Left = { key: string?, isNew: boolean, isWorn: boolean }

local TEST, TEST_ALL = "TestArmour", "TestArmourAll"
-- Finding one of these is told to everybody.
local TOLD: { [Armour.RarityId]: boolean? } = { Legendary = true, Restorer = true }

local ArmourService = {}

local random = Random.new()

local function dress(player: Player)
    local data = PlayerDataService.getData(player)
    local character = player.Character
    if data ~= nil and character ~= nil then
        ArmourBody.dress(character, data.Armour.worn)
    end
end

-- As much of it as fits.
local function pay(player: Player, data: PlayerData, resources: Inventory.Cost)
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

-- What this boss on this floor leaves for the player who beat it. Nil if their save is gone.
function ArmourService.drop(player: Player, boss: Dungeon.BossId, floor: number): Left?
    local data = PlayerDataService.getData(player)
    if data == nil then
        return nil
    end
    local function roll(): number
        return random:NextNumber()
    end
    local wanted = if RunService:IsStudio() then workspace:GetAttribute(TEST) else nil
    local drop = if Armour.isRarity(wanted)
        then Armour.give(data.Armour, Armour.pieceOf(boss, wanted :: any, roll()))
        else Armour.drop(data.Armour, boss, floor, roll)
    local piece = drop.piece
    if drop.resources ~= nil then
        pay(player, data, drop.resources)
    end
    local key: string?, isWorn = nil, false
    if piece ~= nil then
        key = Armour.key(piece)
        if drop.isNew and data.Armour.worn[piece.slot] == nil then
            isWorn = Armour.wear(data.Armour, Armour.key(piece))
            dress(player)
        end
        if drop.isNew and TOLD[piece.rarity] then
            tellOthers(player, piece)
        end
    end
    PlayerDataService.replicate(player)
    return { key = key, isNew = drop.isNew, isWorn = isWorn }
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
            for _, piece in Armour.all() do
                data.Armour.owned[Armour.key(piece)] = true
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
