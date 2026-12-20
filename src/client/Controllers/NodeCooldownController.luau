--!strict

--[[
    Counts down a deposit's recharge on this player's Mine prompt ("Recharging 14s"),
    after the server says they mined it (Remotes.NodeCooldown). Each player has their
    own recharge per node, so this only changes the prompt on this screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"):WaitForChild("Remotes"))

local NodeCooldownController = {}

local readyAt: { [ProximityPrompt]: number } = {}

local function promptOf(node: Instance): ProximityPrompt?
    for _, child in node:GetChildren() do
        if child:IsA("ProximityPrompt") and child.ActionText ~= "" then
            return child
        end
    end
    return nil
end

local function countDown(prompt: ProximityPrompt, seconds: number)
    local original = prompt:GetAttribute("ReadyText")
    if type(original) ~= "string" then
        original = prompt.ActionText
        prompt:SetAttribute("ReadyText", original)
    end
    local untilTime = os.clock() + seconds
    readyAt[prompt] = untilTime
    task.spawn(function()
        while readyAt[prompt] == untilTime and prompt.Parent ~= nil do
            local left = math.ceil(untilTime - os.clock())
            if left <= 0 then
                break
            end
            prompt.ActionText = `Recharging {left}s`
            task.wait(0.25)
        end
        if readyAt[prompt] == untilTime then
            readyAt[prompt] = nil
            prompt.ActionText = original :: string
        end
    end)
end

function NodeCooldownController.start(remotes: Folder)
    local remote = remotes:WaitForChild(Remotes.NodeCooldown) :: RemoteEvent
    remote.OnClientEvent:Connect(function(node: any, seconds: any)
        if typeof(node) ~= "Instance" or type(seconds) ~= "number" then
            return
        end
        local prompt = promptOf(node)
        if prompt ~= nil then
            countDown(prompt, seconds)
        end
    end)
end

return NodeCooldownController
