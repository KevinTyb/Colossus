--!strict

--[[
    Once Echo is awake: a card, one time, with your new title and the three things it does for
    you (Config/EchoGifts). It waits for the scene to be over. The Journal keeps the same words.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoGifts = require(Shared:WaitForChild("Config"):WaitForChild("EchoGifts"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Titles = require(Shared:WaitForChild("Progression"):WaitForChild("Titles"))

local Cinematic = require(script.Parent.Cinematic)
local EchoCard = require(script.Parent.EchoCard)
local StateController = require(script.Parent.StateController)

local OWL_FLAG: PlayerFlags.FlagId = "EchoAwake"
local SEEN_FLAG: PlayerFlags.FlagId = "SeenEchoGifts"
-- The view has been yours again for this long (seconds).
local QUIET = 1.6
local STAYS = 14

local EchoGiftsCard = {}

local waiting = false

local function due(): boolean
    local state = StateController.get()
    return state ~= nil and state.flags[OWL_FLAG] == true and state.flags[SEEN_FLAG] ~= true
end

local function show(markSeen: RemoteEvent)
    local lines: { EchoCard.Line } = {}
    for _, gift in EchoGifts.all do
        table.insert(lines, { name = gift.name, text = gift.line })
    end
    markSeen:FireServer(SEEN_FLAG)
    EchoCard.show({
        heading = "Title earned",
        title = Titles.all[1].name,
        lines = lines,
        footer = "You can read this again in your Journal, under Echo.",
        handwritten = false,
        stays = STAYS,
        closed = nil,
    })
end

function EchoGiftsCard.start(remotes: Folder)
    local markSeen = remotes:WaitForChild(Remotes.MarkSeen) :: RemoteEvent
    StateController.subscribe(function()
        if waiting or not due() then
            return
        end
        waiting = true
        task.spawn(function()
            local quiet = 0
            while quiet < QUIET do
                quiet += task.wait(0.2)
                if Cinematic.isPlaying() or EchoCard.isOpen() then
                    quiet = 0
                end
            end
            -- (It may have been put back to sleep meanwhile, with a test switch.)
            if due() then
                show(markSeen)
            end
            -- The answer is on its way.
            task.wait(2)
            waiting = false
        end)
    end)
end

return EchoGiftsCard
