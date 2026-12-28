--!strict

--[[
    Runs through the Buried Foundry, the dungeon under the Gate Lion's hall (rules:
    Shared/Dungeon/Dungeon, rooms: World/DungeonBuild, docs 20-Dungeon.md).

    Whoever has beaten the Lion can go down through the door beside him (tag "DungeonDoor"), as
    often as they like; once they have been down there, also by the stone in the Camp
    (World/DungeonStone). Every run has its own rooms, far from the valley, built one at a time as
    it goes on: the gate falls shut behind you, the machines come in waves (EnemyService makes
    them to order), and when the last one is down there is a gate ahead that lifts, or two to
    choose from (Shared/Dungeon/Ways). The first run of a day pays double, and a second mending
    from the Salvager's counter (WeeklyGoods) gets you up again once. After each boss a light
    offers the way back up. Whoever falls wakes where they went in. How far they came is written
    down after every room, so nothing is lost when somebody leaves the game, and it goes onto the
    boards (DungeonBoards) after every boss and at the end.

    Up to four go down together (rules: Shared/Dungeon/Party): whoever wants to go down while
    others stand near waits a moment, and they can come along. They share the rooms, the clock and
    the gates; each has blessings, armour and pay of their own. Whoever is felled while a friend
    still stands lies there (Downed) until one helps them up or the room is cleared. The boards
    are only for those who go alone.

    Studio aids (Workspace attributes):
    - TestDungeon: tick it to go straight in, everybody who is there, whatever you have beaten. It
      unticks itself.
    - TestDungeonOpen: tick it, and everybody who is there has beaten the Lion and knows the way
      (for the new players of a test with several clients). It unticks itself.
    - TestDungeonRoom: the room that run starts in (4 is the first boss, 5 the second floor).
    - TestDungeonEasy: everything in there has a tenth of its health.
    - TestDungeonTwist: the twist every boss has (its name, such as Burning; empty: as usual).
    - TestDungeonGate: what waits behind the gate straight ahead (Machines, Swarm, Champion or
      Quiet; empty: as usual).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Blessings = require(Shared.Dungeon.Blessings)
local Dungeon = require(Shared.Dungeon.Dungeon)
local Enemies = require(Shared.Config.Enemies)
local Inventory = require(Shared.Inventory.Inventory)
local Items = require(Shared.Config.Items)
local Party = require(Shared.Dungeon.Party)
local PlayerFlags = require(Shared.Config.PlayerFlags)
local Remotes = require(Shared.Net.Remotes)
local Twists = require(Shared.Dungeon.Twists)
local Ways = require(Shared.Dungeon.Ways)
local WeeklyGoods = require(Shared.Expeditions.WeeklyGoods)
local DuelFight = require(Shared.Config.DuelFight)
local BruteFight = require(Shared.Combat.BruteFight)
local KingFight = require(Shared.Config.KingFight)
local PairFight = require(Shared.Config.PairFight)

local Brute = require(script.Parent.Parent.Boss.Brute)
local Duelist = require(script.Parent.Parent.Boss.Duelist)
local ArmourService = require(script.Parent.ArmourService)
local Downed = require(script.Parent.Downed)
local DungeonBoards = require(script.Parent.DungeonBoards)
local DungeonBuild = require(script.Parent.Parent.World.DungeonBuild)
local DungeonPowers = require(script.Parent.DungeonPowers)
local DungeonTwists = require(script.Parent.DungeonTwists)
local EnemyService = require(script.Parent.EnemyService)
local ExpeditionService = require(script.Parent.ExpeditionService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Proximity = require(script.Parent.Proximity)
local Travel = require(script.Parent.Travel)

local NEEDS: PlayerFlags.FlagId = "GateLionDefeated"
-- A little more than the prompts allow, for a slow connection.
local SLACK = 8
-- Each run stands this high over the last, far east of the valley.
local FIRST_PLACE, APART, MOST_RUNS = Vector3.new(9000, 100, 0), 400, 8
local WATCH_SECONDS = 0.2
-- The gate has fallen shut before the first wave, and a glow shows where each machine comes out.
local BEFORE_FIRST, BETWEEN_WAVES, GLOW_SECONDS = 1.2, 1, 1
-- The boss falls apart before the gate lifts.
local AFTER_LAST, AFTER_BOSS = 0.6, 2
-- After a fall the rooms are cleared away when the screen is dark. A way up takes this long at most.
local CLEAR_AFTER_FALL, OVER_AT_LAST = 3.2, 10
-- Lower than this under the room they are in, somebody has fallen out of it.
local FALLEN_OUT = 25
-- What a boss leaves comes up this far from where it fell.
local LEFT_AWAY = 7
-- A leap lands at least this far from the scenery, for a machine of its usual size.
local LANDS_AWAY = 2.5
local TEST, TEST_ROOM, TEST_EASY = "TestDungeon", "TestDungeonRoom", "TestDungeonEasy"
local TEST_OPEN = "TestDungeonOpen"
local TEST_TWIST, TEST_GATE, INFINITE = "TestDungeonTwist", "TestDungeonGate", "InfiniteHealth"
-- The room behind a gate is there this long before the gate lifts, and the next blessings of a
-- champion come so long after the first.
local BEFORE_GATE, NEXT_BLESSINGS = 0.6, 0.9
-- In a quiet room nothing happens for this long.
local QUIET_SECONDS = 2.5
-- What a boss calls climbs out this far from it (studs, for one of its usual size).
local CLIMBS_OUT = 7
-- With the Hasty twist a boss with a mind of its own takes this share of its time for everything.
local HASTY_PACE = 0.8

-- One of those who are down there together.
type Member = {
    player: Player,
    -- They stand in the rooms, and are no longer on the way down.
    isHere: boolean,
    -- The most rooms they had ever cleared before this run, and whether this is their best now.
    best: number,
    isBest: boolean,
    -- The first run of the day pays more: so many times the usual.
    pays: number,
    -- Their second mending has been used.
    isMended: boolean,
    -- The blessings there are for them to choose from now, and where those stand.
    offer: { Blessings.BlessingId },
    offerAt: { Vector3 },
    -- How many more times they choose after this one.
    offersLeft: number,
    -- Where they stand when they come back up (nil: at the door).
    back: CFrame?,
}

type Run = {
    -- Everybody who is still in it, and the same as players.
    members: { Member },
    players: () -> { Player },
    slot: number,
    folder: Folder,
    random: Random,
    isLive: boolean,
    -- The room they are in (from 1; 0 before the first), and how many they have cleared.
    number: number,
    cleared: number,
    -- The seconds of fighting so far.
    seconds: number,
    -- How the path has turned on this floor, up to the last room that stands (Dungeon.turn).
    heading: number,
    room: DungeonBuild.Room?,
    -- (nil as long as they have to choose between two gates.)
    nextRoom: DungeonBuild.Room?,
    -- What waits in the next one, or in the one they are in once they are inside.
    way: Ways.WayId,
    -- What is written over the gates they can choose from now.
    ways: { Ways.WayId },
    hadQuiet: boolean,
    -- The rooms still standing, oldest first.
    standing: { DungeonBuild.Room },
    machines: { [EnemyService.Enemy]: boolean },
    -- The big ones among them that move themselves.
    brutes: { [EnemyService.Enemy]: Brute.Brute },
    -- A light to go up by is there.
    canGoUp: boolean,
    light: Vector3?,
    -- The twists that have come in this run, and what the fight under way has of one.
    twists: { [string]: boolean },
    twist: DungeonTwists.Fight?,
    -- Where the last machine fell.
    fellAt: Vector3?,
    -- It began in the first room and with one player, so it counts for the boards.
    isWhole: boolean,
}

-- Something to bring out, with its strong moves (nil: the one it has) and a mind of its own.
type Body = { definition: Enemies.EnemyDefinition, moves: { Enemies.Special }?, mind: Dungeon.Mind? }

-- The big ones that move themselves, and how each of them fights.
local FIGHTS: { [string]: BruteFight.Fight } = {
    King = KingFight,
    Glaive = PairFight.Glaive,
    Shield = PairFight.Shield,
}

local function ownOf(mind: Dungeon.Mind): EnemyService.Own
    local fight: BruteFight.Fight? = FIGHTS[mind]
    if fight == nil then
        return { kind = DuelFight.Kind, build = Duelist.build, stays = DuelFight.FallSeconds }
    end
    return {
        kind = fight.kind,
        build = function(position: Vector3, scale: number)
            return Brute.build(fight, position, scale)
        end,
        stays = fight.stays,
    }
end

local DungeonService = {}

local runs: { [Player]: Run } = {}
local slots: { [number]: boolean } = {}
-- Those who wait at a way down until the others have come.
local gatherings: { [Instance]: { Player } } = {}

local function tell(player: Player, kind: string, ...: any)
    if player.Parent ~= nil then
        Net.event(Remotes.Dungeon):FireClient(player, kind, ...)
    end
end

local function tellAll(r: Run, kind: string, ...: any)
    for _, player in r.players() do
        tell(player, kind, ...)
    end
end

local function memberOf(r: Run, player: Player): Member?
    for _, member in r.members do
        if member.player == player then
            return member
        end
    end
    return nil
end

-- Those who are on their feet down there, except for one.
local function standing(r: Run, except: Player?): { Member }
    local list: { Member } = {}
    for _, member in r.members do
        if member.player ~= except and Downed.standingRoot(member.player) ~= nil then
            table.insert(list, member)
        end
    end
    return list
end

-- Whether this way down is only for those who have been there before.
local function isShortcut(mark: Instance): boolean
    return mark:GetAttribute("KnowsTheWay") == true
end

local function outsideOf(mark: Instance): CFrame?
    local at = mark:GetAttribute("Outside")
    return if typeof(at) == "CFrame" then at else nil
end

-- In front of the door in the Lion's hall, or of the stone in a place without a temple.
local function outside(): CFrame?
    local at: CFrame? = nil
    for _, mark in CollectionService:GetTagged("DungeonDoor") do
        if at == nil or not isShortcut(mark) then
            at = outsideOf(mark) or at
        end
    end
    return at
end

local function humanoidOf(player: Player): Humanoid?
    local character = player.Character
    return if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
end

local function countOf(r: Run): number
    local count = 0
    for _ in r.machines do
        count += 1
    end
    return count
end

-- Takes a run's rooms and machines away.
local function clearAway(r: Run)
    if r.folder.Parent == nil then
        return
    end
    for machine in r.machines do
        EnemyService.remove(machine)
    end
    table.clear(r.machines)
    r.folder:Destroy()
    slots[r.slot] = nil
end

local function writeOnBoards(r: Run, player: Player)
    if r.isWhole then
        DungeonBoards.record(player, r.cleared, r.seconds)
    end
end

-- The run is over for one of them: they fell, went up by the light, or left. It goes on for the
-- others, and ends with the last.
local function leave(r: Run, member: Member, how: "Fell" | "Up" | "Gone")
    local at = table.find(r.members, member)
    if at == nil then
        return
    end
    table.remove(r.members, at)
    local player = member.player
    local isLast = #r.members == 0
    if isLast then
        r.isLive = false
        if r.twist ~= nil then
            DungeonTwists.stop(r.twist)
            r.twist = nil
        end
    end
    runs[player] = nil
    DungeonPowers.stop(player)
    writeOnBoards(r, player)
    tellAll(r, "Parted", player.DisplayName, how)
    if #standing(r) == 0 then
        -- Nobody is left to help those who lie there.
        for _, other in r.members do
            local humanoid = if Downed.is(other.player) then humanoidOf(other.player) else nil
            if humanoid ~= nil then
                humanoid.Health = 0
            end
        end
    end
    local function clearRooms()
        if isLast then
            clearAway(r)
        end
    end
    if how == "Gone" then
        clearRooms()
        return
    end
    local cleared, seconds = r.cleared, r.seconds
    local isOver = false
    local function over()
        if isOver then
            return
        end
        isOver = true
        player:SetAttribute(Dungeon.Attribute, nil)
        clearRooms()
        tell(player, "Over", cleared, seconds, member.isBest)
    end
    local to = member.back or outside()
    if how == "Up" then
        Downed.raise(player, Party.HelpShare)
        if to == nil then
            -- No temple in this place (its kit isn't imported): back to the Camp.
            player:LoadCharacterAsync()
            over()
        else
            Travel.go(player, to, Net.event(Remotes.Dungeon), "Leave", "Left", over)
            -- (If they fell on the way up.)
            task.delay(OVER_AT_LAST, over)
        end
        return
    end
    -- The screen is dark by now, and whoever leaves instead of waking up leaves no rooms behind.
    task.delay(CLEAR_AFTER_FALL, clearRooms)
    player.CharacterAdded:Once(function(character: Model)
        local root = character:WaitForChild("HumanoidRootPart", 10)
        -- (Roblox puts them on the Camp's pad first.)
        task.wait(0.3)
        if root ~= nil and to ~= nil then
            pcall(function()
                player:RequestStreamAroundAsync(to.Position, 3)
            end)
            character:PivotTo(to)
        end
        over()
    end)
end

local function isEasy(): boolean
    return RunService:IsStudio() and workspace:GetAttribute(TEST_EASY) == true
end

-- Where so many machines climb out round this one, from its left side round behind it to its right.
local function around(r: Run, room: DungeonBuild.Room, from: EnemyService.Enemy, count: number): { Vector3 }
    local at, look = from.root.Position, from.root.CFrame
    local away = CLIMBS_OUT * from.root.Size.Y / KingFight.tall
    local list: { Vector3 } = {}
    for i = 1, count do
        local turn = math.rad(-110 + 220 * (if count > 1 then (i - 1) / (count - 1) else 0.5))
        local out = look:VectorToWorldSpace(Vector3.new(math.sin(turn), 0, math.cos(turn)))
        local spot = DungeonBuild.clamp(room, at + out * away * r.random:NextNumber(0.9, 1.3), LANDS_AWAY)
        table.insert(list, Vector3.new(spot.X, room.entry.Position.Y, spot.Z))
    end
    return list
end

-- Makes machines, after a glow has shown where. A boss's bodies have its twist in them; those
-- it calls (`isHelp`) only what happens when they fall. `caller`: they come out round this one.
local function bringOut(r: Run, bodies: { Body }, isHelp: boolean?, caller: EnemyService.Enemy?): { EnemyService.Enemy }
    local room = r.room
    local list: { EnemyService.Enemy } = {}
    if room == nil then
        return list
    end
    local theirs: { Vector3 } = {}
    for _, player in r.players() do
        local root = Travel.livingRoot(player)
        if root ~= nil then
            table.insert(theirs, root.Position)
        end
    end
    local spots = if caller ~= nil
        then around(r, room, caller, #bodies)
        else DungeonBuild.spots(room, #bodies, theirs, r.random)
    tellAll(r, "Wave", spots, GLOW_SECONDS)
    task.wait(GLOW_SECONDS)
    if not r.isLive then
        return list
    end
    local twist = r.twist
    for i, body in bodies do
        local changed = table.clone(body.definition)
        local share = Party.health(#r.members) * (if isEasy() then 0.1 else 1)
        changed.health = math.max(1, math.round(changed.health * share))
        local definition: Enemies.EnemyDefinition = table.freeze(changed)
        local machine: EnemyService.Enemy
        local moved = if twist ~= nil and not isHelp
            then function(special: Enemies.Special, from: Vector3, to: Vector3)
                DungeonTwists.moved(twist, special, from, to)
            end
            else nil
        machine = EnemyService.spawn({
            own = if body.mind ~= nil then ownOf(body.mind) else nil,
            definition = definition,
            at = spots[i],
            moves = body.moves,
            -- Never in the scenery at the sides, where a big one would get stuck.
            landing = function(point: Vector3): Vector3
                return DungeonBuild.clamp(room, point, LANDS_AWAY * definition.scale)
            end,
            hurts = function(player: Player, amount: number): number
                return DungeonPowers.hurts(player, machine, amount)
            end,
            dodged = DungeonPowers.dodged,
            takes = if isHelp
                then nil
                else function(amount: number, player: Player): number
                    local brute: Brute.Brute? = r.brutes[machine]
                    local left = if brute ~= nil then Brute.takes(brute, amount, player) else amount
                    return if twist ~= nil then DungeonTwists.takes(twist, machine, left) else left
                end,
            struckHard = if isHelp
                then nil
                else function(player: Player)
                    local brute: Brute.Brute? = r.brutes[machine]
                    if brute ~= nil then
                        Brute.struckHard(brute)
                    end
                    if twist ~= nil then
                        DungeonTwists.struckHard(twist, machine, player)
                    end
                end,
            moved = moved,
            pays = function(): { [Player]: number }
                local times: { [Player]: number } = {}
                for _, member in r.members do
                    times[member.player] = member.pays
                end
                return times
            end,
            fallen = function(by: Player)
                r.machines[machine] = nil
                r.brutes[machine] = nil
                r.fellAt = machine.root.Position
                tellAll(r, "Count", countOf(r))
                DungeonPowers.fell(by, machine.root.Position, definition.health)
                if twist ~= nil and isHelp then
                    local at = machine.root.Position
                    DungeonTwists.helperFell(twist, Vector3.new(at.X, room.entry.Position.Y, at.Z))
                end
            end,
        })
        r.machines[machine] = true
        table.insert(list, machine)
        local mind = body.mind
        if mind == nil then
            continue
        end
        local function clamp(point: Vector3, margin: number): Vector3
            return DungeonBuild.clamp(room, point, margin)
        end
        local pace = if twist ~= nil and twist.id == "Hasty" then HASTY_PACE else 1
        local fight: BruteFight.Fight? = FIGHTS[mind]
        if fight == nil then
            Duelist.begin({
                enemy = machine,
                players = r.players,
                clamp = clamp,
                ground = room.entry.Position.Y,
                pace = pace,
                moves = body.moves or {},
                moved = moved or function() end,
            })
        else
            r.brutes[machine] = Brute.begin({
                enemy = machine,
                players = r.players,
                fight = fight,
                clamp = clamp,
                ground = room.entry.Position.Y,
                pace = pace,
                moves = body.moves or {},
                moved = moved or function() end,
            })
        end
    end
    tellAll(r, "Count", countOf(r))
    return list
end

-- Waits until every machine is down. False if the run ended first.
local function untilClear(r: Run, each: (() -> ())?): boolean
    while r.isLive and next(r.machines) ~= nil do
        if each ~= nil then
            each()
        end
        task.wait(WATCH_SECONDS)
    end
    return r.isLive
end

local function fightMachines(r: Run): boolean
    task.wait(BEFORE_FIRST)
    local floor = Dungeon.floorAt(r.number)
    for i, wave in Ways.waves(r.way, r.number, r.random:NextNumber()) do
        if i > 1 then
            task.wait(BETWEEN_WAVES)
        end
        if not r.isLive then
            return false
        end
        local bodies: { Body } = {}
        for _, machine in wave do
            table.insert(bodies, { definition = Dungeon.machine(machine, floor), moves = nil })
        end
        bringOut(r, bodies)
        if not untilClear(r) then
            return false
        end
    end
    return r.isLive
end

-- The twist of the boss in this room: none the first time one of them meets it. A champion always
-- has one.
local function twistFor(r: Run, boss: Dungeon.Boss, isChampion: boolean): Twists.TwistId?
    if RunService:IsStudio() then
        local given = workspace:GetAttribute(TEST_TWIST)
        if Twists.isTwist(given) then
            return given :: any
        end
    end
    for _, player in r.players() do
        local data = PlayerDataService.getData(player)
        if data == nil or (not isChampion and data.Dungeon.rooms < r.number) then
            return nil
        end
    end
    local id: Twists.TwistId? = Twists.draw(boss, r.twists, r.random:NextNumber())
    if id ~= nil then
        r.twists[id] = true
    end
    return id
end

-- The floor's boss, or a champion.
local function fightBoss(r: Run, boss: Dungeon.Boss, isChampion: boolean): boolean
    task.wait(BEFORE_FIRST)
    local floor = Dungeon.floorAt(r.number)
    local definition, moves = Dungeon.bossBody(boss, floor)
    local id: Twists.TwistId? = twistFor(r, boss, isChampion)
    local name, title, callCount = boss.name, boss.title, boss.callCount
    if id ~= nil then
        definition, moves = Twists.body(id, definition, moves)
        name, title = Twists.called(id, boss), Twists.get(id).words
        local named = table.clone(definition)
        named.displayName = name
        definition = table.freeze(named)
        r.twist = DungeonTwists.begin(r.players, id, definition.damage)
        if id == "Loud" then
            callCount *= Twists.Loud
        end
    end
    local orders: { Body } = {}
    for i = 1, boss.count do
        table.insert(orders, { definition = definition, moves = moves, mind = Dungeon.mindOf(boss, i) })
    end
    if id == "Doubled" then
        local smaller, itsMoves = Twists.copy(definition, moves)
        table.insert(orders, { definition = smaller, moves = itsMoves, mind = Dungeon.mindOf(boss, 1) })
    end
    local bodies = bringOut(r, orders)
    if #bodies == 0 then
        return false
    end
    local twist = r.twist
    if twist ~= nil then
        DungeonTwists.has(twist, bodies)
    end
    if boss.count == 2 and bodies[2] ~= nil then
        local one, two = r.brutes[bodies[1]], r.brutes[bodies[2]]
        if one ~= nil and two ~= nil then
            Brute.pair(one, two)
        end
    end
    -- However many bodies it has, they share one bar.
    local function health(): number
        local left = 0
        for _, enemy in bodies do
            left += math.max(enemy.health, 0)
        end
        return left
    end
    local full = health()
    local words = boss.words
    for _, member in r.members do
        local greeting = Dungeon.greeting(boss, r.number, member.best)
        local says = if words ~= nil then { greeting, words.last } else nil
        tell(member.player, "Boss", name, title, boss.calls, says)
    end
    for _, enemy in bodies do
        enemy.model:GetAttributeChangedSignal("Health"):Connect(function()
            tellAll(r, "BossHealth", health() / full)
        end)
    end
    local called = 0
    local won = untilClear(r, function()
        local left = health()
        -- It calls for help, but never as it falls.
        local at: number? = boss.calls[called + 1]
        if at ~= nil and left > 0 and left <= full * at then
            called += 1
            local small: { Body } = {}
            for _ = 1, callCount do
                local machine = Dungeon.machine({ type = "Scavenger", variant = "Small" }, floor)
                table.insert(small, { definition = machine })
            end
            -- (The first of its bodies that still stands calls, if it can.)
            local first: EnemyService.Enemy? = nil
            for _, enemy in bodies do
                if first == nil and r.brutes[enemy] ~= nil then
                    first = enemy
                end
            end
            if first ~= nil then
                Brute.call(r.brutes[first], function()
                    bringOut(r, small, true, first)
                end)
            else
                task.spawn(bringOut, r, small, true)
            end
        end
    end)
    if twist ~= nil then
        DungeonTwists.stop(twist)
        r.twist = nil
    end
    return won
end

-- Builds the room behind this way out of the last one.
local function build(r: Run, number: number, exit: DungeonBuild.Exit): DungeonBuild.Room
    r.heading += exit.turn
    local turns = Ways.turns(number, r.heading, r.random:NextNumber())
    local isBoss, floor = Dungeon.isBossRoom(number), Dungeon.floorAt(number)
    local room = DungeonBuild.room(exit.nextEntry, `Room{number}`, floor, isBoss, turns, r.random, r.folder)
    table.insert(r.standing, room)
    while #r.standing > 3 do
        local oldest = table.remove(r.standing, 1)
        if oldest ~= nil then
            oldest.folder:Destroy()
        end
    end
    return room
end

-- The fight is over: whoever lies there gets up, and all of them mend a little.
local function rest(r: Run, share: number)
    for _, player in r.players() do
        Downed.raise(player, Party.HelpShare)
        local humanoid = humanoidOf(player)
        if humanoid ~= nil and humanoid.Health > 0 then
            humanoid.Health = Dungeon.rested(humanoid.Health, humanoid.MaxHealth, share)
        end
    end
end

-- Three blessings for one of them to choose from, side by side in the middle of the room they have
-- cleared. (Everybody has three of their own there, and sees no others.)
local function offerBlessings(r: Run, member: Member, room: DungeonBuild.Room)
    local held = DungeonPowers.held(member.player)
    member.offer = Blessings.offer(held, function()
        return r.random:NextNumber()
    end)
    member.offerAt = DungeonBuild.choices(room, #member.offer)
    if #member.offer > 0 then
        tell(member.player, "Bless", member.offer, member.offerAt)
    end
end

-- Two gates to choose from: what waits behind each is written over it.
local function offerWays(r: Run, room: DungeonBuild.Room)
    r.ways = Ways.offer(r.hadQuiet, function()
        return r.random:NextNumber()
    end)
    local wanted = if RunService:IsStudio() then workspace:GetAttribute(TEST_GATE) else nil
    if Ways.isWay(wanted) and r.ways[1] ~= wanted then
        r.ways = { wanted :: any, r.ways[1] }
    end
    local at: { Vector3 } = {}
    for i, id: Ways.WayId in r.ways do
        local exit = room.exits[i]
        DungeonBuild.sign(exit.gate, Color3.fromHex(Ways.get(id).colorHex))
        table.insert(at, exit.gate.at.Position)
    end
    tellAll(r, "Ways", r.ways, at)
end

-- One of them opens one of the two, and the other stays shut.
local function takeWay(r: Run, player: Player, index: number)
    local room = r.room
    local id: Ways.WayId? = r.ways[index]
    local root = Travel.livingRoot(player)
    if room == nil or id == nil or root == nil or r.nextRoom ~= nil then
        return
    end
    local exit = room.exits[index]
    if (root.Position - exit.gate.at.Position).Magnitude > Ways.Reach + SLACK then
        return
    end
    r.ways, r.way = {}, id
    r.hadQuiet = r.hadQuiet or id == "Quiet"
    r.nextRoom = build(r, r.number + 1, exit)
    tellAll(r, "Way", id)
    task.wait(BEFORE_GATE)
    if r.isLive then
        DungeonBuild.move(exit.gate, true)
        tellAll(r, "Open", exit.gate.at.Position)
    end
end

-- Nothing comes. After a while they find what there is.
local function restAWhile(r: Run): boolean
    task.wait(QUIET_SECONDS)
    if not r.isLive then
        return false
    end
    for _, member in r.members do
        local found: Inventory.Cost = {}
        for item: Items.ItemId, amount in Ways.found(Dungeon.floorAt(r.number)) do
            found[item] = amount * member.pays
        end
        ArmourService.pay(member.player, found)
        tell(member.player, "Found", found)
    end
    return true
end

-- What the boss leaves for one of them comes out of the floor between it and them.
local function leaveArmour(r: Run, member: Member, room: DungeonBuild.Room)
    local left = ArmourService.drop(member.player, Dungeon.floorAt(r.number), member.pays)
    if left == nil then
        return
    end
    local ground = room.entry.Position.Y
    local middle = room.entry * Vector3.new(0, 0, -room.deep / 2)
    local fell = r.fellAt or middle
    local root = Travel.livingRoot(member.player)
    local towards = (if root ~= nil then root.Position else middle) - fell
    local flat = Vector3.new(towards.X, 0, towards.Z)
    local out = if flat.Magnitude > 0.1 then flat.Unit * math.min(flat.Magnitude, LEFT_AWAY) else Vector3.zero
    local at = DungeonBuild.clamp(room, fell + out, LANDS_AWAY)
    tell(member.player, "Armour", left, Vector3.new(at.X, ground, at.Z))
end

-- The next room, once there is one and all of them are inside. nil if the run ended first. Whoever
-- is slow is brought after the others.
local function untilInside(r: Run): DungeonBuild.Room?
    local since: number? = nil
    while r.isLive do
        local room = r.nextRoom
        local inside: { Player }, behind: { Member } = {}, {}
        for _, member in r.members do
            local root = Travel.livingRoot(member.player)
            if root ~= nil and room ~= nil and member.isHere and DungeonBuild.isInside(room, root.Position) then
                table.insert(inside, member.player)
            else
                table.insert(behind, member)
            end
        end
        if room ~= nil and #inside > 0 and #behind == 0 then
            return room
        elseif room ~= nil and #inside > 0 then
            if since == nil then
                since = os.clock()
                for _, member in behind do
                    tell(member.player, "Follow", inside[1].DisplayName, Party.FollowSeconds)
                end
                for _, player in inside do
                    tell(player, "Waits", behind[1].player.DisplayName)
                end
            elseif os.clock() - since > Party.FollowSeconds then
                for _, member in behind do
                    local character = member.player.Character
                    if character ~= nil and member.isHere and Travel.livingRoot(member.player) ~= nil then
                        character:PivotTo(Travel.beside(member.player, room.entry * CFrame.new(0, 4, -12)))
                    end
                end
                return room
            end
        end
        task.wait(WATCH_SECONDS)
    end
    return nil
end

-- One room: they walk in, the gate falls, they fight, and the way on opens.
local function playRoom(r: Run)
    local room = untilInside(r)
    if room == nil then
        return
    end
    r.number += 1
    r.canGoUp, r.light = false, nil
    r.room = room
    local number, way = r.number, Ways.get(r.way)
    for _, member in r.members do
        member.offer, member.offerAt, member.offersLeft = {}, {}, 0
        member.player:SetAttribute(Dungeon.Attribute, number)
    end
    DungeonBuild.move(room.back, false)
    -- Where there is one way on, the next room stands ready behind its gate.
    local only = if #room.exits == 1 then room.exits[1] else nil
    r.nextRoom = if only ~= nil then build(r, number + 1, only) else nil
    tellAll(r, "Room", number, r.seconds, room.back.at.Position, way.id)

    local began = os.clock()
    local isBoss = Dungeon.isBossRoom(number)
    if isBoss then
        -- (One more on the next floor.)
        r.hadQuiet = false
    end
    local won
    if isBoss then
        won = fightBoss(r, Dungeon.bossOf(Dungeon.floorAt(number)), false)
    elseif way.id == "Champion" then
        won = fightBoss(r, Dungeon.champion(r.random:NextNumber()), true)
    elseif way.id == "Quiet" then
        won = restAWhile(r)
    else
        won = fightMachines(r)
    end
    if not won then
        return
    end
    -- (Only the fighting is timed.)
    r.seconds += if way.id == "Quiet" then 0 else os.clock() - began
    r.cleared += 1
    r.way = "Machines"
    for _, member in r.members do
        local data = PlayerDataService.getData(member.player)
        if data == nil then
            continue
        end
        local result: Dungeon.Result = { rooms = r.cleared, seconds = r.seconds }
        member.isBest = Dungeon.record(data.Dungeon, result) or member.isBest
        if isBoss and member.pays > 1 then
            -- (Whoever falls before the first boss has their double pay still to come.)
            data.Dungeon.day = ExpeditionService.today()
        end
        PlayerDataService.replicate(member.player)
    end
    rest(r, if isBoss then Dungeon.BossRest else way.rest)
    tellAll(r, "Cleared", number, r.seconds)
    if isBoss then
        for _, member in r.members do
            leaveArmour(r, member, room)
            writeOnBoards(r, member.player)
        end
    end
    task.wait(if isBoss then AFTER_BOSS else AFTER_LAST)
    if not r.isLive then
        return
    end
    if isBoss then
        local light = room.entry * Vector3.new(0, 0, -room.deep / 2)
        r.canGoUp, r.light = true, light
        tellAll(r, "Light", light)
    end
    for _, member in r.members do
        member.offersLeft = if isBoss then 1 else way.blessings
        if member.offersLeft > 0 then
            member.offersLeft -= 1
            offerBlessings(r, member, room)
        end
    end
    if only ~= nil then
        DungeonBuild.move(only.gate, true)
        tellAll(r, "Open", only.gate.at.Position)
    else
        offerWays(r, room)
    end
end

-- Somebody who got out of the rooms is put back into the one they were in.
local function keepInside(r: Run, player: Player)
    local root = Travel.livingRoot(player)
    local next = r.nextRoom
    local room = r.room or next
    local character = player.Character
    if root == nil or character == nil or room == nil or Travel.isTravelling(player) then
        return
    end
    local lowest = math.min(room.entry.Position.Y, if next ~= nil then next.entry.Position.Y else math.huge)
    if root.Position.Y < lowest - FALLEN_OUT then
        root.AssemblyLinearVelocity = Vector3.zero
        character:PivotTo(room.entry * CFrame.new(0, 4, -10))
    end
end

-- A blow would fell this one. Their second mending gets them up, once a run and if they have one;
-- or they lie there as long as a friend still stands.
local function felled(r: Run, member: Member): DungeonPowers.Felled
    local player, room = member.player, r.room
    if RunService:IsStudio() and workspace:GetAttribute(INFINITE) == true then
        return "Falls"
    end
    local data = PlayerDataService.getData(player)
    if data ~= nil and not member.isMended and WeeklyGoods.useMending(data.Goods) then
        member.isMended = true
        PlayerDataService.replicate(player)
        return "Mending"
    end
    if room == nil or #standing(r, player) == 0 then
        return "Falls"
    end
    Downed.put(player, room.entry.Position.Y)
    tellAll(r, "Down", player.DisplayName)
    return "Down"
end

-- One of them helps another one up.
local function help(r: Run, player: Player, userId: number)
    local root = Downed.standingRoot(player)
    for _, member in r.members do
        local other = member.player
        local lies = if Downed.is(other) then Travel.livingRoot(other) else nil
        if other.UserId ~= userId or lies == nil or root == nil then
            continue
        end
        if (lies.Position - root.Position).Magnitude <= Party.HelpReach + SLACK then
            Downed.raise(other, Party.HelpShare)
            tellAll(r, "Helped", other.DisplayName, player.DisplayName)
        end
    end
end

-- They go down, from the first of them on. `back`: where they come up again.
local function begin(players: { Player }, startAt: number, back: CFrame?)
    local slot = 1
    while slots[slot] do
        slot += 1
    end
    local members: { Member } = {}
    for _, player in players do
        local data = PlayerDataService.getData(player)
        if data == nil or Travel.livingRoot(player) == nil or runs[player] ~= nil or Travel.isTravelling(player) then
            continue
        end
        if slot > MOST_RUNS then
            PlayerDataService.notify(player, "The Foundry is full. Wait until somebody comes back up.", "Warning")
            continue
        end
        local isDouble = Dungeon.paysDouble(data.Dungeon, ExpeditionService.today())
        table.insert(members, {
            player = player,
            isHere = false,
            best = data.Dungeon.rooms,
            isBest = false,
            pays = if isDouble then Dungeon.DoublePay else 1,
            isMended = false,
            offer = {},
            offerAt = {},
            offersLeft = 0,
            back = if back ~= nil then Travel.beside(player, back) else nil,
        })
        data.Dungeon.runs += 1
    end
    if #members == 0 then
        return
    end
    slots[slot] = true
    local folder = Instance.new("Folder")
    folder.Name = `Dungeon{slot}`
    folder.Parent = workspace
    local entry = CFrame.new(FIRST_PLACE + Vector3.yAxis * APART * (slot - 1))
    local random = Random.new()
    local floor = Dungeon.floorAt(startAt)
    local isBoss = Dungeon.isBossRoom(startAt)
    local turns = Ways.turns(startAt, 0, random:NextNumber())
    local first = DungeonBuild.room(entry, `Room{startAt}`, floor, isBoss, turns, random, folder)
    local r: Run = {
        members = members,
        players = function(): { Player }
            local list: { Player } = {}
            for _, member in members do
                table.insert(list, member.player)
            end
            return list
        end,
        slot = slot,
        folder = folder,
        random = random,
        isLive = true,
        number = startAt - 1,
        cleared = 0,
        seconds = 0,
        heading = 0,
        room = nil,
        nextRoom = first,
        way = "Machines",
        ways = {},
        hadQuiet = false,
        standing = { first },
        machines = {},
        brutes = {},
        canGoUp = false,
        light = nil,
        twists = {},
        twist = nil,
        fellAt = nil,
        isWhole = startAt == 1 and #members == 1,
    }
    local landing = DungeonBuild.landing(entry, floor, folder)
    for _, member in table.clone(members) do
        local player = member.player
        runs[player] = r
        DungeonPowers.begin(player, function(): DungeonPowers.Felled
            return felled(r, member)
        end)
        player:SetAttribute(Dungeon.Attribute, startAt - 1)
        local humanoid = humanoidOf(player)
        if humanoid ~= nil then
            humanoid.Died:Once(function()
                leave(r, member, "Fell")
            end)
        end
        local to = if #members > 1 then Travel.beside(player, landing) else landing
        Travel.go(player, to, Net.event(Remotes.Dungeon), "Enter", "Arrived", function()
            member.isHere = true
            if member.pays > 1 then
                tell(player, "Double")
            end
        end)
    end
    task.spawn(function()
        while r.isLive do
            local ok, err = pcall(function(): string?
                playRoom(r)
                return nil
            end)
            if not ok then
                warn(`[DungeonService] {err}`)
                for _, member in table.clone(r.members) do
                    leave(r, member, "Up")
                end
            end
        end
    end)
    task.spawn(function()
        while r.isLive do
            for _, player in r.players() do
                keepInside(r, player)
            end
            task.wait(WATCH_SECONDS * 2)
        end
    end)
end

-- Whether they may take this way down, and stand no further from it than this.
local function mayTake(player: Player, mark: BasePart, reach: number): boolean
    local data = PlayerDataService.getData(player)
    return data ~= nil
        and runs[player] == nil
        and data.Flags[NEEDS] == true
        and (not isShortcut(mark) or data.Dungeon.runs > 0)
        and Proximity.distanceTo(player, mark) <= reach
end

-- The way down they stand at and may take, or nil.
local function wayDown(player: Player): BasePart?
    for _, mark in CollectionService:GetTagged("DungeonDoor") do
        if mark:IsA("BasePart") and mayTake(player, mark, Dungeon.DoorReach + SLACK) then
            return mark
        end
    end
    return nil
end

-- Those who have gathered here go down, as far as they are still near.
local function goDown(mark: BasePart)
    local gathered = gatherings[mark]
    if gathered == nil then
        return
    end
    gatherings[mark] = nil
    mark:SetAttribute(Party.Leader, nil)
    local coming: { Player } = {}
    for _, player in gathered do
        if player.Parent ~= nil and mayTake(player, mark, Party.Near + SLACK) then
            table.insert(coming, player)
        end
    end
    begin(coming, 1, outsideOf(mark))
end

-- The others who stand near and could come along.
local function othersNear(mark: BasePart, gathered: { Player }): number
    local count = 0
    for _, player in Players:GetPlayers() do
        if table.find(gathered, player) == nil and mayTake(player, mark, Party.Near) then
            count += 1
        end
    end
    return count
end

-- Alone they go down at once. With others near they wait for those, who can come along; pressed
-- again by the first of them, or once nobody else is near or there is no room, they go.
local function gather(player: Player, mark: BasePart)
    local gathered = gatherings[mark]
    if gathered ~= nil and table.find(gathered, player) ~= nil then
        if gathered[1] == player then
            goDown(mark)
        end
        return
    end
    if gathered == nil then
        local begun = { player }
        if othersNear(mark, begun) == 0 then
            begin(begun, 1, outsideOf(mark))
            return
        end
        gathered = begun
        gatherings[mark] = begun
        mark:SetAttribute(Party.LeaderName, player.DisplayName)
        mark:SetAttribute(Party.Goes, workspace:GetServerTimeNow() + Party.GatherSeconds)
        mark:SetAttribute(Party.Count, 1)
        -- (Last: the screens look when this changes.)
        mark:SetAttribute(Party.Leader, player.UserId)
        task.delay(Party.GatherSeconds, function()
            if gatherings[mark] == begun then
                goDown(mark)
            end
        end)
        return
    end
    table.insert(gathered, player)
    mark:SetAttribute(Party.Count, #gathered)
    tell(player, "Coming")
    if #gathered >= Party.Most or othersNear(mark, gathered) == 0 then
        goDown(mark)
    end
end

-- One of them takes one of their blessings, and the others are gone.
local function takeBlessing(r: Run, member: Member, index: number)
    local player = member.player
    local id: Blessings.BlessingId? = member.offer[index]
    local at: Vector3? = member.offerAt[index]
    local root = Travel.livingRoot(player)
    if id == nil or at == nil or root == nil then
        return
    end
    if (root.Position - at).Magnitude > Blessings.Reach + SLACK or not DungeonPowers.take(player, id) then
        return
    end
    member.offer, member.offerAt = {}, {}
    tell(player, "Blessed", id)
    local room = r.room
    if member.offersLeft > 0 and room ~= nil then
        member.offersLeft -= 1
        task.wait(NEXT_BLESSINGS)
        if r.room == room and runs[player] == r then
            offerBlessings(r, member, room)
        end
    end
end

local function onRequest(player: Player, what: unknown, which: unknown)
    if what == "In" then
        local mark = wayDown(player)
        if mark ~= nil then
            gather(player, mark)
        end
        return
    end
    local r: Run? = runs[player]
    local member = if r ~= nil then memberOf(r, player) else nil
    if r == nil or member == nil then
        return
    end
    if what == "Up" and r.canGoUp then
        local root, light = Travel.livingRoot(player), r.light
        if root ~= nil and light ~= nil and (root.Position - light).Magnitude <= Dungeon.LightReach + SLACK then
            leave(r, member, "Up")
        end
    elseif type(which) ~= "number" then
        return
    elseif what == "Take" then
        takeBlessing(r, member, which)
    elseif what == "Gate" then
        takeWay(r, player, which)
    elseif what == "Help" then
        help(r, player, which)
    end
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    for _, name in { TEST, TEST_EASY, TEST_OPEN } do
        if workspace:GetAttribute(name) == nil then
            workspace:SetAttribute(name, false)
        end
    end
    for _, name in { TEST_TWIST, TEST_GATE } do
        if workspace:GetAttribute(name) == nil then
            workspace:SetAttribute(name, "")
        end
    end
    if workspace:GetAttribute(TEST_ROOM) == nil then
        workspace:SetAttribute(TEST_ROOM, 1)
    end
    workspace:GetAttributeChangedSignal(TEST_OPEN):Connect(function()
        if workspace:GetAttribute(TEST_OPEN) ~= true then
            return
        end
        workspace:SetAttribute(TEST_OPEN, false)
        for _, player in Players:GetPlayers() do
            local data = PlayerDataService.getData(player)
            if data ~= nil then
                data.Flags[NEEDS] = true
                data.Dungeon.runs = math.max(data.Dungeon.runs, 1)
                PlayerDataService.replicate(player)
            end
        end
    end)
    workspace:GetAttributeChangedSignal(TEST):Connect(function()
        if workspace:GetAttribute(TEST) ~= true then
            return
        end
        workspace:SetAttribute(TEST, false)
        local room = workspace:GetAttribute(TEST_ROOM)
        begin(Players:GetPlayers(), if type(room) == "number" then math.max(1, math.floor(room)) else 1)
    end)
end

function DungeonService.start()
    DungeonPowers.start()
    DungeonBoards.start()
    Net.event(Remotes.Dungeon).OnServerEvent:Connect(onRequest)
    Players.PlayerRemoving:Connect(function(player: Player)
        local r: Run? = runs[player]
        local member = if r ~= nil then memberOf(r, player) else nil
        if r ~= nil and member ~= nil then
            leave(r, member, "Gone")
        end
    end)
    watchStudioAids()
end

return DungeonService
