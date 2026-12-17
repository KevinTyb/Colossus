--!strict

--[[
    The rubble in the Quarry shaft. A strike that hits no enemy but lands on the rubble
    clears it for that player if they have the Tier II gauntlet, and says what they
    need if not. Clearing is saved as the ShaftCleared flag; each client hides the
    rubble once its player has the flag (ShaftController).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Shaft = require(Shared.World.Shaft)

local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local ShaftService = {}

local lastWarning: { [Player]: number } = {}

-- Studs from the player to the nearest solid piece of rubble.
local function distanceToRubble(player: Player): number
    local nearest = math.huge
    for _, piece in CollectionService:GetTagged("ShaftRubble") do
        if piece:IsA("BasePart") and piece.CanCollide then
            nearest = math.min(nearest, Proximity.distanceTo(player, piece))
        end
    end
    return nearest
end

--[[
    Called by CombatService for a strike that hit no enemy. Returns true if the strike
    landed on the rubble.
]]
function ShaftService.onStrike(player: Player, data: PlayerDataSchema.PlayerData): boolean
    local cleared = data.Flags[Shaft.Flag] == true
    if cleared or distanceToRubble(player) > Shaft.StrikeReach then
        return false
    end
    local result = Shaft.strike(data.GauntletTier, cleared)
    if result == "TooWeak" then
        local now = os.clock()
        local last = lastWarning[player]
        if last == nil or now - last >= Shaft.WarningSeconds then
            lastWarning[player] = now
            PlayerDataService.notify(
                player,
                "The rubble barely shifts. It needs the Reinforced Gauntlet (awaken the Groundskeeper).",
                "Warning"
            )
        end
        return true
    elseif result == "Cleared" then
        data.Flags[Shaft.Flag] = true
        PlayerDataService.notify(player, "The rubble gives way! The Luminous Caverns lie below.", "Success")
        ProgressionService.award(player, data, Shaft.ClearXp)
        PlayerDataService.replicate(player)
        return true
    end
    return false
end

function ShaftService.start()
    Players.PlayerRemoving:Connect(function(player: Player)
        lastWarning[player] = nil
    end)
end

return ShaftService
