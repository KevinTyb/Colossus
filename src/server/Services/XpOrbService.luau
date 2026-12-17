--!strict

--[[
    Keeps each player's XP orbs and checks every pickup.

    `drop` makes orbs at a spot for one player and tells only that player's client,
    which draws them and floats them in once the player is close. The client then asks
    to collect each orb by id; the server checks owner, distance and age before awarding.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Net.Remotes)
local XpOrbs = require(Shared.Combat.XpOrbs)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)

local XpOrbService = {}

local orbs: { [number]: XpOrbs.Orb } = {}
local nextId = 0

function XpOrbService.drop(player: Player, position: Vector3, xp: number)
    local now = os.clock()
    local sent: { Remotes.XpOrbPayload } = {}
    for _, value in XpOrbs.split(xp) do
        nextId += 1
        orbs[nextId] = {
            id = nextId,
            owner = player.UserId,
            value = value,
            position = { x = position.X, y = position.Y, z = position.Z },
            expiresAt = now + XpOrbs.LifetimeSeconds,
        }
        table.insert(sent, { id = nextId, value = value, x = position.X, y = position.Y, z = position.Z })
    end
    if #sent > 0 then
        Net.event(Remotes.XpOrbsDropped):FireClient(player, sent)
    end
end

local function onCollect(player: Player, orbId: unknown)
    if type(orbId) ~= "number" then
        return
    end
    local orb = orbs[orbId]
    local data = PlayerDataService.getData(player)
    local character = player.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if orb == nil or data == nil or root == nil or not root:IsA("BasePart") then
        return
    end
    local position = Vector3.new(orb.position.x, orb.position.y, orb.position.z)
    local distance = (root.Position - position).Magnitude
    local ok = XpOrbs.canCollect(orb, player.UserId, distance, os.clock())
    if not ok then
        return
    end
    orbs[orbId] = nil
    ProgressionService.award(player, data, orb.value)
    PlayerDataService.replicate(player)
end

function XpOrbService.start()
    Net.event(Remotes.CollectXpOrb).OnServerEvent:Connect(onCollect)
    Players.PlayerRemoving:Connect(function(player: Player)
        for id, orb in orbs do
            if orb.owner == player.UserId then
                orbs[id] = nil
            end
        end
    end)
    -- Clear faded orbs now and then.
    task.spawn(function()
        while true do
            task.wait(30)
            local now = os.clock()
            for id, orb in orbs do
                if now >= orb.expiresAt then
                    orbs[id] = nil
                end
            end
        end
    end)
end

return XpOrbService
