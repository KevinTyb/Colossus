--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cooldown = require(ReplicatedStorage.Shared.Util.CoolDown)

local NetworkingExercise = {}

local GATHER_COOLDOWN = 1
local GATHER_AMOUNT = 1

local balances: { [Player]: number } = {}
local lastGatherTimes: { [Player]: number } = {}

function NetworkingExercise.Start()
    local remotes = Instance.new("Folder")
    remotes.Name = "ExerciseRemotes"

    local gatherRequest = Instance.new("RemoteEvent")
    gatherRequest.Name = "GatherRequest"
    gatherRequest.Parent = remotes

    local gatherResponse = Instance.new("RemoteEvent")
    gatherResponse.Name = "GatherResponse"
    gatherResponse.Parent = remotes

    gatherRequest.OnServerEvent:Connect(function(player: Player, resource: unknown)
        local balance = balances[player] or 0

        -- Validate the requested resource.
        if resource ~= "Copper" then
            gatherResponse:FireClient(player, false, balance, "Invalid resource")
            return
        end

        -- Validate the gathering cooldown.
        local now = os.clock()
        local lastGather = lastGatherTimes[player]

        if not Cooldown.isReady(lastGather, now, GATHER_COOLDOWN) then
            gatherResponse:FireClient(player, false, balance, "Gathering too quickly")
            return
        end

        -- Update authoritative server state.
        lastGatherTimes[player] = now
        balance += GATHER_AMOUNT
        balances[player] = balance

        print("[Server] Awarded copper to " .. player.Name)

        gatherResponse:FireClient(player, true, balance, "Copper gathered")
    end)

    -- Clean up session data when players leave.
    Players.PlayerRemoving:Connect(function(player)
        balances[player] = nil
        lastGatherTimes[player] = nil
    end)

    remotes.Parent = ReplicatedStorage

    print("[Server] Networking exercise ready")
end

return NetworkingExercise
