--!strict

--[[
    Notices when a player first enters an area that has a "visited" flag (the Quarry,
    the Caverns, the Ruins) and saves it, which moves the objective tracker on.
    Checks every player once a second from the server's view of their character.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Areas = require(Shared.World.Areas)
local PlayerFlags = require(Shared.Config.PlayerFlags)

local PlayerDataService = require(script.Parent.PlayerDataService)

local CHECK_SECONDS = 1

local AreaService = {}

local function check(player: Player)
    local data = PlayerDataService.getData(player)
    local character = player.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if data == nil or root == nil or not root:IsA("BasePart") then
        return
    end
    local position = root.Position
    local area = Areas.at(position.X, position.Y, position.Z)
    local flag: PlayerFlags.FlagId? = if area ~= nil then area.visitFlag else nil
    if flag ~= nil and data.Flags[flag] ~= true then
        data.Flags[flag] = true
        PlayerDataService.replicate(player)
    end
end

function AreaService.start()
    task.spawn(function()
        while true do
            task.wait(CHECK_SECONDS)
            for _, player in Players:GetPlayers() do
                check(player)
            end
        end
    end)
end

return AreaService
