--!strict

--[[
    The server side of the scanner: reveals hidden deposits near the player.

    The client draws the scan itself (highlights and info cards). It only tells the
    server that it scanned; the server measures distance from the player's own
    character, so a client can't reveal deposits from across the map.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PlayerFlags = require(Shared.Config.PlayerFlags)
local Remotes = require(Shared.Net.Remotes)
local ResourceNodes = require(Shared.Config.ResourceNodes)
local ScannerConfig = require(Shared.Config.ScannerConfig)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local ScannerService = {}

local lastScan: { [Player]: number } = {}

local function onScan(player: Player)
    local now = os.clock()
    local last = lastScan[player]
    if last ~= nil and now - last < ScannerConfig.ServerCooldownSeconds then
        return
    end
    lastScan[player] = now

    local data = PlayerDataService.getData(player)
    if data == nil then
        return
    end

    local revealed = false
    for _, node in CollectionService:GetTagged("ResourceNode") do
        local flag = node:GetAttribute("RevealFlag")
        if
            node:IsA("BasePart")
            and PlayerFlags.isFlagId(flag)
            and data.Flags[flag :: PlayerFlags.FlagId] ~= true
            and Proximity.distanceTo(player, node) <= ScannerConfig.Radius
        then
            data.Flags[flag :: PlayerFlags.FlagId] = true
            revealed = true
            local nodeType = node:GetAttribute("NodeType")
            local name = if ResourceNodes.isNodeTypeId(nodeType)
                then ResourceNodes.get(nodeType :: ResourceNodes.NodeTypeId).displayName
                else "deposit"
            PlayerDataService.notify(player, `Scanner found a hidden {name}!`, "Success")
            ProgressionService.award(player, data, ScannerConfig.RevealXp)
        end
    end
    if revealed then
        PlayerDataService.replicate(player)
    end
end

function ScannerService.start()
    Net.event(Remotes.Scan).OnServerEvent:Connect(onScan)
    Players.PlayerRemoving:Connect(function(player: Player)
        lastScan[player] = nil
    end)
end

return ScannerService
