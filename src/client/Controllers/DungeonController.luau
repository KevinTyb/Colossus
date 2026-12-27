--!strict

--[[
    A run through the Buried Foundry on this player's own screen (server DungeonService, rules:
    Shared/Dungeon/Dungeon): the prompt at the door in the Lion's hall, the black screen on the
    way, the dungeon's own light and music, the line at the top (floor, room, machines left and
    the clock), the boss's bar, the light after a boss, and how far you came.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dungeon = require(Shared:WaitForChild("Dungeon"):WaitForChild("Dungeon"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local HudLayout = require(Shared:WaitForChild("Ui"):WaitForChild("HudLayout"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local BlackScreen = require(script.Parent.BlackScreen)
local BossController = require(script.Parent.BossController)
local DungeonFx = require(script.Parent.DungeonFx)
local EnemyFxController = require(script.Parent.EnemyFxController)
local HudFeed = require(script.Parent.HudFeed)
local Look = require(script.Parent.Look)
local MusicController = require(script.Parent.MusicController)
local PlayerControls = require(script.Parent.PlayerControls)
local Screens = require(script.Parent.Screens)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)
local WeatherController = require(script.Parent.WeatherController)

local NEEDS: PlayerFlags.FlagId = "GateLionDefeated"
-- Lit from below by the metal: a warm dark.
local LIGHT: WeatherController.Look = {
    brightness = 0.35,
    exposure = 0.1,
    ambient = Color3.fromHex("#4A3A34"),
    outdoor = Color3.fromHex("#4A3A34"),
    atmosphereColor = Color3.fromHex("#5A3524"),
    decay = Color3.fromHex("#1A0F0B"),
    density = 0.3,
    haze = 1.4,
}
local DARK_SECONDS = 0.5
local BANNER_SECONDS, RESULT_SECONDS = 3, 7
-- After a fall: a moment to see it, and then the dark until you wake at the door.
local FALLS_FOR, DARK_AT_MOST = 1.6, 14

local DungeonController = {}

local remote: RemoteEvent? = nil
local entries: { [Instance]: ProximityPrompt } = {}
local screen: ScreenGui? = nil
local line: TextLabel? = nil

local isIn = false
-- The room they are in (0: on the way to the first), the machines left in it, the seconds of
-- fighting before it, and since when they fight in it (nil: the clock stands).
local number, left, fought = 0, 0, 0
local since: number? = nil
local isCleared = false
local light: Part? = nil
-- Its attributes are what the boss's bar shows.
local boss: Model? = nil
-- Counts the runs, so that nothing late from one of them touches the next.
local run = 0

local function ask(what: "In" | "Up")
    if remote ~= nil then
        remote:FireServer(what)
    end
end

-- The door ---------------------------------------------------------------------------

local function refreshDoors()
    local state = StateController.get()
    local isOpen = state ~= nil and not isIn and state.flags[NEEDS] == true
    local best = if state ~= nil then state.dungeon.rooms else 0
    for mark, prompt in entries do
        if mark.Parent == nil then
            entries[mark] = nil
        else
            prompt.Enabled = isOpen
            prompt.ObjectText = if best > 0
                then `{Dungeon.Name}  ·  your best: {Dungeon.count(best)}`
                else Dungeon.Name
        end
    end
end

local function setUpDoor(mark: Instance)
    local known: ProximityPrompt? = entries[mark]
    if known ~= nil then
        return
    end
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "DungeonPrompt"
    prompt.ActionText = "Go down"
    prompt.HoldDuration = 0.5
    prompt.MaxActivationDistance = Dungeon.DoorReach
    prompt.RequiresLineOfSight = false
    prompt.Parent = mark
    prompt.Triggered:Connect(function()
        ask("In")
    end)
    entries[mark] = prompt
    refreshDoors()
end

-- On the screen ----------------------------------------------------------------------

local function writeLine()
    local label = line
    if label == nil then
        return
    end
    label.Visible = isIn and number > 0
    if not label.Visible then
        return
    end
    local from = since
    local seconds = fought + (if from ~= nil then os.clock() - from else 0)
    local parts = {
        `Floor {Dungeon.floorAt(number)}`,
        if Dungeon.isBossRoom(number) then "Its boss" else `Room {Dungeon.placeAt(number)} of {Dungeon.RoomsPerFloor}`,
        Dungeon.time(seconds),
    }
    if isCleared then
        table.insert(parts, 3, "The way on is open")
    elseif left > 0 and not Dungeon.isBossRoom(number) then
        table.insert(parts, 3, `{left} left`)
    end
    label.Text = table.concat(parts, "   ·   ")
    label.TextColor3 = if from ~= nil then Look.Ink else Look.Quiet
end

local function buildScreen()
    local gui = Instance.new("ScreenGui")
    gui.Name = "Dungeon"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 4
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    Screens.add(gui)
    local label = Look.text(gui, "", "Name", { size = 21, edged = true, align = Enum.TextXAlignment.Center })
    label.AnchorPoint = Vector2.new(0.5, 0)
    label.Visible = false
    screen, line = gui, label
    UiScale.attach(gui, function()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            local place = HudLayout.runLine(camera.ViewportSize.X, camera.ViewportSize.Y)
            label.Position = UDim2.fromOffset(place.x, place.y)
        end
    end)
end

local function showBanner(over: string?, title: string, under: { string }, gem: "Gem" | "GemOn", seconds: number)
    local gui = screen
    if gui == nil then
        return
    end
    local before = gui:FindFirstChild("Banner")
    if before ~= nil then
        before:Destroy()
    end
    local banner = Look.banner(gui, { over = over, title = title, under = under }, 1, gem)
    banner.AnchorPoint = Vector2.new(0.5, 0)
    banner.Position = UDim2.fromScale(0.5, 0.17)
    Look.fade(banner, 0, 0)
    Look.fade(banner, 1, 0.8)
    task.delay(seconds, function()
        if banner.Parent ~= nil then
            Look.fade(banner, 0, 0.8)
            task.wait(0.9)
            banner:Destroy()
        end
    end)
end

local function showFloor(room: number)
    local floor = Dungeon.floorAt(room)
    showBanner(Dungeon.Name, `Floor {floor}`, { `Machines of level {Dungeon.levelAt(floor)}` }, "Gem", BANNER_SECONDS)
end

local function showResult(rooms: number, seconds: number, isBest: boolean)
    local state = StateController.get()
    local under: { string } = {}
    if rooms > 0 then
        table.insert(under, `{Dungeon.time(seconds)} of fighting`)
    end
    if isBest then
        table.insert(under, "Your best run so far")
    elseif state ~= nil and state.dungeon.rooms > 0 then
        local best = state.dungeon
        table.insert(under, `Your best: {Dungeon.count(best.rooms)} in {Dungeon.time(best.seconds)}`)
    else
        table.insert(under, "The machines down there go on being made")
    end
    local title = if rooms > 0 then `You cleared {Dungeon.count(rooms)}` else "You are back up"
    showBanner(Dungeon.Name, title, under, "GemOn", RESULT_SECONDS)
end

-- In and out ---------------------------------------------------------------------------

local function putOutLight()
    if light ~= nil then
        light:Destroy()
        light = nil
    end
end

local function hideBoss()
    if boss ~= nil then
        boss:Destroy()
        boss = nil
        BossController.hideBar(1.5)
    end
end

local function goDark()
    PlayerControls.setEnabled(false)
    BlackScreen.fade(true)
end

local function lightAgain()
    task.wait(DARK_SECONDS)
    BlackScreen.fade(false)
    PlayerControls.setEnabled(true)
end

local function enter()
    run += 1
    isIn, number, left, fought, since, isCleared = true, 0, 0, 0, nil, false
    refreshDoors()
    goDark()
end

-- The valley's own light and music again.
local function leaveRooms()
    putOutLight()
    hideBoss()
    WeatherController.setRealm(nil)
    MusicController.override(nil)
end

local function endRun()
    isIn, number, left, fought, since = false, 0, 0, 0, nil
    leaveRooms()
    writeLine()
    refreshDoors()
end

local function onFall()
    if not isIn then
        return
    end
    local mine = run
    since = nil
    task.wait(FALLS_FOR)
    if not isIn or mine ~= run then
        return
    end
    BlackScreen.fade(true, 1)
    -- (However it goes, nobody is left in the dark.)
    task.delay(DARK_AT_MOST, function()
        if isIn and mine == run then
            endRun()
            BlackScreen.fade(false)
            PlayerControls.setEnabled(true)
        end
    end)
end

-- What the server tells ------------------------------------------------------------------

local function onRoom(room: number, seconds: number, gate: Vector3)
    number, left, fought, since, isCleared = room, 0, seconds, os.clock(), false
    putOutLight()
    SoundPlayer.play(Sfx.gateLion.gate, gate)
    EnemyFxController.shake(0.25, 0.3)
    writeLine()
    if Dungeon.isBossRoom(room) then
        MusicController.override("DungeonBoss")
    else
        MusicController.override("Dungeon")
        if Dungeon.placeAt(room) == 1 and room > 1 then
            showFloor(room)
        end
    end
end

local function onWave(spots: { unknown }, seconds: number)
    for _, spot in spots do
        if typeof(spot) == "Vector3" then
            DungeonFx.embers(spot, seconds)
            task.delay(seconds, function()
                EnemyFxController.dust(spot, 6, 10, 2)
            end)
        end
    end
end

local function onBoss(name: string, title: string, notches: { number })
    hideBoss()
    local model = Instance.new("Model")
    model:SetAttribute("DisplayName", name)
    model:SetAttribute("Title", title)
    model:SetAttribute("Health", 1)
    model:SetAttribute("MaxHealth", 1)
    boss = model
    BossController.showBar(model, notches)
end

local function onLight(at: Vector3)
    putOutLight()
    light = DungeonFx.wayUp(at, Dungeon.LightReach, `With {Dungeon.count(number)} cleared`, function()
        putOutLight()
        ask("Up")
    end)
    HudFeed.say("The light leads back up. The open gate leads deeper.", "Info")
end

local function onRemote(kind: unknown, a: unknown, b: unknown, c: unknown)
    if kind == "Enter" then
        enter()
    elseif kind == "Leave" then
        goDark()
    elseif kind == "Arrived" then
        WeatherController.setRealm(function()
            return LIGHT
        end)
        MusicController.override("Dungeon")
        lightAgain()
        if isIn and number == 0 then
            showFloor(1)
        end
    elseif kind == "Left" then
        leaveRooms()
        lightAgain()
    elseif kind == "Room" and type(a) == "number" and type(b) == "number" and typeof(c) == "Vector3" then
        onRoom(a, b, c)
    elseif kind == "Wave" and type(a) == "table" and type(b) == "number" then
        onWave(a :: any, b)
    elseif kind == "Count" and type(a) == "number" then
        left = a
        writeLine()
    elseif kind == "Boss" and type(a) == "string" and type(b) == "string" and type(c) == "table" then
        onBoss(a, b, c :: any)
    elseif kind == "BossHealth" and type(a) == "number" then
        if boss ~= nil then
            boss:SetAttribute("Health", a)
        end
    elseif kind == "Cleared" and type(a) == "number" and type(b) == "number" then
        fought, since, left, isCleared = b, nil, 0, true
        hideBoss()
        writeLine()
        if Dungeon.isBossRoom(a) then
            MusicController.override("Dungeon")
        end
    elseif kind == "Light" and typeof(a) == "Vector3" then
        onLight(a)
    elseif kind == "Open" and typeof(a) == "Vector3" then
        SoundPlayer.play(Sfx.gateLion.gateRumble, a)
    elseif kind == "Over" and type(a) == "number" and type(b) == "number" then
        endRun()
        BlackScreen.fade(false, 1.2)
        PlayerControls.setEnabled(true)
        task.wait(1)
        showResult(a, b, c == true)
    end
end

local function watchCharacter(character: Model)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid ~= nil and humanoid:IsA("Humanoid") then
        humanoid.Died:Once(onFall)
    end
end

function DungeonController.start(remotes: Folder)
    local event = remotes:WaitForChild(Remotes.Dungeon) :: RemoteEvent
    remote = event
    buildScreen()
    event.OnClientEvent:Connect(onRemote)
    for _, mark in CollectionService:GetTagged("DungeonDoor") do
        setUpDoor(mark)
    end
    CollectionService:GetInstanceAddedSignal("DungeonDoor"):Connect(setUpDoor)
    StateController.subscribe(refreshDoors)
    local me = Players.LocalPlayer
    me.CharacterAdded:Connect(watchCharacter)
    if me.Character ~= nil then
        task.spawn(watchCharacter, me.Character)
    end
    task.spawn(function()
        while true do
            task.wait(0.2)
            if isIn then
                writeLine()
            end
        end
    end)
end

return DungeonController
