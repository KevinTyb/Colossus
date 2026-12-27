--!strict

--[[
    Keeps the dungeon's boards (Shared/Dungeon/DungeonBoard): writes down how far a run came, and
    reads the ten best of the week for the stone in the Camp. A run that is slower or shorter
    than one the player has there already changes nothing.

    Studio has boards of its own, so trying things out never gets onto the real ones. It needs
    Game Settings > Security > Enable Studio Access to API Services, and shows none without it.
]]

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage.Shared
local DungeonBoard = require(Shared.Dungeon.DungeonBoard)
local WeeklyGoods = require(Shared.Expeditions.WeeklyGoods)

local ExpeditionService = require(script.Parent.ExpeditionService)

local TAG = "DungeonStone"
-- The stone is read again so often, and a moment after somebody here got onto it.
local READ_EVERY, AFTER_A_RUN = 90, 3

local DungeonBoards = {}

-- Everybody whose name has been looked up.
local names: { [number]: string } = {}
local isReading = false

local function storeName(name: string): string
    return if RunService:IsStudio() then `Studio{name}` else name
end

local function week(): number
    return WeeklyGoods.weekOf(ExpeditionService.today())
end

local function weekStore(): OrderedDataStore
    return DataStoreService:GetOrderedDataStore(storeName(DungeonBoard.Week), `{week()}`)
end

-- Writes it only where it is better than what is there. (Nil leaves the store as it is.)
local function raise(store: OrderedDataStore, player: Player, value: number)
    store:UpdateAsync(`{player.UserId}`, function(old: any)
        return (if type(old) == "number" and old >= value then nil else value) :: any
    end)
end

local function lookUp(ids: { number })
    local missing: { number } = {}
    for _, id in ids do
        if names[id] == nil then
            table.insert(missing, id)
        end
    end
    if #missing == 0 then
        return
    end
    for _, info in UserService:GetUserInfosByUserIdsAsync(missing) :: { any } do
        names[info.Id] = info.DisplayName
    end
end

local function readWeek()
    if isReading or #CollectionService:GetTagged(TAG) == 0 then
        return
    end
    isReading = true
    local ok, err = pcall(function(): string?
        local page = weekStore():GetSortedAsync(false, DungeonBoard.Places):GetCurrentPage() :: { any }
        local ids: { number } = {}
        for _, entry in page do
            table.insert(ids, tonumber(entry.key) or 0)
        end
        lookUp(ids)
        local entries: { DungeonBoard.Entry } = {}
        for i, entry in page do
            local rooms, seconds = DungeonBoard.read(entry.value)
            table.insert(entries, { name = names[ids[i]] or "Somebody", rooms = rooms, seconds = seconds })
        end
        local text = DungeonBoard.write(entries)
        for _, stone in CollectionService:GetTagged(TAG) do
            stone:SetAttribute(DungeonBoard.Attribute, text)
        end
        return nil
    end)
    isReading = false
    if not ok and not RunService:IsStudio() then
        warn(`[DungeonBoards] The week's board can't be read: {err}`)
    end
end

-- How far this player's run came. Returns at once.
function DungeonBoards.record(player: Player, rooms: number, seconds: number)
    if rooms <= 0 then
        return
    end
    task.spawn(function()
        local ok, err = pcall(function(): string?
            raise(weekStore(), player, DungeonBoard.score(rooms, seconds))
            raise(DataStoreService:GetOrderedDataStore(storeName(DungeonBoard.Ever)), player, rooms)
            return nil
        end)
        if not ok then
            if not RunService:IsStudio() then
                warn(`[DungeonBoards] {player.Name}'s run can't be written down: {err}`)
            end
            return
        end
        task.wait(AFTER_A_RUN)
        readWeek()
    end)
end

function DungeonBoards.start()
    task.spawn(function()
        while true do
            readWeek()
            task.wait(READ_EVERY)
        end
    end)
end

return DungeonBoards
