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

    For now a run is for one player.

    Studio aids (Workspace attributes):
    - TestDungeon: tick it to go straight in, whatever you have beaten. It unticks itself.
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
local TEST_TWIST, TEST_GATE = "TestDungeonTwist", "TestDungeonGate"
-- The room behind a gate is there this long before the gate lifts, and the next blessings of a
-- champion come so long after the first.
local BEFORE_GATE, NEXT_BLESSINGS = 0.6, 0.9
-- In a quiet room nothing happens for this long.
local QUIET_SECONDS = 2.5
-- What a boss calls climbs out this far from it (studs, for one of its usual size).
local CLIMBS_OUT = 7
-- With the Hasty twist a boss with a mind of its own takes this share of its time for everything.
local HASTY_PACE = 0.8

type Run = {
    player: Player,
    slot: number,
    folder: Folder,
    random: Random,
    isLive: boolean,
    -- The room they are in (from 1; 0 before the first), and how many they have cleared.
    number: number,
    cleared: number,
    -- The most rooms they had ever cleared before this run.
    best: number,
    -- The seconds of fighting so far.
    seconds: number,
    isBest: boolean,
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
    -- The first run of the day pays more: so many times the usual.
    pays: number,
    -- The second mending has been used.
    isMended: boolean,
    -- The rooms still standing, oldest first.
    standing: { DungeonBuild.Room },
    machines: { [EnemyService.Enemy]: boolean },
    -- The big ones among them that move themselves.
    brutes: { [EnemyService.Enemy]: Brute.Brute },
    -- A light to go up by is there.
    canGoUp: boolean,
    light: Vector3?,
    -- The blessings there are to choose from now, and where they stand.
    offer: { Blessings.BlessingId },
    offerAt: { Vector3 },
    -- How many more times they choose after this one.
    offersLeft: number,
    -- The twists that have come in this run, and what the fight under way has of one.
    twists: { [string]: boolean },
    twist: DungeonTwists.Fight?,
    -- Where the last machine fell.
    fellAt: Vector3?,
    -- Where they stand when they come back up (nil: at the door), and whether it began in the
    -- first room, so that it counts for the boards.
    back: CFrame?,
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

local function tell(player: Player, kind: string, ...: any)
    if player.Parent ~= nil then
        Net.event(Remotes.Dungeon):FireClient(player, kind, ...)
    end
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

local function writeOnBoards(r: Run)
    if r.isWhole then
        DungeonBoards.record(r.player, r.cleared, r.seconds)
    end
end

-- The run is over: they fell, went up by the light, or left.
local function finish(r: Run, how: "Fell" | "Up" | "Gone")
    if not r.isLive then
        return
    end
    r.isLive = false
    if r.twist ~= nil then
        DungeonTwists.stop(r.twist)
        r.twist = nil
    end
    local player = r.player
    runs[player] = nil
    DungeonPowers.stop(player)
    writeOnBoards(r)
    if how == "Gone" then
        clearAway(r)
        return
    end
    local isOver = false
    local function over()
        if isOver then
            return
        end
        isOver = true
        player:SetAttribute(Dungeon.Attribute, nil)
        clearAway(r)
        tell(player, "Over", r.cleared, r.seconds, r.isBest)
    end
    local to = r.back or outside()
    if how == "Up" then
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
    task.delay(CLEAR_AFTER_FALL, clearAway, r)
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
    local root = Travel.livingRoot(r.player)
    local spots = if caller ~= nil
        then around(r, room, caller, #bodies)
        else DungeonBuild.spots(room, #bodies, if root ~= nil then { root.Position } else {}, r.random)
    tell(r.player, "Wave", spots, GLOW_SECONDS)
    task.wait(GLOW_SECONDS)
    if not r.isLive then
        return list
    end
    local twist = r.twist
    for i, body in bodies do
        local changed = table.clone(body.definition)
        changed.xp *= r.pays
        if isEasy() then
            changed.health = math.max(1, math.round(changed.health / 10))
        end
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
                else function(amount: number): number
                    local brute: Brute.Brute? = r.brutes[machine]
                    local left = if brute ~= nil then Brute.takes(brute, amount) else amount
                    return if twist ~= nil then DungeonTwists.takes(twist, machine, left) else left
                end,
            struckHard = if isHelp
                then nil
                else function()
                    local brute: Brute.Brute? = r.brutes[machine]
                    if brute ~= nil then
                        Brute.struckHard(brute)
                    end
                    if twist ~= nil then
                        DungeonTwists.struckHard(twist, machine)
                    end
                end,
            moved = moved,
            fallen = function()
                r.machines[machine] = nil
                r.brutes[machine] = nil
                r.fellAt = machine.root.Position
                tell(r.player, "Count", countOf(r))
                DungeonPowers.fell(r.player, machine.root.Position, definition.health)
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
                player = r.player,
                clamp = clamp,
                ground = room.entry.Position.Y,
                pace = pace,
                moves = body.moves or {},
                moved = moved or function() end,
            })
        else
            r.brutes[machine] = Brute.begin({
                enemy = machine,
                player = r.player,
                fight = fight,
                clamp = clamp,
                ground = room.entry.Position.Y,
                pace = pace,
                moves = body.moves or {},
                moved = moved or function() end,
            })
        end
    end
    tell(r.player, "Count", countOf(r))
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

-- The twist of the boss in this room: none the first time they meet it. A champion always has one.
local function twistFor(r: Run, boss: Dungeon.Boss, isChampion: boolean): Twists.TwistId?
    if RunService:IsStudio() then
        local given = workspace:GetAttribute(TEST_TWIST)
        if Twists.isTwist(given) then
            return given :: any
        end
    end
    local data = PlayerDataService.getData(r.player)
    if data == nil or (not isChampion and data.Dungeon.rooms < r.number) then
        return nil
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
        r.twist = DungeonTwists.begin(r.player, id, definition.damage)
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
    local greeting = Dungeon.greeting(boss, r.number, r.best)
    tell(r.player, "Boss", name, title, boss.calls, if words ~= nil then { greeting, words.last } else nil)
    for _, enemy in bodies do
        enemy.model:GetAttributeChangedSignal("Health"):Connect(function()
            tell(r.player, "BossHealth", health() / full)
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

local function rest(r: Run, share: number)
    local humanoid = humanoidOf(r.player)
    if humanoid ~= nil and humanoid.Health > 0 then
        humanoid.Health = Dungeon.rested(humanoid.Health, humanoid.MaxHealth, share)
    end
end

-- Three blessings to choose from, side by side in the middle of the room they have cleared.
local function offerBlessings(r: Run, room: DungeonBuild.Room)
    local held = DungeonPowers.held(r.player)
    r.offer = Blessings.offer(held, function()
        return r.random:NextNumber()
    end)
    r.offerAt = DungeonBuild.choices(room, #r.offer)
    if #r.offer > 0 then
        tell(r.player, "Bless", r.offer, r.offerAt)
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
    tell(r.player, "Ways", r.ways, at)
end

-- They open one of the two, and the other stays shut.
local function takeWay(r: Run, index: number)
    local room = r.room
    local id: Ways.WayId? = r.ways[index]
    local root = Travel.livingRoot(r.player)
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
    tell(r.player, "Way", id)
    task.wait(BEFORE_GATE)
    if r.isLive then
        DungeonBuild.move(exit.gate, true)
        tell(r.player, "Open", exit.gate.at.Position)
    end
end

-- Nothing comes. After a while they find what there is.
local function restAWhile(r: Run): boolean
    task.wait(QUIET_SECONDS)
    if not r.isLive then
        return false
    end
    local found: Inventory.Cost = {}
    for item: Items.ItemId, amount in Ways.found(Dungeon.floorAt(r.number)) do
        found[item] = amount * r.pays
    end
    ArmourService.pay(r.player, found)
    tell(r.player, "Found", found)
    return true
end

-- What the boss leaves for them comes out of the floor between it and them.
local function leaveArmour(r: Run, room: DungeonBuild.Room)
    local left = ArmourService.drop(r.player, Dungeon.floorAt(r.number), r.pays)
    if left == nil then
        return
    end
    local ground = room.entry.Position.Y
    local middle = room.entry * Vector3.new(0, 0, -room.deep / 2)
    local fell = r.fellAt or middle
    local root = Travel.livingRoot(r.player)
    local towards = (if root ~= nil then root.Position else middle) - fell
    local flat = Vector3.new(towards.X, 0, towards.Z)
    local out = if flat.Magnitude > 0.1 then flat.Unit * math.min(flat.Magnitude, LEFT_AWAY) else Vector3.zero
    local at = DungeonBuild.clamp(room, fell + out, LANDS_AWAY)
    tell(r.player, "Armour", left, Vector3.new(at.X, ground, at.Z))
end

-- The next room, once there is one and they are inside. nil if the run ended first.
local function untilInside(r: Run): DungeonBuild.Room?
    while r.isLive do
        local root, room = Travel.livingRoot(r.player), r.nextRoom
        if root ~= nil and room ~= nil and DungeonBuild.isInside(room, root.Position) then
            return room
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
    r.offer, r.offerAt, r.offersLeft = {}, {}, 0
    r.room = room
    local player, number, way = r.player, r.number, Ways.get(r.way)
    player:SetAttribute(Dungeon.Attribute, number)
    DungeonBuild.move(room.back, false)
    -- Where there is one way on, the next room stands ready behind its gate.
    local only = if #room.exits == 1 then room.exits[1] else nil
    r.nextRoom = if only ~= nil then build(r, number + 1, only) else nil
    tell(player, "Room", number, r.seconds, room.back.at.Position, way.id)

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
    local data = PlayerDataService.getData(player)
    if data ~= nil then
        r.isBest = Dungeon.record(data.Dungeon, { rooms = r.cleared, seconds = r.seconds }) or r.isBest
        if isBoss and r.pays > 1 then
            -- (Whoever falls before the first boss has their double pay still to come.)
            data.Dungeon.day = ExpeditionService.today()
        end
        PlayerDataService.replicate(player)
    end
    rest(r, if isBoss then Dungeon.BossRest else way.rest)
    tell(player, "Cleared", number, r.seconds)
    if isBoss then
        leaveArmour(r, room)
        writeOnBoards(r)
    end
    task.wait(if isBoss then AFTER_BOSS else AFTER_LAST)
    if not r.isLive then
        return
    end
    if isBoss then
        local light = room.entry * Vector3.new(0, 0, -room.deep / 2)
        r.canGoUp, r.light = true, light
        tell(player, "Light", light)
    end
    r.offersLeft = if isBoss then 1 else way.blessings
    if r.offersLeft > 0 then
        r.offersLeft -= 1
        offerBlessings(r, room)
    end
    if only ~= nil then
        DungeonBuild.move(only.gate, true)
        tell(player, "Open", only.gate.at.Position)
    else
        offerWays(r, room)
    end
end

-- Somebody who got out of the rooms is put back into the one they were in.
local function keepInside(r: Run)
    local root = Travel.livingRoot(r.player)
    local next = r.nextRoom
    local room = r.room or next
    local character = r.player.Character
    if root == nil or character == nil or room == nil or Travel.isTravelling(r.player) then
        return
    end
    local lowest = math.min(room.entry.Position.Y, if next ~= nil then next.entry.Position.Y else math.huge)
    if root.Position.Y < lowest - FALLEN_OUT then
        root.AssemblyLinearVelocity = Vector3.zero
        character:PivotTo(room.entry * CFrame.new(0, 4, -10))
    end
end

-- The second mending, once a run and if they have one. False: they fall.
local function useMending(r: Run): boolean
    local data = PlayerDataService.getData(r.player)
    if data == nil or r.isMended or not WeeklyGoods.useMending(data.Goods) then
        return false
    end
    r.isMended = true
    PlayerDataService.replicate(r.player)
    return true
end

local function begin(player: Player, startAt: number, back: CFrame?)
    local data = PlayerDataService.getData(player)
    local humanoid = humanoidOf(player)
    if data == nil or humanoid == nil or humanoid.Health <= 0 or runs[player] ~= nil then
        return
    end
    local slot = 1
    while slots[slot] do
        slot += 1
    end
    if slot > MOST_RUNS then
        PlayerDataService.notify(player, "The Foundry is full. Wait until somebody comes back up.", "Warning")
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
    local isDouble = Dungeon.paysDouble(data.Dungeon, ExpeditionService.today())
    local r: Run = {
        player = player,
        slot = slot,
        folder = folder,
        random = random,
        isLive = true,
        number = startAt - 1,
        cleared = 0,
        best = data.Dungeon.rooms,
        seconds = 0,
        isBest = false,
        heading = 0,
        room = nil,
        nextRoom = first,
        way = "Machines",
        ways = {},
        hadQuiet = false,
        pays = if isDouble then Dungeon.DoublePay else 1,
        isMended = false,
        standing = { first },
        machines = {},
        brutes = {},
        canGoUp = false,
        light = nil,
        offer = {},
        offerAt = {},
        offersLeft = 0,
        twists = {},
        twist = nil,
        fellAt = nil,
        back = back,
        isWhole = startAt == 1,
    }
    runs[player] = r
    DungeonPowers.begin(player, function(): boolean
        return useMending(r)
    end)
    data.Dungeon.runs += 1
    player:SetAttribute(Dungeon.Attribute, startAt - 1)
    humanoid.Died:Once(function()
        finish(r, "Fell")
    end)
    local landing = DungeonBuild.landing(entry, floor, folder)
    Travel.go(player, landing, Net.event(Remotes.Dungeon), "Enter", "Arrived", function()
        if isDouble then
            tell(player, "Double")
        end
        while r.isLive do
            local ok, err = pcall(function(): string?
                playRoom(r)
                return nil
            end)
            if not ok then
                warn(`[DungeonService] {err}`)
                finish(r, "Up")
            end
        end
    end)
    task.spawn(function()
        while r.isLive do
            keepInside(r)
            task.wait(WATCH_SECONDS * 2)
        end
    end)
end

-- The way down they stand at and may take, or nil.
local function wayDown(player: Player): Instance?
    local data = PlayerDataService.getData(player)
    if data == nil or data.Flags[NEEDS] ~= true then
        return nil
    end
    for _, mark in CollectionService:GetTagged("DungeonDoor") do
        if
            mark:IsA("BasePart")
            and Proximity.distanceTo(player, mark) <= Dungeon.DoorReach + SLACK
            and (not isShortcut(mark) or data.Dungeon.runs > 0)
        then
            return mark
        end
    end
    return nil
end

-- They take one of the blessings, and the others are gone.
local function takeBlessing(r: Run, index: number)
    local id: Blessings.BlessingId? = r.offer[index]
    local at: Vector3? = r.offerAt[index]
    local root = Travel.livingRoot(r.player)
    if id == nil or at == nil or root == nil then
        return
    end
    if (root.Position - at).Magnitude > Blessings.Reach + SLACK or not DungeonPowers.take(r.player, id) then
        return
    end
    r.offer, r.offerAt = {}, {}
    tell(r.player, "Blessed", id)
    local room = r.room
    if r.offersLeft > 0 and room ~= nil then
        r.offersLeft -= 1
        task.wait(NEXT_BLESSINGS)
        if r.isLive and r.room == room then
            offerBlessings(r, room)
        end
    end
end

local function onRequest(player: Player, what: unknown, which: unknown)
    if what == "In" then
        local mark = wayDown(player)
        if mark ~= nil then
            begin(player, 1, outsideOf(mark))
        end
        return
    end
    local r: Run? = runs[player]
    if what == "Take" and r ~= nil and type(which) == "number" then
        takeBlessing(r, which)
        return
    end
    if what == "Gate" and r ~= nil and type(which) == "number" then
        takeWay(r, which)
        return
    end
    if what == "Up" and r ~= nil and r.canGoUp then
        local root, light = Travel.livingRoot(player), r.light
        if root ~= nil and light ~= nil and (root.Position - light).Magnitude <= Dungeon.LightReach + SLACK then
            finish(r, "Up")
        end
    end
end

local function watchStudioAids()
    if not RunService:IsStudio() then
        return
    end
    for _, name in { TEST, TEST_EASY } do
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
    workspace:GetAttributeChangedSignal(TEST):Connect(function()
        if workspace:GetAttribute(TEST) ~= true then
            return
        end
        workspace:SetAttribute(TEST, false)
        local first = Players:GetPlayers()[1]
        local room = workspace:GetAttribute(TEST_ROOM)
        if first ~= nil then
            begin(first, if type(room) == "number" then math.max(1, math.floor(room)) else 1)
        end
    end)
end

function DungeonService.start()
    DungeonPowers.start()
    DungeonBoards.start()
    Net.event(Remotes.Dungeon).OnServerEvent:Connect(onRequest)
    Players.PlayerRemoving:Connect(function(player: Player)
        local r: Run? = runs[player]
        if r ~= nil then
            finish(r, "Gone")
        end
    end)
    watchStudioAids()
end

return DungeonService
