--!strict

--[[
    "Remember" at the Restorer's Lodge in the Camp (Kevin's Lodge: "Rest, and remember"):
    a small list of the great moments this player has lived through, each played again
    on request. Purely local, and nothing in a replay changes the save or gives rewards.

    The prompt sits on the part tagged "LodgeMemories" (World/Greybox). It shows once
    there is something to remember: the Groundskeeper's awakening, the Guardian's, and
    the blade drinking the dark at level 10.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Colossi = require(Shared:WaitForChild("Config"):WaitForChild("Colossi"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Restoration = require(Shared:WaitForChild("Restoration"):WaitForChild("Restoration"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local BladeAwakening = require(script.Parent.BladeAwakening)
local Cinematic = require(script.Parent.Cinematic)
local ColossusController = require(script.Parent.ColossusController)
local Menu = require(script.Parent.Menu)
local StateController = require(script.Parent.StateController)

local TAG = "LodgeMemories"
local PROMPT_DISTANCE = 12
local CLOSE_DISTANCE = 22

type Memory = {
    title: string,
    icon: UiArt.SpriteName,
    line: string,
    -- Whether this player has lived it.
    lived: (state: any) -> boolean,
    play: () -> (),
}

local GK: Colossi.ColossusId = "Groundskeeper"
local GUARDIAN: Colossi.ColossusId = "Guardian"
local BLADE_FLAG: PlayerFlags.FlagId = "SeenBladeAwakening"

local MEMORIES: { Memory } = {
    {
        title = "The Groundskeeper wakes",
        icon = "IconGroundskeeperCore",
        line = "A lantern lit in the Grove, after a thousand years.",
        lived = function(state: any): boolean
            return Restoration.isAwakened(state.restoration, GK)
        end,
        play = function()
            ColossusController.replay(GK)
        end,
    },
    {
        title = "The blade drinks the dark",
        icon = "IconBlade",
        line = "It should have broken. It did not.",
        lived = function(state: any): boolean
            return state.flags[BLADE_FLAG] == true
        end,
        play = function()
            BladeAwakening.replay()
        end,
    },
    {
        title = "The Guardian wakes",
        icon = "IconGuardianCore",
        line = "The first of them, and the strongest, looks north.",
        lived = function(state: any): boolean
            return Restoration.isAwakened(state.restoration, GUARDIAN)
        end,
        play = function()
            ColossusController.replay(GUARDIAN)
        end,
    },
}

local MemoriesController = {}

local openAt: BasePart? = nil

local function livedMemories(): { Memory }
    local state = StateController.get()
    local lived: { Memory } = {}
    if state == nil then
        return lived
    end
    for _, memory in MEMORIES do
        if memory.lived(state) then
            table.insert(lived, memory)
        end
    end
    return lived
end

local menu: Menu.Menu

local function content(): Menu.Content
    local rows: { Menu.Row } = { { name = "Memories", isTitle = true } }
    local byId: { [string]: Memory } = {}
    for _, memory in livedMemories() do
        byId[memory.title] = memory
        table.insert(rows, { id = memory.title, name = memory.title, icon = memory.icon })
    end
    return {
        rows = rows,
        write = function(id: string, page: Menu.Paper)
            local memory: Memory? = byId[id]
            if memory ~= nil then
                page.portrait(memory.icon, memory.title, "")
                page.rule()
                page.body(memory.line)
                page.quiet("Sit a while by the Lodge fire, and live it again.")
            end
        end,
        foot = function(id: string, page: Menu.Paper)
            local memory: Memory? = byId[id]
            if memory ~= nil then
                page.button("Live it again", "Go", function()
                    menu.close()
                    if not Cinematic.isPlaying() then
                        memory.play()
                    end
                end)
            end
        end,
    }
end

menu = Menu.new("Memories", function(): { Menu.Tab }
    return { { id = "Memories", name = "Memories", icon = "IconGuide" } }
end, content)

local function setUp(instance: Instance)
    if not instance:IsA("BasePart") or instance:FindFirstChild("RememberPrompt") ~= nil then
        return
    end
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "RememberPrompt"
    prompt.ActionText = "Remember"
    prompt.ObjectText = "Restorer's Lodge"
    prompt.MaxActivationDistance = PROMPT_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.HoldDuration = 0
    prompt.Enabled = #livedMemories() > 0
    prompt.Parent = instance
    prompt.Triggered:Connect(function()
        openAt = instance
        menu.open()
    end)
end

local function refreshPrompts()
    local any = #livedMemories() > 0
    for _, instance in CollectionService:GetTagged(TAG) do
        local prompt = instance:FindFirstChild("RememberPrompt")
        if prompt ~= nil and prompt:IsA("ProximityPrompt") then
            prompt.Enabled = any
        end
    end
end

function MemoriesController.start()
    for _, instance in CollectionService:GetTagged(TAG) do
        setUp(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUp)
    StateController.subscribe(function()
        refreshPrompts()
    end)
    -- The list closes if the player walks away from the Lodge.
    RunService.Heartbeat:Connect(function()
        local at = openAt
        if at == nil or not menu.isOpen() then
            return
        end
        local character = Players.LocalPlayer.Character
        local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
        if root == nil or not root:IsA("BasePart") or (root.Position - at.Position).Magnitude > CLOSE_DISTANCE then
            openAt = nil
            menu.close()
        end
    end)
end

return MemoriesController
