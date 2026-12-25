--!strict

--[[
    The Warden's Vault (M4, docs 15-Warden.md): the way in through the door at the top
    of the temple's spiral stair, the field beyond it (World/WardenArenaBuild), and the
    way back out.

    Going through the door fades the player's screen to black (Remotes.WardenVault),
    moves them, and tells their client they've arrived, which plays the intro. Nobody
    can fall off the field: whoever gets past its unseen walls is put back.

    The fight itself is the next step; for now the door out is always open.

    Studio aids (tick them on Workspace's attributes, or add them as bools):
    - TestWardenArena: takes everyone straight in; it unticks itself.
    - TestWardenStorm: the storm of phase 2, on while it is ticked.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Net.Remotes)
local WardenArena = require(Shared.World.WardenArena)

local Net = require(script.Parent.Net)
local Proximity = require(script.Parent.Proximity)

-- The screen is black by now, so the move is never seen.
local FADE_SECONDS = 0.9
-- How long to wait for the ground at the other end to be sent (with streaming on).
local STREAM_SECONDS = 4
local EXIT_DISTANCE = 14
local WATCH_SECONDS = 0.5
-- How far past the field's walls, or under its floor, before a player is put back.
local LEAVE_MARGIN = 6

local WardenService = {}

local travelling: { [Player]: boolean } = {}

local function tagged(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

local function livingRoot(player: Player): BasePart?
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil
    end
    return root
end

-- Moves the player behind a black screen: `leaving` and `arrived` are what their client
-- is told before and after.
local function travel(player: Player, destination: CFrame, leaving: string, arrived: string)
    if travelling[player] then
        return
    end
    travelling[player] = true
    local event = Net.event(Remotes.WardenVault)
    event:FireClient(player, leaving)
    task.delay(FADE_SECONDS, function()
        pcall(function()
            player:RequestStreamAroundAsync(destination.Position, STREAM_SECONDS)
        end)
        travelling[player] = nil
        if player.Parent == nil then
            return
        end
        local character = player.Character
        if livingRoot(player) == nil or character == nil then
            -- They fell while the screen went black: they wake at the Camp.
            event:FireClient(player, "Left")
            return
        end
        character:PivotTo(destination)
        event:FireClient(player, arrived)
    end)
end

-- Through the Vault door, onto the field (ArchiveService has checked they may).
function WardenService.enter(player: Player)
    local entry = tagged("WardenEntry")
    if entry == nil then
        return
    end
    -- Side by side, so two players never arrive in the same spot.
    local side = (player.UserId % 5 - 2) * 3
    travel(player, entry.CFrame * CFrame.new(side, 0, 0), "Enter", "Arrived")
end

-- Back out, to the chamber in front of the Vault door.
function WardenService.leave(player: Player)
    local door = tagged("WardenVaultDoor")
    if door == nil then
        -- No temple in this place (its kit isn't imported): back to the Camp.
        Net.event(Remotes.WardenVault):FireClient(player, "Left")
        player:LoadCharacterAsync()
        return
    end
    travel(player, door.CFrame * CFrame.new(0, 0, -5), "Leave", "Left")
end

local function setUpExit(instance: Instance)
    if not instance:IsA("BasePart") then
        return
    end
    local prompt = Proximity.createPrompt(instance, "Leave the Vault", "The Vault door", 0, EXIT_DISTANCE)
    prompt.Name = "WardenExitPrompt"
    prompt.Triggered:Connect(function(player: Player)
        if Proximity.distanceTo(player, instance) <= EXIT_DISTANCE then
            WardenService.leave(player)
        end
    end)
end

-- Anyone on the field who has slipped past its walls or under its floor is put back at
-- the nearest spot inside.
local function keepInside()
    local box = tagged("WardenArena")
    if box == nil then
        return
    end
    for _, player in Players:GetPlayers() do
        local root = livingRoot(player)
        local character = player.Character
        if root == nil or character == nil or travelling[player] then
            continue
        end
        local position = root.Position
        if not WardenArena.contains(position.X, position.Y, position.Z) then
            continue
        end
        local p = box.CFrame:PointToObjectSpace(position)
        local half = box.Size / 2
        local out = math.abs(p.X) > half.X + LEAVE_MARGIN
            or math.abs(p.Z) > half.Z + LEAVE_MARGIN
            or p.Y < -half.Y - LEAVE_MARGIN
        if out then
            local x = math.clamp(p.X, -half.X + 8, half.X - 8)
            local z = math.clamp(p.Z, -half.Z + 12, half.Z - 12)
            local back = box.CFrame:PointToWorldSpace(Vector3.new(x, -half.Y + 4, z))
            root.AssemblyLinearVelocity = Vector3.zero
            character:PivotTo(CFrame.new(back) * root.CFrame.Rotation)
        end
    end
end

-- The storm of phase 2, on or off for everyone on the field.
function WardenService.setStorm(on: boolean)
    local box = tagged("WardenArena")
    if box == nil then
        return
    end
    box:SetAttribute("StormAt", if on then workspace:GetServerTimeNow() else nil)
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    local ENTER, STORM = "TestWardenArena", "TestWardenStorm"
    -- Both are there to tick from the start.
    for _, name in { ENTER, STORM } do
        if workspace:GetAttribute(name) == nil then
            workspace:SetAttribute(name, false)
        end
    end
    workspace:GetAttributeChangedSignal(ENTER):Connect(function()
        if workspace:GetAttribute(ENTER) ~= true then
            return
        end
        workspace:SetAttribute(ENTER, false)
        for _, player in Players:GetPlayers() do
            WardenService.enter(player)
        end
    end)
    workspace:GetAttributeChangedSignal(STORM):Connect(function()
        WardenService.setStorm(workspace:GetAttribute(STORM) == true)
    end)
end

function WardenService.start()
    for _, instance in CollectionService:GetTagged("WardenExit") do
        setUpExit(instance)
    end
    CollectionService:GetInstanceAddedSignal("WardenExit"):Connect(setUpExit)
    Players.PlayerRemoving:Connect(function(player: Player)
        travelling[player] = nil
    end)
    task.spawn(function()
        while true do
            task.wait(WATCH_SECONDS)
            keepInside()
        end
    end)
    watchStudioAids()
end

return WardenService
