--!strict

--[[
    Creates the RemoteEvents listed in Shared.Net.Remotes, once, at server start.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local Net = {}

local folder: Folder? = nil
local events: { [string]: RemoteEvent } = {}

function Net.start()
    if folder ~= nil then
        return
    end
    local created = Instance.new("Folder")
    created.Name = Remotes.FolderName
    -- Every name in the list, so a new one can't be forgotten here: a client waiting for a
    -- missing event never finishes starting, and never gets its data.
    for key, name in pairs(Remotes) do
        if key == "FolderName" then
            continue
        end
        local event = Instance.new("RemoteEvent")
        event.Name = name
        event.Parent = created
        events[name] = event
    end
    created.Parent = ReplicatedStorage
    folder = created
end

function Net.event(name: string): RemoteEvent
    local event: RemoteEvent? = events[name]
    if event == nil then
        error(`Remote event {name} does not exist. Did Net.start() run?`, 2)
    end
    return event
end

return Net
