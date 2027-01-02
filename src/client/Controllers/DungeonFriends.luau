--!strict

--[[
    Going down into the dungeon with friends, on this screen (rules: Shared/Dungeon/Party): what
    the door says while they gather, a light and a sign over whoever has been felled, with a prompt
    to help them up, and nothing but looking on while it is you who lies there.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Party = require(Shared:WaitForChild("Dungeon"):WaitForChild("Party"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local DungeonFx = require(script.Parent.DungeonFx)
local EnemyFxController = require(script.Parent.EnemyFxController)
local HudFeed = require(script.Parent.HudFeed)
local Look = require(script.Parent.Look)
local PlayerControls = require(script.Parent.PlayerControls)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- Longer than anybody lies there.
local LIES_AT_MOST = 3600
local SIGN_HIGH = 4

local DungeonFriends = {}

local signs: { [Instance]: Part } = {}
local help: ((userId: number) -> ())? = nil

-- At the door -------------------------------------------------------------------------------

export type Gathering = { action: string, words: string, canPress: boolean }

-- What the door says while somebody waits there for others, or nil if nobody does. `isComing`:
-- you have said that you come along.
function DungeonFriends.gathering(mark: Instance, isComing: boolean): Gathering?
    local leader = mark:GetAttribute(Party.Leader)
    local goes, count = mark:GetAttribute(Party.Goes), mark:GetAttribute(Party.Count)
    if type(leader) ~= "number" or type(goes) ~= "number" then
        return nil
    end
    local seconds = math.max(0, math.ceil(goes - workspace:GetServerTimeNow()))
    local far = `{count} of {Party.Most}  ·  in {seconds} s`
    if leader == Players.LocalPlayer.UserId then
        return { action = "Go now", words = `Waiting for the others  ·  {far}`, canPress = true }
    elseif isComing then
        return { action = "You are coming", words = far, canPress = false }
    end
    return { action = `Go with {mark:GetAttribute(Party.LeaderName)}`, words = far, canPress = true }
end

-- Tells whoever stands near that somebody waits.
function DungeonFriends.announce(mark: Instance)
    local leader = mark:GetAttribute(Party.Leader)
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if type(leader) ~= "number" or root == nil or not root:IsA("BasePart") or not mark:IsA("BasePart") then
        return
    end
    if leader == Players.LocalPlayer.UserId then
        HudFeed.say("The others near you can come along. Press again to go now.", "Info")
    elseif (root.Position - mark.Position).Magnitude <= Party.Near then
        HudFeed.say(`{mark:GetAttribute(Party.LeaderName)} is going down. Go along at the stone in the Camp.`, "Info")
    end
end

-- Who lies there ------------------------------------------------------------------------------

local function takeAway(character: Instance)
    local holder: Part? = signs[character]
    if holder ~= nil then
        signs[character] = nil
        holder:Destroy()
    end
    if character == Players.LocalPlayer.Character then
        PlayerControls.free()
    end
end

local function sign(holder: Part, name: string)
    local eye = Instance.new("Attachment")
    eye.Position = Vector3.new(0, SIGN_HIGH, 0)
    eye.Parent = holder
    local board = Instance.new("BillboardGui")
    board.Name = "Sign"
    board.Size = UDim2.fromOffset(200, 50)
    board.MaxDistance = 200
    board.LightInfluence = 0
    board.AlwaysOnTop = true
    board.Adornee = eye
    board.Parent = holder
    Look.floating(board, name, 24, Look.Light).Size = UDim2.new(1, 0, 0, 27)
    local words = Look.floating(board, "Help them up", 16, Look.Ink)
    words.Position = UDim2.fromOffset(0, 27)
    words.Size = UDim2.new(1, 0, 1, -27)
end

local function show(character: Instance)
    local player = if character:IsA("Model") then Players:GetPlayerFromCharacter(character) else nil
    local root = character:FindFirstChild("HumanoidRootPart")
    local known: Part? = signs[character]
    if player == nil or root == nil or not root:IsA("BasePart") or known ~= nil then
        return
    end
    local holder = DungeonFx.glow("DungeonDown", root.Position - Vector3.yAxis, 3, Look.Light)
    signs[character] = holder
    if player == Players.LocalPlayer then
        PlayerControls.hold(LIES_AT_MOST)
        EnemyFxController.shake(0.6, 0.5)
        return
    end
    sign(holder, player.DisplayName)
    local hand = Instance.new("Attachment")
    hand.Position = Vector3.new(0, 1.5, 0)
    hand.Parent = holder
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Help up"
    prompt.ObjectText = player.DisplayName
    prompt.HoldDuration = Party.HelpSeconds
    prompt.MaxActivationDistance = Party.HelpReach
    prompt.RequiresLineOfSight = false
    prompt.Parent = hand
    prompt.Triggered:Connect(function()
        if help ~= nil then
            help(player.UserId)
        end
    end)
end

-- What the server says about the others ----------------------------------------------------------

function DungeonFriends.onRemote(kind: unknown, a: unknown, b: unknown)
    local me = Players.LocalPlayer.DisplayName
    if kind == "Coming" then
        HudFeed.say("You are coming along. Stay near.", "Success")
    elseif kind == "Down" and type(a) == "string" then
        SoundPlayer.play(Sfx.dungeon.gateFalls, Vector3.zero)
        if a == me then
            HudFeed.say("You are down. A friend can help you up, and so does the end of the fight.", "Warning")
        else
            HudFeed.say(`{a} is down. Help them up!`, "Warning")
        end
    elseif kind == "Helped" and type(a) == "string" and type(b) == "string" then
        SoundPlayer.play(Sfx.dungeon.blessed, Vector3.zero)
        HudFeed.say(if a == me then `{b} has helped you up` else `{a} is up again`, "Success")
    elseif kind == "Follow" and type(a) == "string" and type(b) == "number" then
        HudFeed.say(`{a} is in the next room. You are brought there in {b} seconds.`, "Info")
    elseif kind == "Waits" and type(a) == "string" then
        HudFeed.say(`{a} is still on the way`, "Info")
    elseif kind == "Parted" and type(a) == "string" then
        HudFeed.say(if b == "Fell" then `{a} has fallen` else `{a} has gone back up`, "Info")
    end
end

-- `onHelp` asks the server to help this player up.
function DungeonFriends.start(onHelp: (userId: number) -> ())
    help = onHelp
    for _, character in CollectionService:GetTagged(Party.Down) do
        show(character)
    end
    CollectionService:GetInstanceAddedSignal(Party.Down):Connect(show)
    CollectionService:GetInstanceRemovedSignal(Party.Down):Connect(takeAway)
end

return DungeonFriends
