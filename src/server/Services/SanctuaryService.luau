--!strict

--[[
    The sanctuary (M4, docs 18-Echo.md): the way in at the top of the stairs of light, the way
    back down to the temple, and which of the crystal's songs each player has played back
    (World/SanctuaryBuild is the place itself).

    Only whoever has beaten the Warden may go. What the crystal plays, and what they play on
    it, is on their own screen (client SanctuaryController); when they have a whole song right
    they send it here, and this checks that they stand at the crystal, that it is the next song
    for them, and that it really is the song. After the third the wall is open for them.

    Behind it is Echo. Whoever holds the feather key can wind it up, and then it is theirs for
    good: it wakes on their own screen (client EchoAwakening), and everybody sees it follow them
    (the attribute "Echo" on the player, client EchoFollow).

    Studio aids (Workspace attributes):
    - TestSanctuary: tick it to go straight there; it unticks itself. (It and TestEcho can also be
      ticked before you press Play.)
    - ReplaySanctuary: every visit begins from nothing: no songs played, the wall closed, Echo
      asleep. (The stairs of light come up again too.)
    - TestEcho: tick it to have the key and all the songs done, and go straight there: only the
      winding up is left. It unticks itself.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local PlayerFlags = require(Shared.Config.PlayerFlags)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local QuestItems = require(Shared.Config.QuestItems)
local Remotes = require(Shared.Net.Remotes)
local Sanctuary = require(Shared.World.Sanctuary)
local SanctuarySongs = require(Shared.Config.SanctuarySongs)

local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Proximity = require(script.Parent.Proximity)
local Travel = require(script.Parent.Travel)
local WardenService = require(script.Parent.WardenService)

local BEATEN_FLAG: PlayerFlags.FlagId = "WardenDefeated"
local VISITED_FLAG: PlayerFlags.FlagId = "SanctuaryVisited"
local SONG_FLAGS: { PlayerFlags.FlagId } = { "SanctuarySong1", "SanctuarySong2", "SanctuarySong3" }
local AWAKE_FLAG: PlayerFlags.FlagId = "EchoAwake"
-- The card that says what Echo does for them comes again with it.
local GIFTS_FLAG: PlayerFlags.FlagId = "SeenEchoGifts"
local KEY: QuestItems.QuestItemId = "AncientAccessKey"
-- Set on a player whose Echo is awake, for every screen to see.
local ECHO_ATTRIBUTE = "Echo"

local GATE_DISTANCE = 14
local LOOK_DISTANCE = 10
-- From how far away a song can be played on the crystal.
local PLAY_DISTANCE = 30
-- Nobody plays a whole song faster than this.
local SONG_SECONDS = 0.8
local WATCH_SECONDS = 0.5
-- (Studio) How long somebody who has just joined is given before a test switch sends them on.
local SETTLE_SECONDS = 3

local SanctuaryService = {}

-- Who the whole place has been sent to.
local sentTo: { [Player]: boolean } = {}
-- When each player last sent a song.
local playedAt: { [Player]: number } = {}

local function tagged(tag: string): BasePart?
    for _, instance in CollectionService:GetTagged(tag) do
        if instance:IsA("BasePart") then
            return instance
        end
    end
    return nil
end

local function send(player: Player, wanted: boolean)
    if (sentTo[player] == true) == wanted then
        return
    end
    if wanted then
        sentTo[player] = true
    else
        sentTo[player] = nil
    end
    for _, field in CollectionService:GetTagged("SanctuaryField") do
        if field:IsA("Model") then
            if wanted then
                field:AddPersistentPlayer(player)
            else
                field:RemovePersistentPlayer(player)
            end
        end
    end
end

local function replays(): boolean
    return RunService:IsStudio() and workspace:GetAttribute("ReplaySanctuary") == true
end

-- Up to the sanctuary.
function SanctuaryService.enter(player: Player)
    local entry = tagged("SanctuaryEntry")
    local data = PlayerDataService.getData(player)
    if entry == nil or data == nil then
        return
    end
    if replays() then
        data.Flags[VISITED_FLAG] = nil
        data.Flags[AWAKE_FLAG] = nil
        data.Flags[GIFTS_FLAG] = nil
        player:SetAttribute(ECHO_ATTRIBUTE, nil)
        for _, flag: PlayerFlags.FlagId in SONG_FLAGS do
            data.Flags[flag] = nil
        end
        PlayerDataService.replicate(player)
    end
    send(player, true)
    Travel.go(player, Travel.beside(player, entry.CFrame), Net.event(Remotes.Sanctuary), "Enter", "Arrived", function()
        local now = PlayerDataService.getData(player)
        if now ~= nil and now.Flags[VISITED_FLAG] ~= true and not replays() then
            now.Flags[VISITED_FLAG] = true
            PlayerDataService.replicate(player)
        end
    end)
end

-- Songs played so far, which are always the first ones.
local function songsPlayed(flags: PlayerFlags.Flags): number
    local count = 0
    for _, flag: PlayerFlags.FlagId in SONG_FLAGS do
        if flags[flag] ~= true then
            break
        end
        count += 1
    end
    return count
end

local function onSong(player: Player, index: unknown, notes: unknown)
    local data, crystal = PlayerDataService.getData(player), tagged("SanctuaryFloor")
    if data == nil or crystal == nil then
        return
    end
    local now = os.clock()
    if now - (playedAt[player] or 0) < SONG_SECONDS then
        return
    end
    playedAt[player] = now
    local wanted = songsPlayed(data.Flags) + 1
    if index ~= wanted or not SanctuarySongs.matches(index, notes) then
        return
    end
    if Proximity.distanceTo(player, crystal) > PLAY_DISTANCE then
        return
    end
    data.Flags[SONG_FLAGS[wanted]] = true
    PlayerDataService.replicate(player)
end

-- The owl on its perch: the key winds it up.
local function windUp(player: Player, mark: BasePart)
    local data = PlayerDataService.getData(player)
    if data == nil or Proximity.distanceTo(player, mark) > LOOK_DISTANCE + 2 then
        return
    end
    if songsPlayed(data.Flags) < #SONG_FLAGS or data.Flags[AWAKE_FLAG] == true then
        return
    end
    if not QuestItemSet.has(data.QuestItems, KEY) then
        PlayerDataService.notify(player, "A brass owl, fast asleep. Somebody has mended it, more than once.", "Info")
        PlayerDataService.notify(player, "In its back is a keyhole shaped like a feather.", "Info")
        return
    end
    -- (The scene first, so that it is under way when the owl is no longer asleep.)
    Net.event(Remotes.Sanctuary):FireClient(player, "Wake")
    data.Flags[AWAKE_FLAG] = true
    player:SetAttribute(ECHO_ATTRIBUTE, true)
    PlayerDataService.replicate(player)
end

type Prompt = {
    tag: string,
    action: string,
    object: string,
    distance: number,
    does: (Player, BasePart) -> (),
}

local PROMPTS: { Prompt } = {
    {
        tag = "SanctuaryDoor",
        action = "Visit the sanctuary?",
        object = "The gate of light",
        distance = GATE_DISTANCE,
        does = function(player: Player, mark: BasePart)
            local data = PlayerDataService.getData(player)
            local near = Proximity.distanceTo(player, mark) <= GATE_DISTANCE + 2
            if near and data ~= nil and data.Flags[BEATEN_FLAG] == true then
                SanctuaryService.enter(player)
            end
        end,
    },
    {
        tag = "SanctuaryExit",
        action = "Return to the temple",
        object = "The arch",
        distance = GATE_DISTANCE,
        does = function(player: Player, mark: BasePart)
            if Proximity.distanceTo(player, mark) <= GATE_DISTANCE + 2 then
                WardenService.toTemple(player, Net.event(Remotes.Sanctuary))
            end
        end,
    },
    { tag = "SanctuaryEcho", action = "Look closer", object = "The owl", distance = LOOK_DISTANCE, does = windUp },
}

local function setUp(prompt: Prompt, instance: Instance)
    if not instance:IsA("BasePart") then
        return
    end
    local made = Proximity.createPrompt(instance, prompt.action, prompt.object, 0, prompt.distance)
    made.Name = `{prompt.tag}Prompt`
    made.Triggered:Connect(function(player: Player)
        prompt.does(player, instance)
    end)
end

-- Whoever has got off the edge of it is put back where they came in, and it is taken back
-- from whoever has left.
local function keepInside()
    local entry, floor = tagged("SanctuaryEntry"), tagged("SanctuaryFloor")
    if entry == nil or floor == nil then
        return
    end
    for _, player in Players:GetPlayers() do
        local root, character = Travel.livingRoot(player), player.Character
        if root == nil or character == nil or Travel.isTravelling(player) then
            continue
        end
        local at = root.Position
        if not Sanctuary.contains(at.X, at.Y, at.Z) then
            send(player, false)
        elseif at.Y - floor.Position.Y < Sanctuary.FallY then
            root.AssemblyLinearVelocity = Vector3.zero
            character:PivotTo(Travel.beside(player, entry.CFrame))
        end
    end
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    local ENTER, REPLAY, ECHO = "TestSanctuary", "ReplaySanctuary", "TestEcho"
    for _, name in { ENTER, REPLAY, ECHO } do
        if workspace:GetAttribute(name) == nil then
            workspace:SetAttribute(name, false)
        end
    end
    local function toTheOwl(player: Player)
        local data = PlayerDataService.getData(player)
        if data == nil then
            return
        end
        data.Flags[AWAKE_FLAG] = nil
        data.Flags[GIFTS_FLAG] = nil
        player:SetAttribute(ECHO_ATTRIBUTE, nil)
        for _, flag: PlayerFlags.FlagId in SONG_FLAGS do
            data.Flags[flag] = true
        end
        QuestItemSet.grant(data.QuestItems, KEY)
        PlayerDataService.replicate(player)
        SanctuaryService.enter(player)
    end
    local ways: { [string]: (Player) -> () } = { [ENTER] = SanctuaryService.enter, [ECHO] = toTheOwl }
    -- Unticks it, and sends these players that way.
    local function take(name: string, players: { Player })
        workspace:SetAttribute(name, false)
        if name == ECHO then
            -- (Or the way in would undo it all again.)
            workspace:SetAttribute(REPLAY, false)
        end
        for _, player in players do
            ways[name](player)
        end
    end
    for name in ways do
        workspace:GetAttributeChangedSignal(name):Connect(function()
            if workspace:GetAttribute(name) == true then
                take(name, Players:GetPlayers())
            end
        end)
    end
    -- Ticked before the game was started: as soon as somebody is there.
    PlayerDataService.onLoaded(function(player: Player)
        for _, name in { ENTER, ECHO } do
            if workspace:GetAttribute(name) ~= true then
                continue
            end
            task.spawn(function()
                while player.Parent ~= nil and Travel.livingRoot(player) == nil do
                    task.wait(0.5)
                end
                task.wait(SETTLE_SECONDS)
                if player.Parent ~= nil and workspace:GetAttribute(name) == true then
                    take(name, { player })
                end
            end)
        end
    end)
end

function SanctuaryService.start()
    for _, prompt in PROMPTS do
        for _, instance in CollectionService:GetTagged(prompt.tag) do
            setUp(prompt, instance)
        end
        CollectionService:GetInstanceAddedSignal(prompt.tag):Connect(function(instance: Instance)
            setUp(prompt, instance)
        end)
    end
    Net.event(Remotes.SanctuarySong).OnServerEvent:Connect(onSong)
    PlayerDataService.onLoaded(function(player: Player, data)
        if data.Flags[AWAKE_FLAG] == true then
            player:SetAttribute(ECHO_ATTRIBUTE, true)
        end
    end)
    Players.PlayerRemoving:Connect(function(player: Player)
        sentTo[player] = nil
        playedAt[player] = nil
    end)
    task.spawn(function()
        while true do
            task.wait(WATCH_SECONDS)
            keepInside()
        end
    end)
    watchStudioAids()
end

return SanctuaryService
