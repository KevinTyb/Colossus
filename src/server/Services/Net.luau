--!strict

--[[
    Creates the RemoteEvents listed in Shared.Net.Remotes, once, at server start.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local Net = {}

local folder: Folder? = nil
local events: { [string]: RemoteEvent } = {}

local EVENT_NAMES = {
    Remotes.StateChanged,
    Remotes.Notice,
    Remotes.Awakened,
    Remotes.LevelUp,
    Remotes.ClientReady,
    Remotes.CraftRequest,
    Remotes.Scan,
    Remotes.MarkSeen,
    Remotes.DialogueAsked,
    Remotes.SwapTool,
    Remotes.NodeCooldown,
    Remotes.Strike,
    Remotes.PlayerStruck,
    Remotes.Charge,
    Remotes.PlayerCharging,
    Remotes.XpOrbsDropped,
    Remotes.CollectXpOrb,
    Remotes.Dash,
    Remotes.Discovered,
    Remotes.EnemyFx,
    Remotes.BossEvent,
    Remotes.BossFx,
    Remotes.SkipBossScene,
}

function Net.start()
    if folder ~= nil then
        return
    end
    local created = Instance.new("Folder")
    created.Name = Remotes.FolderName
    for _, name in EVENT_NAMES do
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
