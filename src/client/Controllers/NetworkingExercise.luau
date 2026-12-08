--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local NetworkingExercise = {}

function NetworkingExercise.Start()
    local remotes = ReplicatedStorage:WaitForChild("ExerciseRemotes")

    local gatherRequest = remotes:WaitForChild("GatherRequest")

    local gatherResponse = remotes:WaitForChild("GatherResponse")

    assert(gatherRequest:IsA("RemoteEvent"))
    assert(gatherResponse:IsA("RemoteEvent"))

    gatherResponse.OnClientEvent:Connect(function(success: boolean, balance: number, message: string)
        if success then
            print("[Client] " .. message)
        else
            warn("[Client] " .. message)
        end

        print("[Client] Copper balance: " .. balance)
    end)

    UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then
            return
        end

        if input.KeyCode == Enum.KeyCode.G then
            gatherRequest:FireServer("Copper")
        end

        if input.KeyCode == Enum.KeyCode.H then
            gatherRequest:FireServer("InvalidResource")
        end
    end)

    print("[Client] Press G to gather copper")
    print("[Client] Press H to test an invalid request")
end

return NetworkingExercise
