--!strict

--[[
    The Sealed Archive (M4 step 4).

    World tags (set by the world builder):
    - "ArchiveNode": a BasePart with a NodeId attribute (West, East or North). Its
      prompt places one Energy Conduit; all three powered opens the inner study.
    - "VaultSeal": the seal over the stair to the Warden's Vault. A strike that hits
      no enemy but lands within reach of it breaks it with the Empowered Blade.

    - "WardenVaultDoor": the Vault door at the top of the temple's spiral stair. Its
      prompt lets a player who has beaten the Gate Lion go in (Shared/World/Temple);
      anyone else is told the seal holds.

    Both are saved as flags per player (Shared/World/Archive); each client draws its
    own player's nodes, study door and seal (ArchiveController).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Archive = require(Shared.World.Archive)
local Temple = require(Shared.World.Temple)
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)

local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local PROMPT_DISTANCE = 12
local WARNING_SECONDS = 3

local ArchiveService = {}

local setUp: { [Instance]: boolean } = {}
local lastWarning: { [Player]: number } = {}

local function warnOnce(player: Player, text: string)
    local now = os.clock()
    local last = lastWarning[player]
    if last == nil or now - last >= WARNING_SECONDS then
        lastWarning[player] = now
        PlayerDataService.notify(player, text, "Warning")
    end
end

local function onPlace(player: Player, anchor: BasePart, node: Archive.NodeId)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, anchor) > PROMPT_DISTANCE then
        return
    end
    local result = Archive.placeConduit(data.Flags, data.Inventory, node)
    if result == "NotEnough" then
        warnOnce(player, "The node is dead. It needs an Energy Conduit (craft one at the Forge).")
        return
    elseif result == "AlreadyPowered" then
        return
    end
    local count = Archive.poweredCount(data.Flags)
    local total = #Archive.NodeIds
    PlayerDataService.notify(player, `The power node hums awake ({count}/{total})`, "Success")
    ProgressionService.award(player, data, Archive.NodeXp)
    if Archive.isStudyOpen(data.Flags) then
        PlayerDataService.notify(player, "Deep in the hall, the inner study unseals.", "Success")
        ProgressionService.award(player, data, Archive.StudyXp)
    end
    PlayerDataService.replicate(player)
end

local function setUpNode(instance: Instance)
    if setUp[instance] or not instance:IsA("BasePart") then
        return
    end
    local node = instance:GetAttribute("NodeId")
    if not Archive.isNodeId(node) then
        warn(`[ArchiveService] {instance:GetFullName()} has an unknown NodeId: {tostring(node)}`)
        return
    end
    setUp[instance] = true
    local prompt = Proximity.createPrompt(instance, "Place Energy Conduit", "Power Node", 1.2, PROMPT_DISTANCE)
    prompt.Name = "NodePrompt"
    prompt.Triggered:Connect(function(player: Player)
        onPlace(player, instance, node :: Archive.NodeId)
    end)
end

local VAULT_PROMPT_DISTANCE = 14

local function onEnterVault(player: Player, anchor: BasePart)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, anchor) > VAULT_PROMPT_DISTANCE then
        return
    end
    if not Temple.vaultDoorOpens(data.Flags) then
        warnOnce(player, Temple.VaultLockedNotice)
        return
    end
    -- The Warden's fight (the cutscene through the door, then the arena) is the next
    -- M4 step; until then the door only answers.
    warnOnce(player, Temple.VaultEnterNotice)
end

local function setUpVaultDoor(instance: Instance)
    if setUp[instance] or not instance:IsA("BasePart") then
        return
    end
    setUp[instance] = true
    local prompt = Proximity.createPrompt(instance, "Enter the Vault", "Warden's Vault", 0, VAULT_PROMPT_DISTANCE)
    prompt.Name = "VaultPrompt"
    prompt.Triggered:Connect(function(player: Player)
        onEnterVault(player, instance)
    end)
end

local function distanceToSeal(player: Player): number
    local nearest = math.huge
    for _, piece in CollectionService:GetTagged("VaultSeal") do
        if piece:IsA("BasePart") then
            nearest = math.min(nearest, Proximity.distanceTo(player, piece))
        end
    end
    return nearest
end

--[[
    Called by CombatService for a strike that hit no enemy. Returns true if the strike
    landed on the Vault seal.
]]
function ArchiveService.onStrike(player: Player, data: PlayerDataSchema.PlayerData): boolean
    local broken = data.Flags[Archive.SealFlag] == true
    if broken or distanceToSeal(player) > Archive.SealReach then
        return false
    end
    local result = Archive.strikeSeal(data.GauntletTier, broken)
    if result == "TooWeak" then
        warnOnce(player, "The seal flares magenta and throws the blow back. Only an Empowered Blade can break it.")
        return true
    elseif result == "Broken" then
        data.Flags[Archive.SealFlag] = true
        PlayerDataService.notify(player, "The seal shatters. A stair leads down into the dark.", "Success")
        ProgressionService.award(player, data, Archive.SealXp)
        PlayerDataService.replicate(player)
        return true
    end
    return false
end

local function watchTag(tag: string, callback: (Instance) -> ())
    for _, instance in CollectionService:GetTagged(tag) do
        callback(instance)
    end
    CollectionService:GetInstanceAddedSignal(tag):Connect(callback)
end

function ArchiveService.start()
    watchTag("ArchiveNode", setUpNode)
    watchTag("WardenVaultDoor", setUpVaultDoor)
    Players.PlayerRemoving:Connect(function(player: Player)
        lastWarning[player] = nil
    end)
end

return ArchiveService
