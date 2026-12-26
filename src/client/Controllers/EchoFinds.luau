--!strict

--[[
    Echo's ability "Ancient Resonance" (GDD v2): it feels what is still hidden near you, and
    tells you which way. When it does is World/EchoSense; what it does is EchoFollow.feel.

    What there is to feel: discoveries that aren't in your Journal, hidden seams your scanner
    has not found, old writing you have not read, and the lost pieces an expedition is after. Nothing in another world than you: from
    the valley it doesn't feel what lies in the caves under it, and the other way round.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local Discoveries = require(Shared:WaitForChild("Config"):WaitForChild("Discoveries"))
local EchoSense = require(Shared:WaitForChild("World"):WaitForChild("EchoSense"))
local Journal = require(Shared:WaitForChild("Discoveries"):WaitForChild("Journal"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ResourceNodes = require(Shared:WaitForChild("Config"):WaitForChild("ResourceNodes"))
local Writings = require(Shared:WaitForChild("Config"):WaitForChild("Writings"))

local Cinematic = require(script.Parent.Cinematic)
local EchoFollow = require(script.Parent.EchoFollow)
local StateController = require(script.Parent.StateController)
local WritingController = require(script.Parent.WritingController)

local LOOKS_EVERY = 0.5
local OWL_FLAG: PlayerFlags.FlagId = "EchoAwake"

local EchoFinds = {}

type State = Remotes.StateSnapshot

-- Whether this is still hidden from the player: where it is, and what it is called (the same
-- each time, though the part itself may leave this screen and come back).
type Find = (part: BasePart, state: State) -> (Vector3?, string)

local hidden: { [string]: Find } = {
    Discovery = function(part: BasePart, state: State): (Vector3?, string)
        local id = part:GetAttribute("DiscoveryId")
        if not Discoveries.isDiscoveryId(id) or Journal.has(state.discoveries, id :: Discoveries.DiscoveryId) then
            return nil, ""
        end
        return part.Position, id :: string
    end,
    ResourceNode = function(part: BasePart, state: State): (Vector3?, string)
        local flag, kind = part:GetAttribute("RevealFlag"), part:GetAttribute("NodeType")
        if not PlayerFlags.isFlagId(flag) or not ResourceNodes.isNodeTypeId(kind) then
            return nil, ""
        end
        local level = ResourceNodes.get(kind :: ResourceNodes.NodeTypeId).revealLevel
        if state.flags[flag :: PlayerFlags.FlagId] == true or Progression.levelForXp(state.xp) < level then
            return nil, ""
        end
        return part.Position, flag :: string
    end,
    -- (Only the pieces of the job they have are there at all: ExpeditionPieces.)
    ExpeditionPiece = function(part: BasePart, _state: State): (Vector3?, string)
        return part.Position, if part.Parent ~= nil then part.Parent.Name else ""
    end,
    EchoWriting = function(part: BasePart, state: State): (Vector3?, string)
        local id = part:GetAttribute("WritingId")
        if not Writings.isWritingId(id) then
            return nil, ""
        end
        local writing: Writings.WritingId = id :: any
        if not Writings.isShown(state.flags, writing) or Writings.isRead(state.flags, writing) then
            return nil, ""
        end
        return WritingController.placeOf(part), writing
    end,
}

local function isUnder(at: Vector3): boolean
    return at.Y < Areas.UndergroundY
end

local function nearest(from: Vector3, state: State): (string?, Vector3, number)
    local best: string?, place, distance = nil, Vector3.zero, math.huge
    for tag, find in hidden do
        for _, instance in CollectionService:GetTagged(tag) do
            if not instance:IsA("BasePart") then
                continue
            end
            local away = (instance.Position - from).Magnitude
            -- (Only what could be the nearest is looked at any closer.)
            if away > math.min(EchoSense.Reach, distance) or isUnder(instance.Position) ~= isUnder(from) then
                continue
            end
            local at, name = find(instance, state)
            if at ~= nil then
                best, place, distance = `{tag} {name}`, at, away
            end
        end
    end
    return best, place, distance
end

local function mine(): Vector3?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
        return nil
    end
    return root.Position
end

function EchoFinds.start()
    local memory = EchoSense.new()
    task.spawn(function()
        while true do
            task.wait(LOOKS_EVERY)
            local state, from = StateController.get(), mine()
            if state == nil or from == nil or state.flags[OWL_FLAG] ~= true or Cinematic.isPlaying() then
                continue
            end
            local thing, place, distance = nearest(from, state)
            if EchoSense.calls(memory, thing, distance, os.clock()) then
                EchoFollow.feel(place)
            end
        end
    end)
end

return EchoFinds
