--!strict

--[[
    Awards XP on the server and announces level-ups.

    Callers award XP right after the action that earned it and then replicate state
    as they already do, so this service never sends a state update itself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PlayerDataSchema = require(Shared.PlayerData.PlayerDataSchema)
local Progression = require(Shared.Progression.Progression)
local MovementConfig = require(Shared.Config.MovementConfig)
local Recipes = require(Shared.Config.Recipes)
local Remotes = require(Shared.Net.Remotes)
local Temple = require(Shared.World.Temple)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)

local ProgressionService = {}

function ProgressionService.award(player: Player, data: PlayerDataSchema.PlayerData, amount: number)
    if amount < 1 then
        return
    end
    local total, before, after = Progression.addXp(data.Xp, amount)
    data.Xp = total
    for level = before + 1, after do
        local unlocked = Recipes.unlockedAt(level)
        local message = if #unlocked > 0
            then `Level {level}! New recipes: {table.concat(unlocked, ", ")}`
            else `Level {level}!`
        PlayerDataService.notify(player, message, "Success")
        if level == MovementConfig.DashUnlockLevel then
            PlayerDataService.notify(player, "New ability: Dash! Double-tap Sprint to burst forward.", "Success")
        end
        if level == MovementConfig.DoubleJumpUnlockLevel then
            PlayerDataService.notify(player, "New ability: Double jump! Press jump again in mid-air.", "Success")
        end
        if level == Temple.DoorLevel then
            PlayerDataService.notify(
                player,
                "The bronze doors of the Temple of the Restorers will open for you now.",
                "Success"
            )
        end
        if level == Temple.VaultLevel then
            PlayerDataService.notify(player, Temple.VaultNotice, "Warning")
        end
        Net.event(Remotes.LevelUp):FireClient(player, level)
    end
end

return ProgressionService
