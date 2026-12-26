--!strict

--[[
    Moving a player somewhere far off behind a black screen: through the Warden's Vault door
    (WardenService), and up to the sanctuary and back (SanctuaryService).

    Their client is told before (the screen fades to black) and after (they are there) on a
    remote of the caller's, with a kind for each. One that came to nothing says "Left".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WardenScenes = require(ReplicatedStorage.Shared.Config.WardenScenes)

-- The screen is black by now, so the move is never seen.
local FADE_SECONDS = WardenScenes.fade.out + 0.15
-- How long to wait for the ground at the other end to be sent (with streaming on).
local STREAM_SECONDS = 4

local Travel = {}

local travelling: { [Player]: boolean } = {}

-- The player's root part, if they are alive.
function Travel.livingRoot(player: Player): BasePart?
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil
    end
    return root
end

function Travel.isTravelling(player: Player): boolean
    return travelling[player] == true
end

-- Side by side, so two players never arrive in the same spot.
function Travel.beside(player: Player, at: CFrame): CFrame
    return at * CFrame.new((player.UserId % 5 - 2) * 3, 0, 0)
end

-- Takes them there. `leaving` and `arrived` are the kinds their client is told, and `onArrived`
-- runs once they stand there.
function Travel.go(
    player: Player,
    destination: CFrame,
    event: RemoteEvent,
    leaving: string,
    arrived: string,
    onArrived: (() -> ())?
)
    if travelling[player] then
        return
    end
    travelling[player] = true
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
        if Travel.livingRoot(player) == nil or character == nil then
            -- They fell while the screen went black: they wake at the Camp.
            event:FireClient(player, "Left")
            return
        end
        character:PivotTo(destination)
        event:FireClient(player, arrived)
        if onArrived ~= nil then
            onArrived()
        end
    end)
end

Players.PlayerRemoving:Connect(function(player: Player)
    travelling[player] = nil
end)

return Travel
