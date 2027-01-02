--!strict

--[[
    A run through the Buried Foundry on this player's own screen (server DungeonService, rules:
    Shared/Dungeon/Dungeon): the prompt at the door in the Lion's hall and, for those who have been
    down before, at the stone in the Camp; the black screen on the
    way, the dungeon's own light and music, the line at the top (floor, room, machines left and
    the clock), the two gates to choose from (DungeonGates), your friends (DungeonFriends) with your blessings under it, the boss's bar, the light after a boss, the armour it
    leaves, and how far you came.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Armour = require(Shared:WaitForChild("Dungeon"):WaitForChild("Armour"))
local ArmourLooks = require(Shared:WaitForChild("Config"):WaitForChild("ArmourLooks"))
local Blessings = require(Shared:WaitForChild("Dungeon"):WaitForChild("Blessings"))
local Dungeon = require(Shared:WaitForChild("Dungeon"):WaitForChild("Dungeon"))
local DungeonPlaces = require(Shared:WaitForChild("Dungeon"):WaitForChild("DungeonPlaces"))
local Party = require(Shared:WaitForChild("Dungeon"):WaitForChild("Party"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local HudLayout = require(Shared:WaitForChild("Ui"):WaitForChild("HudLayout"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Inventory = require(Shared:WaitForChild("Inventory"):WaitForChild("Inventory"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Ways = require(Shared:WaitForChild("Dungeon"):WaitForChild("Ways"))

local ArmourDrop = require(script.Parent.ArmourDrop)
local BlackScreen = require(script.Parent.BlackScreen)
local BossController = require(script.Parent.BossController)
local DuelistActor = require(script.Parent.DuelistActor)
local DungeonBlessings = require(script.Parent.DungeonBlessings)
local DungeonFriends = require(script.Parent.DungeonFriends)
local DungeonFx = require(script.Parent.DungeonFx)
local DungeonGates = require(script.Parent.DungeonGates)
local DungeonStoneController = require(script.Parent.DungeonStoneController)
local DungeonScenery = require(script.Parent.DungeonScenery)
local DungeonTwistFx = require(script.Parent.DungeonTwistFx)
local EnemyFxController = require(script.Parent.EnemyFxController)
local ExpeditionDay = require(script.Parent.ExpeditionDay)
local HallsWater = require(script.Parent.HallsWater)
local HudFeed = require(script.Parent.HudFeed)
local KingActor = require(script.Parent.KingActor)
local Look = require(script.Parent.Look)
local MusicController = require(script.Parent.MusicController)
local PlayerControls = require(script.Parent.PlayerControls)
local Screens = require(script.Parent.Screens)
local SentinelActor = require(script.Parent.SentinelActor)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)
local WeatherController = require(script.Parent.WeatherController)

-- (Studio: anybody can go down. Server DungeonService.)
local TEST_OPEN = "TestDungeonOpen"
-- The light of one place goes over into the next one's in this many seconds.
local LIGHT_SECONDS = 4
local DARK_SECONDS = 0.5
local BANNER_SECONDS, RESULT_SECONDS = 3, 7
-- The armour a boss leaves comes up so long after its end, and its name stays so long.
local ARMOUR_AFTER, ARMOUR_SECONDS = 1.4, 5
-- Whose voice a boss that speaks has (Config/Voices), and how long its words stay at least.
local BOSS_VOICE, LINE_SECONDS = "Daughter", 3
-- After a fall: a moment to see it, and then the dark until you wake at the door.
local FALLS_FOR, DARK_AT_MOST = 1.6, 14

local DungeonController = {}

local remote: RemoteEvent? = nil
local entries: { [Instance]: ProximityPrompt } = {}
local screen: ScreenGui? = nil
local line: TextLabel? = nil
-- The blessings they have, each in its colour, under it, and what it says now.
local heldLine: Frame? = nil
local heldWords = ""

local isIn = false
-- They go down with whoever waits at the door.
local isComing = false
-- The room they are in (0: on the way to the first), the machines left in it, the seconds of
-- fighting before it, and since when they fight in it (nil: the clock stands).
local number, left, fought = 0, 0, 0
local since: number? = nil
local isCleared = false
-- What waited behind the gate they came in by, and whether their second mending is used up.
local way: Ways.WayId = "Machines"
local isMended = false
-- The place they are in, the one before it, and since when.
local here, lastPlace = DungeonPlaces.of(1), DungeonPlaces.of(1)
local hereSince = 0
local light: Part? = nil
local held: Blessings.Held = {}
-- Its attributes are what the boss's bar shows.
local boss: Model? = nil
-- What it says as it falls.
local farewell: string? = nil
-- The armour this run has brought, in words.
local found: { string } = {}
-- What server ArmourService says a boss left.
type Left = { key: string?, isNew: boolean, isWorn: boolean, count: number }
-- Counts the runs, so that nothing late from one of them touches the next.
local run = 0

local function ask(what: "In" | "Up" | "Take" | "Gate" | "Help", which: number?)
    if remote ~= nil then
        remote:FireServer(what, which)
    end
end

-- The door ---------------------------------------------------------------------------

local function refreshDoors()
    local state = StateController.get()
    local hasBlade = state ~= nil and state.gauntletTier >= Dungeon.NeedsTier
    local isOpen = not isIn and (hasBlade or workspace:GetAttribute(TEST_OPEN) == true)
    local best = if state ~= nil then state.dungeon.rooms else 0
    for mark, prompt in entries do
        if mark.Parent == nil then
            entries[mark] = nil
        else
            prompt.Enabled = isOpen
            local words = if best > 0 then `{Dungeon.Name}  ·  your best: {Dungeon.count(best)}` else Dungeon.Name
            if state ~= nil and best > 0 and Dungeon.paysDouble(state.dungeon, ExpeditionDay.today()) then
                words ..= "  ·  today's first run pays double"
            end
            local gathering = DungeonFriends.gathering(mark, isComing)
            if gathering ~= nil then
                prompt.Enabled = prompt.Enabled and gathering.canPress
                words = gathering.words
            end
            prompt.ActionText = if gathering ~= nil then gathering.action else "Go down"
            prompt.ObjectText = words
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
    mark:GetAttributeChangedSignal(Party.Leader):Connect(function()
        isComing = false
        refreshDoors()
        if not isIn then
            DungeonFriends.announce(mark)
        end
        -- (The seconds run.)
        while mark:GetAttribute(Party.Leader) ~= nil do
            task.wait(0.5)
            refreshDoors()
        end
    end)
    refreshDoors()
end

-- The blessings they have, and the second mending as long as it can still get them up.
local function writeHeld()
    local under, state = heldLine, StateController.get()
    if under == nil then
        return
    end
    local parts: { { words: string, color: Color3 } } = {}
    for _, id: Blessings.BlessingId in Blessings.taken(held) do
        local words = Blessings.called(id, Blessings.countOf(held, id))
        table.insert(parts, { words = words, color = DungeonBlessings.color(id) })
    end
    if not isMended and state ~= nil and state.goods.mendings > 0 then
        table.insert(parts, { words = "A second mending", color = Look.Ink })
    end
    local all = ""
    for _, part in parts do
        all ..= part.words
    end
    if all == heldWords then
        return
    end
    heldWords = all
    for _, child in under:GetChildren() do
        if child:IsA("TextLabel") then
            child:Destroy()
        end
    end
    for i, part in parts do
        Look.text(under, part.words, "Quiet", { size = 16, edged = true, fits = true, color = part.color, order = i })
    end
end

-- On the screen ----------------------------------------------------------------------

local function writeLine()
    local label = line
    if label == nil then
        return
    end
    label.Visible = isIn and number > 0
    if heldLine ~= nil then
        heldLine.Visible = label.Visible
        writeHeld()
    end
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
        table.insert(parts, 3, if DungeonGates.isChoosing() then "Choose a gate" else "The way on is open")
    elseif way ~= "Machines" then
        table.insert(parts, 3, Ways.get(way).name)
        if left > 0 then
            table.insert(parts, 4, `{left} left`)
        end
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
    local under = Instance.new("Frame")
    under.Name = "Blessings"
    under.BackgroundTransparency = 1
    under.AnchorPoint = Vector2.new(0.5, 0)
    under.Size = UDim2.new(0.94, 0, 0, 20)
    under.AutomaticSize = Enum.AutomaticSize.Y
    under.Visible = false
    local row = Instance.new("UIListLayout")
    row.FillDirection = Enum.FillDirection.Horizontal
    row.HorizontalAlignment = Enum.HorizontalAlignment.Center
    row.SortOrder = Enum.SortOrder.LayoutOrder
    row.Padding = UDim.new(0, 14)
    row.Wraps = true
    row.Parent = under
    under.Parent = gui
    screen, line, heldLine = gui, label, under
    UiScale.attach(gui, function()
        local camera = workspace.CurrentCamera
        if camera ~= nil then
            local place = HudLayout.runLine(camera.ViewportSize.X, camera.ViewportSize.Y)
            label.Position = UDim2.fromOffset(place.x, place.y)
            under.Position = UDim2.fromOffset(place.x, place.y + 27)
        end
    end)
end

local function showBanner(
    over: string?,
    title: string,
    under: { string },
    gem: "Gem" | "GemOn",
    seconds: number,
    overColor: Color3?
)
    local gui = screen
    if gui == nil then
        return
    end
    local before = gui:FindFirstChild("Banner")
    if before ~= nil then
        before:Destroy()
    end
    local banner = Look.banner(gui, { over = over, overColor = overColor, title = title, under = under }, 1, gem)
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
    local shown = DungeonPlaces.of(floor)
    local under = { shown.words, `Machines of level {Dungeon.levelAt(floor)}` }
    showBanner(`Floor {floor}`, shown.name, under, "Gem", BANNER_SECONDS)
end

-- The place -------------------------------------------------------------------------------

local function lightOf(which: DungeonPlaces.Place): WeatherController.Look
    local given = which.light
    local ambient = Color3.fromHex(given.ambient)
    return {
        brightness = given.brightness,
        exposure = given.exposure,
        ambient = ambient,
        outdoor = ambient,
        atmosphereColor = Color3.fromHex(given.air),
        decay = Color3.fromHex(given.decay),
        density = given.density,
        haze = given.haze,
    }
end

local function lightNow(): WeatherController.Look
    local to = lightOf(here)
    local share = math.clamp((os.clock() - hereSince) / LIGHT_SECONDS, 0, 1)
    if share >= 1 then
        return to
    end
    local from = lightOf(lastPlace)
    local function mix(a: number, b: number): number
        return a + (b - a) * share
    end
    return {
        brightness = mix(from.brightness, to.brightness),
        exposure = mix(from.exposure, to.exposure),
        ambient = from.ambient:Lerp(to.ambient, share),
        outdoor = from.outdoor:Lerp(to.outdoor, share),
        atmosphereColor = from.atmosphereColor:Lerp(to.atmosphereColor, share),
        decay = from.decay:Lerp(to.decay, share),
        density = mix(from.density, to.density),
        haze = mix(from.haze, to.haze),
    }
end

-- Its light and its sounds. The first one of a run is there at once.
local function goTo(floor: number, isFirst: boolean)
    local next = DungeonPlaces.of(floor)
    if next == here and not isFirst then
        return
    end
    lastPlace = if isFirst then next else here
    here, hereSince = next, os.clock()
    DungeonScenery.hear(next.theme)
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
    if #found > 0 then
        table.insert(under, `You found: {table.concat(found, ", ")}`)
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

-- What they chose, and what it does, for a moment.
local function onBlessed(id: Blessings.BlessingId)
    for i, stone in DungeonBlessings.offered() do
        if stone == id then
            DungeonBlessings.clear(i)
        end
    end
    Blessings.take(held, id)
    SoundPlayer.play(Sfx.dungeon.blessed, Vector3.zero)
    local count = Blessings.countOf(held, id)
    local color = DungeonBlessings.color(id)
    showBanner(
        "A blessing",
        Blessings.called(id, count),
        { Blessings.words(id, count) },
        "GemOn",
        BANNER_SECONDS,
        color
    )
    writeLine()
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
    isComing = false
    isIn, number, left, fought, since, isCleared = true, 0, 0, 0, nil, false
    way, isMended = "Machines", false
    held = {}
    found = {}
    refreshDoors()
    goDark()
end

-- The valley's own light and music again.
local function leaveRooms()
    putOutLight()
    DungeonBlessings.clear()
    DungeonGates.clear()
    hideBoss()
    DungeonScenery.hear(nil)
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

local function onRoom(room: number, seconds: number, gate: Vector3, waits: Ways.WayId)
    -- (Nobody fights in a quiet room, so the clock stands.)
    local from = if waits ~= "Quiet" then os.clock() else nil
    number, left, fought, since, isCleared = room, 0, seconds, from, false
    way = waits
    putOutLight()
    DungeonBlessings.clear()
    DungeonGates.clear()
    goTo(Dungeon.floorAt(room), false)
    SoundPlayer.play(Sfx.dungeon.gateFalls, gate)
    EnemyFxController.shake(0.25, 0.3)
    writeLine()
    if Dungeon.isBossRoom(room) or waits == "Champion" then
        MusicController.override(here.bossMusic)
    else
        MusicController.override(here.music)
        if Dungeon.placeAt(room) == 1 and room > 1 then
            showFloor(room)
        end
    end
end

-- What lay in a quiet room.
local function onFound(what: Inventory.Items)
    local under: { string } = {}
    for _, item: Items.ItemId in Items.order do
        local amount = Inventory.get(what, item)
        if amount > 0 then
            table.insert(under, `{amount} {Items.get(item).displayName}`)
        end
    end
    SoundPlayer.play(Sfx.dungeon.lightRises, Vector3.zero)
    DungeonFx.mended(Look.Light)
    showBanner("Nothing wakes in here", "You rest a while", { table.concat(under, "  ·  ") }, "GemOn", ARMOUR_SECONDS)
end

local function onWave(spots: { unknown }, seconds: number)
    for _, spot in spots do
        if typeof(spot) == "Vector3" then
            DungeonFx.embers(spot, seconds, Color3.fromHex(here.metal))
            SoundPlayer.play(Sfx.dungeon.heats, spot)
            task.delay(seconds, function()
                EnemyFxController.dust(spot, 6, 10, 2)
                SoundPlayer.play(Sfx.dungeon.comesOut, spot)
            end)
        end
    end
end

-- `words`: what it says now, and what it will say as it falls.
local function onBoss(name: string, title: string, notches: { number }, words: { unknown }?)
    hideBoss()
    local model = Instance.new("Model")
    model:SetAttribute("DisplayName", name)
    model:SetAttribute("Title", title)
    model:SetAttribute("Health", 1)
    model:SetAttribute("MaxHealth", 1)
    boss = model
    BossController.showBar(model, notches)
    SoundPlayer.play(Sfx.dungeon.bossRises, Vector3.zero)
    farewell = nil
    if words ~= nil then
        local greeting, last = words[1], words[2]
        farewell = if type(last) == "string" then last else nil
        if type(greeting) == "string" then
            BossController.say(greeting, BOSS_VOICE, LINE_SECONDS)
        end
    end
end

local function onLight(at: Vector3)
    putOutLight()
    SoundPlayer.play(Sfx.dungeon.lightRises, at)
    light = DungeonFx.wayUp(at, Dungeon.LightReach, `With {Dungeon.count(number)} cleared`, function()
        putOutLight()
        ask("Up")
    end)
    HudFeed.say("The light leads back up. The open gate leads deeper.", "Info")
end

-- What the boss left. It has fallen a moment ago, and may still be speaking.
local function onArmour(what: Left, at: Vector3)
    local mine = run
    task.wait(ARMOUR_AFTER)
    if not isIn or mine ~= run then
        return
    end
    local piece = Armour.piece(what.key)
    if piece == nil then
        HudFeed.say("It left no armour behind, only what it was made of.", "Info")
        return
    end
    local name, color = ArmourLooks.name(piece), Color3.fromHex(Armour.rarity(piece.rarity).colorHex)
    if what.isNew then
        table.insert(found, name)
    end
    ArmourDrop.show(piece, what.isNew, at)
    SoundPlayer.play(Sfx.dungeon.lightRises, at)
    local under = if not what.isNew
        then "You have it already, so it breaks up into resources"
        elseif what.isWorn then "New, and you are wearing it"
        else "New. Put it on in your Journal, under Armour"
    local all = #Armour.slots
    local set = ArmourLooks.looks[piece.set].name
    local far = if what.count < all then `{set}: {what.count} of {all}` else `{set} is complete`
    showBanner(piece.rarity, name, { under, far }, "GemOn", ARMOUR_SECONDS, color)
end

local function onRemote(kind: unknown, a: unknown, b: unknown, c: unknown, d: unknown)
    if kind == "Enter" then
        enter()
    elseif kind == "Leave" then
        goDark()
    elseif kind == "Arrived" then
        -- (The room before the first one of this run.)
        local last = Players.LocalPlayer:GetAttribute(Dungeon.Attribute)
        local first = if type(last) == "number" then last + 1 else 1
        goTo(Dungeon.floorAt(first), true)
        WeatherController.setRealm(lightNow)
        MusicController.override(here.music)
        lightAgain()
        if isIn and number == 0 then
            showFloor(first)
        end
    elseif kind == "Left" then
        leaveRooms()
        lightAgain()
    elseif kind == "Room" and type(a) == "number" and type(b) == "number" and typeof(c) == "Vector3" then
        onRoom(a, b, c, if Ways.isWay(d) then d :: any else "Machines")
    elseif kind == "Wave" and type(a) == "table" and type(b) == "number" then
        onWave(a :: any, b)
    elseif kind == "Count" and type(a) == "number" then
        left = a
        writeLine()
    elseif kind == "Boss" and type(a) == "string" and type(b) == "string" and type(c) == "table" then
        onBoss(a, b, c :: any, if type(d) == "table" then d :: any else nil)
    elseif kind == "BossHealth" and type(a) == "number" then
        if boss ~= nil then
            boss:SetAttribute("Health", a)
        end
        if a <= 0 and farewell ~= nil then
            BossController.say(farewell, BOSS_VOICE, LINE_SECONDS)
            farewell = nil
        end
    elseif kind == "Cleared" and type(a) == "number" and type(b) == "number" then
        fought, since, left, isCleared = b, nil, 0, true
        hideBoss()
        writeLine()
        if Dungeon.isBossRoom(a) or way == "Champion" then
            MusicController.override(here.music)
            SoundPlayer.play(Sfx.dungeon.bossBeaten, Vector3.zero)
        else
            SoundPlayer.play(Sfx.dungeon.cleared, Vector3.zero)
        end
    elseif kind == "Light" and typeof(a) == "Vector3" then
        onLight(a)
    elseif kind == "Bless" and type(a) == "table" and type(b) == "table" then
        DungeonBlessings.offer(a :: any, b :: any, held, function(index: number)
            ask("Take", index)
        end)
    elseif kind == "Blessed" and Blessings.isBlessing(a) then
        onBlessed(a :: any)
    elseif kind == "Ways" and type(a) == "table" and type(b) == "table" then
        DungeonGates.offer(a :: any, b :: any, function(index: number)
            ask("Gate", index)
        end)
        writeLine()
    elseif kind == "Way" then
        DungeonGates.clear()
        writeLine()
    elseif kind == "Found" and type(a) == "table" then
        onFound(a :: any)
    elseif kind == "Double" then
        HudFeed.say("Your first run today: everything pays double", "Success")
    elseif kind == "Coming" then
        isComing = true
        refreshDoors()
        DungeonFriends.onRemote(kind, a, b)
    elseif kind == "Down" or kind == "Helped" or kind == "Follow" or kind == "Waits" or kind == "Parted" then
        DungeonFriends.onRemote(kind, a, b)
    elseif kind == "Fx" then
        if a == "Mending" then
            isMended = true
            HudFeed.say("Your second mending got you up again", "Success")
            writeLine()
        end
        DungeonBlessings.show(a, b, c)
    elseif kind == "Twist" then
        DungeonTwistFx.show(a, b, c, d)
    elseif kind == "Armour" and type(a) == "table" and typeof(b) == "Vector3" then
        onArmour(a :: any, b)
    elseif kind == "Open" and typeof(a) == "Vector3" then
        SoundPlayer.play(Sfx.dungeon.gateLifts, a)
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
    DungeonScenery.start()
    HallsWater.start()
    DuelistActor.start()
    KingActor.start()
    SentinelActor.start()
    DungeonStoneController.start()
    DungeonFriends.start(function(userId: number)
        ask("Help", userId)
    end)
    event.OnClientEvent:Connect(onRemote)
    for _, mark in CollectionService:GetTagged("DungeonDoor") do
        setUpDoor(mark)
    end
    CollectionService:GetInstanceAddedSignal("DungeonDoor"):Connect(setUpDoor)
    StateController.subscribe(refreshDoors)
    workspace:GetAttributeChangedSignal(TEST_OPEN):Connect(refreshDoors)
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
