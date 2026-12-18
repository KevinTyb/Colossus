--!strict

--[[
    The sounds of gaining experience, on this client only: a chime per XP orb picked up
    (rising through a quick run of orbs), a softer tick for XP from anything else, and a
    fanfare on levelling up. The orb's own XP reaches the client a moment after the
    chime, so XP that arrives just after an orb plays no second sound.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

local XpSounds = {}

local run = 0
local lastOrbAt = -math.huge

local function rootPart(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- An orb reached the player.
function XpSounds.orbCollected()
    local root = rootPart()
    local now = os.clock()
    run = Sfx.nextOrbRun(run, now - lastOrbAt)
    lastOrbAt = now
    if root ~= nil then
        SoundPlayer.play(Sfx.xpOrb, root, nil, Sfx.orbPitchScale(run))
    end
end

-- The player's XP went from `before` to `after` (from the server's state).
function XpSounds.xpChanged(before: number, after: number)
    if after <= before or os.clock() - lastOrbAt < Sfx.OrbXpWindow then
        return
    end
    local root = rootPart()
    if root ~= nil then
        SoundPlayer.play(Sfx.xpGain, root)
    end
end

function XpSounds.levelUp()
    local root = rootPart()
    if root ~= nil then
        SoundPlayer.play(Sfx.levelUp, root)
    end
end

return XpSounds
