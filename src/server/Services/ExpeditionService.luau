--!strict

--[[
    The expeditions (rules: Shared/Expeditions/ExpeditionBoard, jobs: Config/Expeditions).

    Players take a job at the Salvager's counter (tagged "ExpeditionGiver", World/SalvagerBoat),
    do it in the valley and are paid at the counter. Here every step is checked again: that they
    stand at the counter, or at the piece or the pylon, that it belongs to the job they have, and that they carry what it costs. The
    machines are counted by the EnemyService.

    Studio aids (Workspace attributes):
    - TestExpeditionDay: a number of days to look ahead, so 1 is what he has tomorrow. The
      Guardian's daily gift goes by it too.
    - TestExpeditionsDone: tick it to have every job you took finished at once, ready to be
      paid. It unticks itself.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Areas = require(Shared.World.Areas)
local Enemies = require(Shared.Config.Enemies)
local ExpeditionBoard = require(Shared.Expeditions.ExpeditionBoard)
local Expeditions = require(Shared.Config.Expeditions)
local Inventory = require(Shared.Inventory.Inventory)
local Items = require(Shared.Config.Items)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Remotes = require(Shared.Net.Remotes)

local EnemyService = require(script.Parent.EnemyService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

type TemplateId = Expeditions.TemplateId
type PlayerData = PlayerDataSchema.PlayerData

-- A little more than the prompts allow, for a slow connection; and a piece may lie a little
-- way from its place (client ExpeditionPieces).
local SLACK, MOVED = 8, 10
-- Fastest a player can ask for something. Honest presses are far slower than this.
local MIN_SECONDS_BETWEEN_REQUESTS = 0.15
local DAY_AID, DONE_AID = "TestExpeditionDay", "TestExpeditionsDone"

local ExpeditionService = {}

local lastRequest: { [Player]: number } = {}

-- The day it is, for everything that turns with the days (with the Studio aid above).
function ExpeditionService.today(): number
    local extra = workspace:GetAttribute(DAY_AID)
    return ExpeditionBoard.dayAt(os.time(), if type(extra) == "number" then extra else 0)
end
local today = ExpeditionService.today

-- Whether they stand at the Salvager's counter.
function ExpeditionService.atCounter(player: Player): boolean
    for _, counter in CollectionService:GetTagged("ExpeditionGiver") do
        if counter:IsA("BasePart") and Proximity.distanceTo(player, counter) <= Expeditions.GiverReach + SLACK then
            return true
        end
    end
    return false
end

local atCounter = ExpeditionService.atCounter

local function atSpot(player: Player, job: Expeditions.Job, spot: number): boolean
    if job.template == "Restore" then
        for _, pylon in CollectionService:GetTagged("NetworkPylon") do
            local solid = if pylon:IsA("Model") then pylon.PrimaryPart else nil
            if solid ~= nil and pylon:GetAttribute("Area") == job.area and pylon:GetAttribute("Spot") == spot then
                return Proximity.distanceTo(player, solid) <= Expeditions.PylonReach + SLACK
            end
        end
        return false
    end
    local set = Expeditions.spotsOf(job)
    local place = if set ~= nil then set.spots[spot] else nil
    local character = player.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if set == nil or place == nil or root == nil or not root:IsA("BasePart") then
        return false
    end
    if humanoid == nil or humanoid.Health <= 0 then
        return false
    end
    local away = root.Position - Vector3.new(set.x + place.x, set.y, set.z + place.z)
    return away.Magnitude <= Expeditions.PieceReach + SLACK + MOVED
end

-- Says how far a job is, after something counted for it.
local function tell(player: Player, data: PlayerData, id: TemplateId)
    local view = ExpeditionBoard.view(data.Expeditions, id, today())
    if view.status == "Ready" then
        local title = Expeditions.template(id).title
        PlayerDataService.notify(player, `{title} is done. The Salvager has your pay`, "Success")
    else
        local counted = Expeditions.counted(view.job)
        PlayerDataService.notify(player, `{counted}: {view.count} of {view.job.amount}`, "Info")
    end
end

local function take(player: Player, data: PlayerData, id: TemplateId)
    if atCounter(player) and ExpeditionBoard.take(data.Expeditions, id, today()) then
        local view = ExpeditionBoard.view(data.Expeditions, id, today())
        PlayerDataService.notify(
            player,
            `{Expeditions.template(id).title}: {Areas.get(view.job.area).displayName}`,
            "Success"
        )
        PlayerDataService.replicate(player)
    end
end

-- The pay: tokens, materials (as many as fit) and XP. Never any more for having Echo.
local function hand(player: Player, data: PlayerData, id: TemplateId)
    local job = if atCounter(player) then ExpeditionBoard.hand(data.Expeditions, id, today()) else nil
    if job == nil then
        return
    end
    local capacity = PlayerDataService.getCapacity(player)
    for _, item: Items.ItemId in Items.order do
        local amount: number? = job.pay.items[item]
        if amount ~= nil and Inventory.add(data.Inventory, item, amount, capacity) < amount then
            PlayerDataService.notify(player, `Your {Items.get(item).displayName} storage is full`, "Warning")
        end
    end
    local tokens = job.pay.tokens
    PlayerDataService.notify(player, `+{tokens} expedition token{if tokens == 1 then "" else "s"}`, "Success")
    ProgressionService.award(player, data, job.pay.xp)
    PlayerDataService.replicate(player)
end

local function onSpot(player: Player, data: PlayerData, id: TemplateId, spot: unknown)
    if type(spot) ~= "number" or not ExpeditionBoard.isOpen(data.Expeditions, id, spot, today()) then
        return
    end
    local job = ExpeditionBoard.view(data.Expeditions, id, today()).job
    if not atSpot(player, job, spot) then
        return
    end
    local cost = job.cost
    if cost ~= nil then
        if not Inventory.canAfford(data.Inventory, cost) then
            PlayerDataService.notify(player, `A pylon takes {Expeditions.describeCost(job)}`, "Warning")
            return
        end
        Inventory.spend(data.Inventory, cost)
    end
    ExpeditionBoard.complete(data.Expeditions, id, spot, today())
    tell(player, data, id)
    PlayerDataService.replicate(player)
end

local function onRequest(player: Player, action: unknown, template: unknown, spot: unknown)
    local now = os.clock()
    local last = lastRequest[player]
    if last ~= nil and now - last < MIN_SECONDS_BETWEEN_REQUESTS then
        return
    end
    lastRequest[player] = now
    local data = PlayerDataService.getData(player)
    if data == nil or not Expeditions.isTemplateId(template) or not ExpeditionBoard.isUnlocked(data.Restoration) then
        return
    end
    local id: TemplateId = template :: any
    if action == "Take" then
        take(player, data, id)
    elseif action == "Hand" then
        hand(player, data, id)
    elseif action == "Spot" then
        onSpot(player, data, id, spot)
    end
end

local function finishAll(player: Player)
    local data = PlayerDataService.getData(player)
    if data == nil then
        return
    end
    for _, id: TemplateId in Expeditions.order do
        local view = ExpeditionBoard.view(data.Expeditions, id, today())
        if view.status ~= "Taken" then
            continue
        end
        local enemy: Enemies.EnemyTypeId? = view.job.enemy
        for _ = view.count + 1, view.job.amount do
            if enemy ~= nil then
                ExpeditionBoard.defeated(data.Expeditions, enemy, view.job.area, today())
            end
        end
        for _, spot in ExpeditionBoard.spotsOn(view.job, view.day) do
            ExpeditionBoard.complete(data.Expeditions, id, spot, today())
        end
        tell(player, data, id)
    end
    PlayerDataService.replicate(player)
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    if workspace:GetAttribute(DAY_AID) == nil then
        workspace:SetAttribute(DAY_AID, 0)
    end
    if workspace:GetAttribute(DONE_AID) == nil then
        workspace:SetAttribute(DONE_AID, false)
    end
    workspace:GetAttributeChangedSignal(DONE_AID):Connect(function()
        if workspace:GetAttribute(DONE_AID) == true then
            workspace:SetAttribute(DONE_AID, false)
            for _, player in Players:GetPlayers() do
                finishAll(player)
            end
        end
    end)
end

function ExpeditionService.start()
    Net.event(Remotes.Expedition).OnServerEvent:Connect(onRequest)
    EnemyService.onDefeated(function(player, data, enemy, cameFrom)
        local area = Areas.at(cameFrom.X, cameFrom.Y, cameFrom.Z)
        local place: Areas.AreaId? = if area ~= nil then area.id else nil
        if ExpeditionBoard.defeated(data.Expeditions, enemy, place, today()) then
            tell(player, data, "Purge")
        end
    end)
    Players.PlayerRemoving:Connect(function(player: Player)
        lastRequest[player] = nil
    end)
    watchStudioAids()
end

return ExpeditionService
