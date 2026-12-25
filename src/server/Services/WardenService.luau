--!strict

--[[
    The Warden's Vault (M4, docs 15-Warden.md): the way in through the door at the top
    of the temple's spiral stair, the field beyond it (World/WardenArenaBuild), and the
    way back out.

    Going through the door fades the player's screen to black (Remotes.WardenVault),
    moves them, and tells their client they've arrived, which plays the intro. Nobody
    can fall off the field: whoever gets past its unseen walls is put back.

    The storm over the field grows with the fight: this runs its flashes
    (Shared/World/WardenArena works them out from the phase and his health) and tells
    everyone on the field about each a moment before it comes (Remotes.WardenFlash).

    The fight itself is WardenFightService, which shuts the door out while he fights.

    Studio aids (Workspace attributes):
    - TestWardenArena: tick it to go straight in; it unticks itself.
    - TestWardenProgress: how far the fight has gone, 0 to 1. 0 is the still dark, up to
      0.5 is phase 1 with the sky stirring, 0.5 on is phase 2's storm, 1 its height.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Net.Remotes)
local WardenArena = require(Shared.World.WardenArena)
local WardenScenes = require(Shared.Config.WardenScenes)

local Net = require(script.Parent.Net)
local Proximity = require(script.Parent.Proximity)

-- The screen is black by now, so the move is never seen.
local FADE_SECONDS = WardenScenes.fade.out + 0.15
-- How long to wait for the ground at the other end to be sent (with streaming on).
local STREAM_SECONDS = 4
local EXIT_DISTANCE = 14
local WATCH_SECONDS = 0.5
-- How far past the field's walls, or under its floor, before a player is put back.
local LEAVE_MARGIN = 6
-- A flash is announced this long before it comes, so it reaches every screen in time.
local FLASH_LEAD = 0.35
-- How often a still sky is checked again.
local STILL_SECONDS = 0.5

local WardenService = {}

local travelling: { [Player]: boolean } = {}
-- The door out, and whether it may be used now.
local exits: { ProximityPrompt } = {}
local exitOpen = true
-- Who the whole field has been sent to.
local fieldSentTo: { [Player]: boolean } = {}

local function tagged(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

-- With streaming on, the far fingers would come and go: whoever is on the field is sent
-- all of it, and it is taken back once they've left.
local function sendField(player: Player, send: boolean)
    if (fieldSentTo[player] == true) == send then
        return
    end
    if send then
        fieldSentTo[player] = true
    else
        fieldSentTo[player] = nil
    end
    for _, field in CollectionService:GetTagged("WardenField") do
        if field:IsA("Model") then
            if send then
                field:AddPersistentPlayer(player)
            else
                field:RemovePersistentPlayer(player)
            end
        end
    end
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
    sendField(player, true)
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
    prompt.Enabled = exitOpen
    table.insert(exits, prompt)
    prompt.Triggered:Connect(function(player: Player)
        if exitOpen and Proximity.distanceTo(player, instance) <= EXIT_DISTANCE then
            WardenService.leave(player)
        end
    end)
end

-- The door out is shut while he fights.
function WardenService.setExitOpen(open: boolean)
    exitOpen = open
    for _, prompt in exits do
        prompt.Enabled = open
    end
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
            sendField(player, false)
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

-- The fight as the storm follows it: his phase, and the share of that phase's health he
-- has left.
local phase = 1
local health = 1
local flashIndex = 0
-- No flash comes while a cutscene has the sky.
local still = false

-- Called as the fight goes on. A new phase starts its own run of flashes at once: from
-- the first glimpses, or past them if everything has been `seen` already.
function WardenService.setFight(newPhase: number, healthLeft: number, seen: boolean?)
    if newPhase ~= phase then
        phase = newPhase
        flashIndex = if seen then WardenArena.Opening else 0
    end
    health = healthLeft
    local box = tagged("WardenArena")
    if box ~= nil then
        box:SetAttribute("Phase", phase)
        box:SetAttribute("Fury", WardenArena.fury(phase, health))
    end
end

-- The storm holds its breath while a scene has the field: no wind and no flashes, until
-- it's told to go on. With `raging` only the flashes stop, and the dark stays phase 2's.
function WardenService.setStill(quiet: boolean, raging: boolean?)
    still = quiet
    local box = tagged("WardenArena")
    if quiet and box ~= nil then
        WardenService.setFight(if raging then 2 else 1, 0)
        if not raging then
            box:SetAttribute("Fury", 0)
        end
    end
end

local function playersOnField(): { Player }
    local found: { Player } = {}
    for _, player in Players:GetPlayers() do
        local root = livingRoot(player)
        if root ~= nil and WardenArena.contains(root.Position.X, root.Position.Y, root.Position.Z) then
            table.insert(found, player)
        end
    end
    return found
end

local function runStorm()
    local event = Net.event(Remotes.WardenFlash)
    local lastAt = 0
    while true do
        local watching = playersOnField()
        if #watching == 0 then
            -- An empty field: the storm shows itself from the start next time.
            flashIndex = 0
        end
        local flash = if #watching > 0 and not still then WardenArena.flashFor(phase, health, flashIndex + 1) else nil
        -- However the fight jumps about, two flashes never come close together.
        local since = os.clock() - lastAt
        if flash == nil or since < WardenArena.GapLeast then
            task.wait(math.min(STILL_SECONDS, math.max(WardenArena.GapLeast - since, 0.05)))
            continue
        end
        flashIndex = flash.index
        lastAt = os.clock()
        local at = workspace:GetServerTimeNow() + FLASH_LEAD
        for _, player in watching do
            event:FireClient(player, flash, at)
        end
        -- Until the next one, or a new phase.
        local current = phase
        local deadline = os.clock() + flash.gap
        while os.clock() < deadline and phase == current do
            task.wait(0.1)
        end
    end
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    local ENTER, PROGRESS = "TestWardenArena", "TestWardenProgress"
    -- Both are there to change from the start.
    if workspace:GetAttribute(ENTER) == nil then
        workspace:SetAttribute(ENTER, false)
    end
    if workspace:GetAttribute(PROGRESS) == nil then
        workspace:SetAttribute(PROGRESS, 0)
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
    local function follow()
        if still then
            return
        end
        local value = workspace:GetAttribute(PROGRESS)
        local progress = if type(value) == "number" then math.clamp(value, 0, 1) else 0
        if progress < 0.5 then
            WardenService.setFight(1, 1 - progress * 2)
        else
            WardenService.setFight(2, 1 - (progress - 0.5) * 2)
        end
    end
    workspace:GetAttributeChangedSignal(PROGRESS):Connect(follow)
    follow()
end

function WardenService.start()
    for _, instance in CollectionService:GetTagged("WardenExit") do
        setUpExit(instance)
    end
    CollectionService:GetInstanceAddedSignal("WardenExit"):Connect(setUpExit)
    Players.PlayerRemoving:Connect(function(player: Player)
        travelling[player] = nil
        fieldSentTo[player] = nil
    end)
    task.spawn(function()
        while true do
            task.wait(WATCH_SECONDS)
            keepInside()
        end
    end)
    task.spawn(runStorm)
    watchStudioAids()
end

return WardenService
