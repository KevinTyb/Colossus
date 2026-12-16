--!strict

--[[
    Holds the latest state the server sent and tells subscribers when it changes.
    The client never changes this state itself: it only displays it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"):WaitForChild("Remotes"))

type StateSnapshot = Remotes.StateSnapshot

local StateController = {}

local current: StateSnapshot? = nil
local subscribers: { (StateSnapshot) -> () } = {}

function StateController.start(remotes: Folder)
    local event = remotes:WaitForChild(Remotes.StateChanged) :: RemoteEvent
    event.OnClientEvent:Connect(function(snapshot: any)
        if type(snapshot) ~= "table" then
            return
        end
        current = snapshot :: StateSnapshot
        for _, callback in subscribers do
            task.spawn(callback, snapshot :: StateSnapshot)
        end
    end)
end

function StateController.get(): StateSnapshot?
    return current
end

-- Calls back now if state has arrived, and again on every change.
function StateController.subscribe(callback: (StateSnapshot) -> ())
    table.insert(subscribers, callback)
    if current ~= nil then
        task.spawn(callback, current)
    end
end

return StateController
