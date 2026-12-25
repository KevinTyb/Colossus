--!strict

--[[
    The Gate Lion fight in the Undercroft (M4, docs 13-Gate-Lion.md).

    One Lion per server, kneeling before the Core's altar with his back to the gate
    (the GateLionSpot mark). A player who walks into the arena and hasn't beaten him
    yet starts the fight, or joins the one under way: the portcullis drops behind them
    (their client closes it), and until the fight ends they can't leave; anyone who
    slips out is put back inside.

    The fight: the intro (he turns and speaks), phase 1 on all fours with spear and
    shield, the phase change at half health (a cutscene; the spear becomes a burning
    mace), phase 2 upright, the plea at a quarter. Beaten, he kneels with his head
    bowed and whoever beat him chooses: execute him, or spare him, and then the Warden
    destroys him for failing. If nobody is left fighting he kneels again, healed.

    Everyone who hurt him gets the Guardian Core and the GateLionDefeated flag: he stays
    down for them (their client shows how his story ended), and the Warden's Vault
    opens for them.

    The brain (Shared.Combat.BossBrain) picks the moves; this service moves the Lion
    (Boss/BossMotion: smooth, flowing movement), lands his hits and keeps his health.
    The clients animate him and play the cutscenes from his attributes: State, Phase,
    Gait, Move, MoveStep, MoveStage, MoveAt (server time), MoveSeconds, Charged,
    Evade, AwakenAt, PhaseAt, PleaAt, DefeatedAt, Ending and EndingAt.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local BossBrain = require(Shared.Combat.BossBrain)
local Bosses = require(Shared.Config.Bosses)
local PlayerFlags = require(Shared.Config.PlayerFlags)
local QuestItemSet = require(Shared.QuestItems.QuestItemSet)
local QuestItems = require(Shared.Config.QuestItems)
local Remotes = require(Shared.Net.Remotes)

local BossArena = require(script.Parent.Parent.Boss.BossArena)
local BossMotion = require(script.Parent.Parent.Boss.BossMotion)
local CollisionGroups = require(script.Parent.Parent.World.CollisionGroups)
local EnemyModels = require(script.Parent.Parent.World.EnemyModels)
local EnemyService = require(script.Parent.EnemyService)
local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local PlayerHealth = require(script.Parent.PlayerHealth)
local XpOrbService = require(script.Parent.XpOrbService)

local BOSS_ID: Bosses.BossId = "GateLion"
local DEFEATED_FLAG: PlayerFlags.FlagId = "GateLionDefeated"
local EXECUTED_FLAG: PlayerFlags.FlagId = "GateLionExecuted"
local SPARED_FLAG: PlayerFlags.FlagId = "GateLionSpared"
-- Who is in the fight is checked this often; the Lion himself moves every frame.
local FIGHTERS_SECONDS = 0.1
-- How far past the arena's edge a fighter may stray before they're put back.
local LEAVE_MARGIN = 5
-- How far the Lion keeps from the walls.
local WALL_INSET = 7
-- The thrown spear's speed, there and back (studs a second).
local SPEAR_SPEED = 90
-- Hits are measured to the player's middle; this is the player's own size.
local PLAYER_RADIUS = 1.5
-- How sharply he stops for a wind-up.
local STOP_ACCEL = 160
-- After an attack, the chance he hops back out of reach before prowling again.
local BACKSTEP_CHANCE = 0.35

local definition = Bosses.get(BOSS_ID)

type Built = EnemyModels.Built

type Throw = {
    from: Vector3,
    to: Vector3,
    startedAt: number,
    duration: number,
    returning: boolean,
    -- When the spear turns round to fly back.
    returnAt: number,
    hit: { [Player]: boolean },
    lastTip: Vector3,
}

type Charge = { direction: Vector3, hit: { [Player]: boolean } }

type Prowl = {
    gait: "Orbit" | "Dart" | "Retreat" | "Sway" | "Hold",
    untilAt: number,
    side: number,
    -- A dart goes in, then back out.
    out: boolean,
}

type Whirl = { nextTickAt: number }

type Leap = { landing: Vector3 }

type Ember = { position: Vector3, burstAt: number, radius: number, damage: number }

type Ending = {
    kind: "Yielded" | "Execute" | "Spare",
    since: number,
    -- Everyone who was in the fight when he fell: they choose, and they see it.
    witnesses: { [Player]: boolean },
    done: { [string]: boolean },
}

local BossService = {}

local built: Built? = nil
local motion: BossMotion.Motion? = nil
local arena: BossArena.Arena? = nil
local spot: CFrame? = nil
local folder: Folder? = nil
local brain = BossBrain.new(os.clock())
local health = definition.health
local maxHealth = definition.health
local fighters: { [Player]: boolean } = {}
local attackers: { [Player]: boolean } = {}
local throw: Throw? = nil
local charge: Charge? = nil
local whirl: Whirl? = nil
local leap: Leap? = nil
local embers: { Ember } = {}
local ending: Ending? = nil
local prompts: { ProximityPrompt } = {}
local prowl: Prowl = { gait = "Hold", untilAt = 0, side = 1, out = false }
local spear: BasePart? = nil
local spearHand: BasePart? = nil
local spearRest: CFrame = CFrame.identity
-- The spear's and the mace's pieces, and how see-through each is in the art.
local weapons: { Spear: { [BasePart]: number }, Mace: { [BasePart]: number } } = { Spear = {}, Mace = {} }
local resetAt: number? = nil
local evadeReadyAt = 0
local sceneDone: { [string]: boolean? } = {}
local random = Random.new()

-- His health at the start of a fight. In Studio it is 15%, for quick test runs,
-- unless the Workspace attribute GateLionFullHealth is ticked. The live game always
-- uses the full amount.
local TEST_HEALTH_SHARE = 0.15
-- How far apart (pixels from the middle) the Execute and Spare prompts sit on screen.
local PROMPT_SPREAD = 120
local function baseHealth(): number
    if RunService:IsStudio() and workspace:GetAttribute("GateLionFullHealth") ~= true then
        return math.round(definition.health * TEST_HEALTH_SHARE)
    end
    return definition.health
end

local function serverNow(): number
    return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
    return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player: Player): BasePart?
    local character = player.Character
    if character == nil then
        return nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
        return nil
    end
    return root
end

local function hasBeaten(player: Player): boolean
    -- For testing in Studio: tick the Workspace attribute ReplayGateLion to fight again.
    if RunService:IsStudio() and workspace:GetAttribute("ReplayGateLion") == true then
        return false
    end
    local data = PlayerDataService.getData(player)
    return data ~= nil and data.Flags[DEFEATED_FLAG] == true
end

local function inArena(position: Vector3, margin: number): boolean
    local a = arena
    return a ~= nil and BossArena.inside(a, position, margin)
end

local function clampToArena(point: Vector3, y: number): Vector3
    local a = arena
    return if a ~= nil then BossArena.clamp(a, point, y) else point
end

-- The living fighter nearest the Lion, and how far (flat) they are.
local function nearestFighter(position: Vector3): (Player?, number?)
    local best: Player? = nil
    local bestDistance: number? = nil
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil then
            local distance = flat(root.Position - position).Magnitude
            if bestDistance == nil or distance < bestDistance then
                best = player
                bestDistance = distance
            end
        end
    end
    return best, bestDistance
end

local function setAttributes(model: Model, values: { [string]: any })
    for key, value in values do
        model:SetAttribute(key, value)
    end
end

local function fx(kind: string, position: Vector3?, seconds: number?, radius: number?)
    local b = built
    if b ~= nil then
        Net.event(Remotes.BossFx):FireAllClients(b.model, kind, position, seconds, radius)
    end
end

local function tell(player: Player, kind: string, ...: any)
    if player.Parent ~= nil then
        Net.event(Remotes.BossEvent):FireClient(player, kind, ...)
    end
end

local function voice(text: string, speaker: string, seconds: number)
    for player in fighters do
        tell(player, "Voice", text, speaker, seconds)
    end
end

local function hitPlayer(player: Player, damage: number, push: Vector3?)
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    if character == nil or humanoid == nil or humanoid.Health <= 0 then
        return
    end
    -- A dash at the right moment slips the hit.
    local guard = character:GetAttribute("GuardUntil")
    if type(guard) == "number" and os.clock() < guard then
        return
    end
    PlayerHealth.hurt(humanoid, damage)
    character:SetAttribute("LastHitAt", os.clock())
    if push ~= nil then
        tell(player, "Knock", push)
    end
end

-- Everyone within `radius` of `centre` (flat, and not far above or below it).
local function fightersNear(centre: Vector3, radius: number): { { player: Player, root: BasePart, distance: number } }
    local found = {}
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and math.abs(root.Position.Y - centre.Y) < 14 then
            local distance = flat(root.Position - centre).Magnitude
            if distance <= radius + PLAYER_RADIUS then
                table.insert(found, { player = player, root = root, distance = distance })
            end
        end
    end
    return found
end

-- The spear ------------------------------------------------------------------------

local function returnSpear()
    throw = nil
    local part = spear
    local hand = spearHand
    if part == nil or hand == nil then
        return
    end
    for _, child in part:GetChildren() do
        if child:IsA("WeldConstraint") and child.Name == "HandGrip" then
            return
        end
    end
    part.CFrame = hand.CFrame * spearRest
    part.Anchored = false
    local weld = Instance.new("WeldConstraint")
    weld.Name = "HandGrip"
    weld.Part0 = hand
    weld.Part1 = part
    weld.Parent = part
    local b = built
    if b ~= nil then
        b.model:SetAttribute("Unarmed", false)
    end
end

-- Finds the spear and keeps where it sits in the hand, so a thrown spear comes back to
-- the same grip; its other pieces ride on it. The mace and the beheading's cut faces
-- wait hidden (each screen shows the mace in phase 2).
local function setUpSpear(b: Built)
    local parts: { [string]: BasePart } = {}
    for _, d in b.model:GetDescendants() do
        if d:IsA("BasePart") then
            parts[d.Name] = d
        end
    end
    local find = parts :: { [string]: BasePart? }
    table.clear(weapons.Spear)
    table.clear(weapons.Mace)
    for name, piece in parts do
        if string.sub(name, 1, 5) == "Spear" then
            weapons.Spear[piece] = piece.Transparency
        elseif string.sub(name, 1, 4) == "Mace" then
            weapons.Mace[piece] = piece.Transparency
        end
        local hidden = string.sub(name, 1, 5) == "Flail"
            or string.sub(name, 1, 4) == "Mace"
            or string.sub(name, 1, 11) == "ShieldShard"
            or string.sub(name, -7) == "NeckCut"
        if hidden then
            piece.Transparency = 1
        end
    end
    local part = find.Spear
    local hand = find.HandR
    if part == nil or hand == nil then
        return
    end
    spear = part
    spearHand = hand
    spearRest = hand.CFrame:ToObjectSpace(part.CFrame)
    for _, child in part:GetChildren() do
        if child:IsA("WeldConstraint") then
            child.Name = "HandGrip"
        end
    end
    for name, piece in parts do
        if name ~= "Spear" and string.sub(name, 1, 5) == "Spear" then
            for _, child in piece:GetChildren() do
                if child:IsA("WeldConstraint") then
                    child:Destroy()
                end
            end
            local weld = Instance.new("WeldConstraint")
            weld.Part0 = part
            weld.Part1 = piece
            weld.Parent = piece
        end
    end
end

-- The spear in his hand, or (from the phase change on) the burning mace.
local function setWeapon(b: Built, kind: "Spear" | "Mace")
    local mace = kind == "Mace" and next(weapons.Mace) ~= nil
    for piece, transparency in weapons.Spear do
        piece.Transparency = if mace then 1 else transparency
    end
    for piece, transparency in weapons.Mace do
        piece.Transparency = if mace then transparency else 1
    end
    b.model:SetAttribute("Weapon", if mace then "Mace" else "Spear")
end

-- His body: the starved beast, or (from the peak of the phase change's flames) the
-- burned-open one. Only if the burned art is imported.
local function setForm(b: Built, form: "Beast" | "Burned")
    local pieces: { BasePart } = {}
    local hasBurned = false
    for _, part in b.model:GetDescendants() do
        if part:IsA("BasePart") and part:GetAttribute("Form") ~= nil then
            table.insert(pieces, part)
            hasBurned = hasBurned or part:GetAttribute("Form") == "Burned"
        end
    end
    if not hasBurned then
        return
    end
    for _, part in pieces do
        local shown = part:GetAttribute("Shown")
        local visible = part:GetAttribute("Form") == form
        part.Transparency = if visible and type(shown) == "number" then shown elseif visible then 0 else 1
    end
    b.model:SetAttribute("Form", form)
end

local function clearMoves(b: Built)
    charge = nil
    whirl = nil
    leap = nil
    returnSpear()
    setAttributes(b.model, { Move = "", MoveStep = 0, MoveStage = "", Charged = false })
end

local function syncHealth(b: Built)
    setAttributes(b.model, { Health = health, MaxHealth = maxHealth })
end

-- At his spot, kneeling with his back to the gate.
local function kneel()
    local m = motion
    local at = spot
    local b = built
    if m == nil or at == nil or b == nil then
        return
    end
    local position = Vector3.new(at.Position.X, b.root.Position.Y, at.Position.Z)
    BossMotion.snap(m, CFrame.new(position) * at.Rotation * CFrame.Angles(0, math.pi, 0))
end

-- Who has skipped the scene now playing (the intro or the phase change). Once every
-- fighter has, it ends at once: what it would still have done (the roar, the mace and
-- the burned body) happens now, and every screen is told the scene's start moved back.
local skippedBy: { [Player]: boolean } = {}
local skippedScene = ""

local function onSkipScene(player: Player)
    local b = built
    local mode = brain.mode :: BossBrain.Mode
    if b == nil or not fighters[player] or (mode ~= "Awaken" and mode ~= "PhaseChange") then
        return
    end
    local sceneKey = `{mode}{brain.modeSince}`
    if skippedScene ~= sceneKey then
        skippedScene = sceneKey
        table.clear(skippedBy)
    end
    skippedBy[player] = true
    for fighter in fighters do
        if not skippedBy[fighter] then
            return
        end
    end
    if not BossBrain.skipScene(brain, definition, os.clock()) then
        return
    end
    if mode == "Awaken" then
        sceneDone.introRoar = true
        b.model:SetAttribute("AwakenAt", serverNow() - definition.intro.seconds)
    else
        if not sceneDone.rageWeapon then
            sceneDone.rageWeapon = true
            setWeapon(b, "Mace")
            setForm(b, "Burned")
        end
        sceneDone.rageScream = true
        b.model:SetAttribute("PhaseAt", serverNow() - definition.rage.seconds)
    end
    fx("Roar", b.root.Position, 1.5)
end

local function removePrompts()
    for _, prompt in prompts do
        prompt:Destroy()
    end
    table.clear(prompts)
end

-- Nobody is fighting any more: he kneels again, healed and as new.
local function resetFight()
    local b = built
    if b == nil then
        return
    end
    for player in fighters do
        tell(player, "End", b.model, false)
    end
    table.clear(fighters)
    table.clear(attackers)
    table.clear(embers)
    table.clear(sceneDone)
    ending = nil
    removePrompts()
    resetAt = nil
    BossBrain.reset(brain, os.clock())
    clearMoves(b)
    setWeapon(b, "Spear")
    setForm(b, "Beast")
    health = baseHealth()
    maxHealth = health
    syncHealth(b)
    kneel()
    setAttributes(b.model, { State = brain.mode, Phase = 1, Gait = "Hold", Ending = "" })
end

local function join(player: Player)
    local b = built
    if b == nil or fighters[player] then
        return
    end
    fighters[player] = true
    if brain.mode == "Dormant" then
        maxHealth = baseHealth()
        health = maxHealth
        table.clear(sceneDone)
        BossBrain.awaken(brain, os.clock())
        b.model:SetAttribute("AwakenAt", serverNow())
    else
        -- A late arrival makes him tougher, as if they'd been there from the start.
        local extra = math.round(baseHealth() * definition.healthPerExtraPlayer)
        maxHealth += extra
        health += extra
    end
    syncHealth(b)
    tell(player, "Start", b.model)
end

local function leave(player: Player, won: boolean)
    if not fighters[player] then
        return
    end
    fighters[player] = nil
    local b = built
    if b ~= nil then
        tell(player, "End", b.model, won)
    end
end

local function setFlag(players: { [Player]: boolean }, flag: PlayerFlags.FlagId)
    for player in players do
        local data = if player.Parent ~= nil then PlayerDataService.getData(player) else nil
        if data ~= nil then
            data.Flags[flag] = true
            PlayerDataService.replicate(player)
        end
    end
end

-- The ending -----------------------------------------------------------------------

local choose: (Player, "Execute" | "Spare") -> ()

local function makePrompts(b: Built)
    removePrompts()
    local torso = b.model:FindFirstChild("Torso", true)
    local holder: BasePart = if torso ~= nil and torso:IsA("BasePart") then torso else b.root
    local attachment = holder:FindFirstChild("EndingPrompts")
    if attachment == nil then
        local made = Instance.new("Attachment")
        made.Name = "EndingPrompts"
        made.Parent = holder
        attachment = made
    end
    -- Side by side on screen (they share a spot on him): Execute on the left, Spare on
    -- the right.
    local function prompt(action: string, key: Enum.KeyCode, pad: Enum.KeyCode, kind: "Execute" | "Spare", side: number)
        local p = Instance.new("ProximityPrompt")
        p.Name = kind
        p.ActionText = action
        p.ObjectText = definition.displayName
        p.KeyboardKeyCode = key
        p.GamepadKeyCode = pad
        p.HoldDuration = 0.8
        p.MaxActivationDistance = 14
        p.RequiresLineOfSight = false
        p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
        p.UIOffset = Vector2.new(PROMPT_SPREAD * side, 0)
        p.Parent = attachment
        p.Triggered:Connect(function(player: Player)
            choose(player, kind)
        end)
        table.insert(prompts, p)
    end
    prompt("Execute", Enum.KeyCode.E, Enum.KeyCode.ButtonX, "Execute", -1)
    prompt("Spare", Enum.KeyCode.G, Enum.KeyCode.ButtonY, "Spare", 1)
end

choose = function(player: Player, kind: "Execute" | "Spare")
    local b = built
    local current = ending
    if b == nil or current == nil or current.kind ~= "Yielded" or not current.witnesses[player] then
        return
    end
    removePrompts()
    current.kind = kind
    current.since = os.clock()
    table.clear(current.done)
    local startedAt = serverNow()
    setAttributes(b.model, { Ending = kind, EndingAt = startedAt })
    if kind == "Execute" then
        -- The one who chose stands at his right side, facing his bowed neck.
        GauntletService.hold(player, "Weapon")
        local root = rootOf(player)
        local character = player.Character
        if root ~= nil and character ~= nil then
            local lion = b.root.CFrame
            local floorY = root.Position.Y
            local at = lion.Position + lion.RightVector * 4.5 + lion.LookVector * 0.5
            local stand = Vector3.new(at.X, floorY, at.Z)
            local neck = Vector3.new(lion.Position.X, floorY, lion.Position.Z)
            character:PivotTo(CFrame.lookAt(stand, neck))
        end
    end
    for witness in current.witnesses do
        tell(witness, "Ending", b.model, kind, player, startedAt)
    end
end

-- Off with his head: it parts at the neck and falls (everyone sees it), and the cut
-- stone faces show.
local function behead(b: Built)
    local head = b.model:FindFirstChild("Head", true)
    if head == nil or not head:IsA("BasePart") then
        return
    end
    local joint = head:FindFirstChild("Head")
    if joint ~= nil and joint:IsA("Motor6D") then
        joint.Enabled = false
    end
    -- The cut faces of whichever body he has now.
    local burned = b.model:GetAttribute("Form") == "Burned"
    for _, part in b.model:GetDescendants() do
        if part:IsA("BasePart") and string.sub(part.Name, -7) == "NeckCut" then
            if (string.sub(part.Name, 1, 2) == "B_") == burned then
                part.Transparency = 0
            end
        end
    end
    head.CanCollide = true
    head.Massless = false
    local push = b.root.CFrame.LookVector * 8 + b.root.CFrame.RightVector * -6 + Vector3.new(0, 10, 0)
    head.AssemblyLinearVelocity = push
    head.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-4, 4), random:NextNumber(-2, 2), 6)
    pcall(function()
        head:SetNetworkOwner(nil)
    end)
    fx("Behead", head.Position)
end

local respawn: () -> ()

local function finishEnding(flag: PlayerFlags.FlagId?)
    local current = ending
    if current == nil then
        return
    end
    if flag ~= nil then
        setFlag(current.witnesses, flag)
    end
    for player in current.witnesses do
        leave(player, true)
    end
    table.clear(current.witnesses)
end

local function updateEnding(b: Built, now: number)
    local current = ending
    if current == nil then
        return
    end
    local t = now - current.since
    local function once(key: string, at: number): boolean
        if current.done[key] or t < at then
            return false
        end
        current.done[key] = true
        return true
    end
    -- Anyone who left the room or the game can't see it through.
    for player in current.witnesses do
        if player.Parent == nil or rootOf(player) == nil then
            current.witnesses[player] = nil
            fighters[player] = nil
        end
    end
    if current.kind == "Yielded" then
        if once("prompt", definition.yielded.marks.prompt) then
            makePrompts(b)
        end
        if next(current.witnesses) == nil or t >= definition.yielded.seconds + definition.choiceSeconds then
            -- Nobody chose: he stays kneeling, a statue.
            removePrompts()
            finishEnding(nil)
            ending = nil
            resetAt = now + definition.defeatSeconds
        end
    elseif current.kind == "Execute" then
        local scene = definition.execute
        if once("strike", scene.marks.strike) then
            behead(b)
        end
        if once("banner", scene.marks.banner) then
            finishEnding(EXECUTED_FLAG)
        end
        if t >= scene.seconds + 3 then
            ending = nil
            resetAt = now + definition.defeatSeconds
        end
    elseif current.kind == "Spare" then
        local scene = definition.spare
        if once("banner", scene.marks.banner) then
            finishEnding(SPARED_FLAG)
        end
        if t >= scene.seconds then
            -- The Warden has taken him: nothing is left but ash. Another rises later.
            ending = nil
            for _, part in b.model:GetDescendants() do
                if part:IsA("BasePart") then
                    part.Transparency = 1
                end
            end
            resetAt = now + definition.defeatSeconds
        end
    end
end

local function defeat()
    local b = built
    local m = motion
    if b == nil then
        return
    end
    BossBrain.defeat(brain, os.clock())
    clearMoves(b)
    if m ~= nil then
        BossMotion.stop(m, STOP_ACCEL)
    end
    table.clear(embers)
    health = 0
    syncHealth(b)
    setAttributes(b.model, { State = "Defeated", DefeatedAt = serverNow(), Ending = "Yielded", EndingAt = serverNow() })
    fx("Felled", b.root.Position)
    local questItem: QuestItems.QuestItemId = definition.questItem
    for player in attackers do
        local data = if player.Parent ~= nil then PlayerDataService.getData(player) else nil
        if data ~= nil then
            data.Flags[DEFEATED_FLAG] = true
            local gained = QuestItemSet.grant(data.QuestItems, questItem)
            XpOrbService.drop(player, b.root.Position, definition.xp)
            local text = if gained
                then `{definition.displayName} yields. The Guardian Core is yours.`
                else `{definition.displayName} yields.`
            PlayerDataService.notify(player, text, "Success")
            PlayerDataService.replicate(player)
        end
    end
    local witnesses: { [Player]: boolean } = {}
    for player in fighters do
        witnesses[player] = true
    end
    table.clear(attackers)
    -- Each screen plays the scenes' lines itself, in step with its camera.
    ending = { kind = "Yielded", since = os.clock(), witnesses = witnesses, done = {} }
end

-- Being hurt -----------------------------------------------------------------------

local function onDamaged(player: Player, amount: number)
    local b = built
    local m = motion
    if b == nil or m == nil or not fighters[player] or not BossBrain.canBeHurt(brain) then
        return
    end
    local phase = definition.phases[brain.phase]
    local root = rootOf(player)
    local now = os.clock()
    local damage = amount
    if root ~= nil and brain.mode == "Stalk" then
        local offset = flat(root.Position - b.root.Position)
        local look = flat(b.root.CFrame.LookVector)
        local front = offset.Magnitude > 0.1
            and look.Magnitude > 0.1
            and offset.Unit:Dot(look.Unit) >= math.cos(math.rad(Bosses.GuardCone))
        -- The shield takes most of a blow from the front while he prowls.
        if front and phase.guard < 1 then
            damage = math.max(1, math.round(amount * phase.guard))
            fx("Block", b.root.Position + offset.Unit * 3)
        end
        -- And he may leap aside, out of the rest of the combo, and come straight back.
        if now >= evadeReadyAt and random:NextNumber() < phase.evadeChance and not BossMotion.dashing(m) then
            evadeReadyAt = now + Bosses.EvadeCooldown
            local away = if offset.Magnitude > 0.1 then -offset.Unit else -look.Unit
            local angle = math.rad(random:NextNumber(35, 70)) * (if random:NextNumber() < 0.5 then -1 else 1)
            local direction = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(away)
            BossMotion.dash(
                m,
                direction,
                Bosses.EvadeSpeed,
                Bosses.EvadeSpeed * Bosses.EvadeSeconds,
                Bosses.EvadeSeconds + 0.1
            )
            b.model:SetAttribute("Evade", serverNow())
            fx("Evade", b.root.Position)
            brain.nextAttackAt = math.min(brain.nextAttackAt, now + Bosses.EvadeSeconds + 0.25)
        end
    end
    attackers[player] = true
    health = math.max(0, health - damage)
    syncHealth(b)
    if health <= 0 then
        defeat()
    end
end

-- Attacks --------------------------------------------------------------------------

-- A step's hit in a cone in front: the jab, the bash, the mace's sweep and smash.
-- `push` turns the look direction into the knockback's direction.
local function coneHit(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack, side: number)
    local position = b.root.Position
    local look = flat(b.root.CFrame.LookVector).Unit
    local right = Vector3.new(-look.Z, 0, look.X)
    local hit: { [Player]: boolean } = {}
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and math.abs(root.Position.Y - position.Y) < 12 then
            local offset = flat(root.Position - position)
            if
                Bosses.inCone(offset.X, offset.Z, look.X, look.Z, step.reach + step.lunge + PLAYER_RADIUS, step.width)
            then
                hit[player] = true
                local direction = (look + right * side * 1.2).Unit
                local push = if attack.knockback > 0
                    then direction * attack.knockback + Vector3.new(0, attack.knockback * 0.35, 0)
                    else nil
                hitPlayer(player, step.damage, push)
            end
        end
    end
    return hit
end

local function startLunge(m: BossMotion.Motion, b: Built, step: Bosses.AttackStep)
    if step.lunge <= 0 then
        BossMotion.stop(m, STOP_ACCEL)
        return
    end
    local look = flat(b.root.CFrame.LookVector).Unit
    BossMotion.dash(m, look, step.lunge / math.max(step.active, 0.05), step.lunge, step.active + 0.05)
end

local function startCharge(m: BossMotion.Motion, b: Built, step: Bosses.AttackStep, target: Player?)
    local position = b.root.Position
    local root = if target ~= nil then rootOf(target) else nil
    local aim = if root ~= nil then flat(root.Position - position) else flat(b.root.CFrame.LookVector)
    local direction = if aim.Magnitude > 0.1 then aim.Unit else flat(b.root.CFrame.LookVector).Unit
    BossMotion.faceAlong(m, direction, 20)
    charge = { direction = direction, hit = {} }
    BossMotion.dash(m, direction, step.reach / math.max(step.active, 0.05), step.reach, step.active + 0.1)
end

local function chargeContact(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack)
    local current = charge
    if current == nil then
        return
    end
    local position = b.root.Position
    local reach = step.width + b.root.Size.X / 2
    for player in fighters do
        local root = rootOf(player)
        if
            root ~= nil
            and not current.hit[player]
            and flat(root.Position - position).Magnitude <= reach
            and math.abs(root.Position.Y - position.Y) < 10
        then
            current.hit[player] = true
            local push = current.direction * attack.knockback + Vector3.new(0, attack.knockback * 0.45, 0)
            hitPlayer(player, step.damage, push)
            fx("ChargeHit", root.Position)
        end
    end
end

-- The spear leaves the hand and flies at the target; it comes back later by itself.
local function startThrow(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack, target: Player?)
    local part = spear
    if part == nil then
        return
    end
    local from = part.Position
    local root = if target ~= nil then rootOf(target) else nil
    local aim = if root ~= nil then root.Position else from + b.root.CFrame.LookVector * step.reach
    local direction = (aim - from)
    if direction.Magnitude < 0.1 then
        return
    end
    direction = direction.Unit
    -- It flies until it meets the floor, a wall or a pier.
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local skip: { Instance } = { b.model }
    for _, player in Players:GetPlayers() do
        if player.Character ~= nil then
            table.insert(skip, player.Character)
        end
    end
    params.FilterDescendantsInstances = skip
    params.RespectCanCollide = true
    local result = workspace:Raycast(from, direction * step.reach, params)
    local to = if result ~= nil then result.Position - direction * 1.5 else from + direction * step.reach
    for _, child in part:GetChildren() do
        if child:IsA("WeldConstraint") and child.Name == "HandGrip" then
            child:Destroy()
        end
    end
    part.Anchored = true
    part.CFrame = CFrame.lookAt(from, from + direction)
    local duration = math.max((to - from).Magnitude / SPEAR_SPEED, 0.1)
    local now = os.clock()
    throw = {
        from = from,
        to = to,
        startedAt = now,
        duration = duration,
        returning = false,
        returnAt = now + duration + attack.returnAfter,
        hit = {},
        lastTip = from,
    }
    TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
        CFrame = CFrame.lookAt(to, to + direction),
    }):Play()
    b.model:SetAttribute("Unarmed", true)
    fx("Throw", to, duration)
end

-- The flying spear hurts whoever it passes through, once each way.
local function throwContact(step: Bosses.AttackStep)
    local current = throw
    local part = spear
    if current == nil or part == nil then
        return
    end
    local tip = part.Position
    local a, b = current.lastTip, tip
    current.lastTip = tip
    local segment = b - a
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and not current.hit[player] then
            local t = if segment.Magnitude > 1e-3
                then math.clamp((root.Position - a):Dot(segment) / segment:Dot(segment), 0, 1)
                else 0
            local closest = a + segment * t
            if (root.Position - closest).Magnitude <= step.width + PLAYER_RADIUS then
                current.hit[player] = true
                hitPlayer(player, step.damage, nil)
            end
        end
    end
end

local function updateThrow(now: number)
    local current = throw
    local part = spear
    local hand = spearHand
    if current == nil or part == nil or hand == nil then
        return
    end
    if not current.returning and now >= current.returnAt then
        -- Called back to the hand, and it cuts through anyone in the way again.
        current.returning = true
        table.clear(current.hit)
        local from = part.Position
        local to = (hand.CFrame * spearRest).Position
        local duration = math.max((to - from).Magnitude / SPEAR_SPEED, 0.1)
        current.from = from
        current.to = to
        current.startedAt = now
        current.duration = duration
        current.lastTip = from
        local direction = (from - to)
        local look = if direction.Magnitude > 0.1 then CFrame.lookAt(to, to + direction) else hand.CFrame * spearRest
        TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            CFrame = look,
        }):Play()
        fx("Return", from, duration)
    elseif current.returning and now >= current.startedAt + current.duration then
        returnSpear()
    end
end

-- The overhead smash: the cone in front, and a small shockwave where the mace lands.
local function smash(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack)
    local hit = coneHit(b, step, attack, 0)
    local look = flat(b.root.CFrame.LookVector).Unit
    local impact = b.root.Position + look * (step.reach - 4)
    local radius = 6
    for _, near in fightersNear(impact, radius) do
        if not hit[near.player] then
            local away = flat(near.root.Position - impact)
            local push = (if away.Magnitude > 0.1 then away.Unit else look) * attack.knockback * 0.6
                + Vector3.new(0, attack.knockback * 0.3, 0)
            hitPlayer(near.player, math.round(step.damage * 0.5), push)
        end
    end
    fx("Smash", impact, nil, radius)
end

-- The whirlwind's spinning mace: everyone in reach, every tick.
local function whirlContact(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack, now: number)
    local current = whirl
    if current == nil or now < current.nextTickAt then
        return
    end
    current.nextTickAt = now + (attack.tick or 0.35)
    for _, near in fightersNear(b.root.Position, step.reach) do
        local away = flat(near.root.Position - b.root.Position)
        local push = (if away.Magnitude > 0.1 then away.Unit else flat(b.root.CFrame.LookVector).Unit)
                * attack.knockback
            + Vector3.new(0, attack.knockback * 0.3, 0)
        hitPlayer(near.player, step.damage, push)
    end
end

local function startLeap(m: BossMotion.Motion, b: Built, step: Bosses.AttackStep, target: Player?)
    local position = b.root.Position
    local root = if target ~= nil then rootOf(target) else nil
    local goal = if root ~= nil then root.Position else position + b.root.CFrame.LookVector * step.reach
    local way = flat(goal - position)
    if way.Magnitude > step.reach then
        way = way.Unit * step.reach
    end
    local landing = clampToArena(position + way, position.Y)
    local distance = flat(landing - position).Magnitude
    leap = { landing = landing }
    if distance > 0.5 then
        BossMotion.faceAlong(m, landing - position, 20)
        BossMotion.dash(
            m,
            landing - position,
            distance / math.max(step.active, 0.05),
            distance,
            step.active + 0.1,
            true
        )
    end
    fx("Leap", landing, step.active, step.width)
end

local function land(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack)
    local current = leap
    leap = nil
    local centre = if current ~= nil then current.landing else b.root.Position
    for _, near in fightersNear(centre, step.width) do
        local falloff = 1 - 0.6 * math.clamp(near.distance / step.width, 0, 1)
        local away = flat(near.root.Position - centre)
        local push = (if away.Magnitude > 0.1 then away.Unit else flat(b.root.CFrame.LookVector).Unit)
                * attack.knockback
            + Vector3.new(0, attack.knockback * 0.4, 0)
        hitPlayer(near.player, math.round(step.damage * falloff), push)
    end
    fx("Slam", b.root.Position, nil, step.width)
end

-- Embers fall round the room: one at each fighter's feet and the rest near them.
local function startEmbers(b: Built, step: Bosses.AttackStep, attack: Bosses.Attack)
    local a = arena
    if a == nil then
        return
    end
    local count = attack.count or 6
    local delay = attack.delay or 1.2
    local floorY = b.root.Position.Y
    local spots: { Vector3 } = {}
    for player in fighters do
        local root = rootOf(player)
        if root ~= nil and #spots < count then
            table.insert(spots, BossArena.clamp(a, root.Position, floorY))
        end
    end
    local tries = 0
    while #spots < count and tries < count * 6 do
        tries += 1
        local anchor = if #spots > 0 then spots[random:NextInteger(1, #spots)] else b.root.Position
        local point = BossArena.spotNear(a, anchor, 22, floorY, random)
        local clear = true
        for _, other in spots do
            if flat(other - point).Magnitude < step.width * 1.4 then
                clear = false
                break
            end
        end
        if clear then
            table.insert(spots, point)
        end
    end
    local now = os.clock()
    for index, point in spots do
        local wait = delay + (index - 1) * 0.12
        table.insert(embers, { position = point, burstAt = now + wait, radius = step.width, damage = step.damage })
        fx("Embers", point, wait, step.width)
    end
end

local function updateEmbers(now: number)
    for index = #embers, 1, -1 do
        local ember = embers[index]
        if now >= ember.burstAt then
            table.remove(embers, index)
            for _, near in fightersNear(ember.position, ember.radius) do
                hitPlayer(near.player, ember.damage, Vector3.new(0, 30, 0))
            end
            fx("EmberBurst", ember.position, nil, ember.radius)
        end
    end
end

-- Prowling: circling like a dancer, darting in and out, never standing still.
local function updateProwl(m: BossMotion.Motion, b: Built, target: Player?, distance: number?, now: number)
    local phase = definition.phases[brain.phase]
    local root = if target ~= nil then rootOf(target) else nil
    if root == nil or distance == nil then
        prowl.gait = "Hold"
        BossMotion.stop(m, phase.accel)
        b.model:SetAttribute("Gait", "Hold")
        return
    end
    local orbit = phase.orbit
    if now >= prowl.untilAt then
        local roll = random:NextNumber()
        local gait: "Orbit" | "Dart" | "Retreat" | "Sway" | "Hold"
        if distance > orbit + 10 then
            gait = if roll < 0.7 then "Dart" else "Orbit"
        elseif distance < 6 then
            gait = if roll < 0.5 then "Retreat" elseif roll < 0.85 then "Orbit" else "Sway"
        else
            gait = if roll < 0.55 then "Orbit" elseif roll < 0.8 then "Dart" else "Sway"
        end
        prowl.gait = gait
        prowl.out = false
        if random:NextNumber() < 0.35 then
            prowl.side = -prowl.side
        end
        local seconds = if gait == "Orbit"
            then random:NextNumber(1, 2.2)
            elseif gait == "Dart" then random:NextNumber(0.5, 0.9)
            elseif gait == "Retreat" then random:NextNumber(0.5, 0.9)
            else random:NextNumber(0.5, 1)
        prowl.untilAt = now + seconds
        b.model:SetAttribute("Gait", gait)
    end
    local position = b.root.Position
    local toward = flat(root.Position - position)
    local unit = if toward.Magnitude > 0.1 then toward.Unit else flat(b.root.CFrame.LookVector).Unit
    local tangent = Vector3.new(-unit.Z, 0, unit.X) * prowl.side
    local walk = phase.walkSpeed
    local velocity: Vector3
    if prowl.gait == "Orbit" then
        -- Round the prey, drifting in and out, the pace rising and falling.
        local want = orbit + 2.5 * math.sin(now * 1.3)
        local radial = math.clamp((distance - want) * 2.2, -walk, walk)
        velocity = tangent * walk * (0.85 + 0.3 * math.sin(now * 2.1)) + unit * radial
    elseif prowl.gait == "Dart" then
        if not prowl.out and distance < math.min(orbit, 6) then
            prowl.out = true
        end
        if distance > orbit + 10 then
            -- Closing the distance.
            velocity = unit * phase.burstSpeed
        elseif prowl.out then
            velocity = -unit * phase.burstSpeed * 0.7 + tangent * walk * 0.5
        else
            velocity = unit * phase.burstSpeed + tangent * walk * 0.3
        end
    elseif prowl.gait == "Retreat" then
        velocity = -unit * walk * 1.1 + tangent * walk * 0.4
    elseif prowl.gait == "Sway" then
        velocity = tangent * walk * 0.4 * math.sin(now * 2.4)
    else
        velocity = Vector3.zero
    end
    BossMotion.want(m, velocity, phase.accel)
    BossMotion.face(m, root.Position, if brain.phase >= 2 then 6 else 9)
end

local function onEvent(m: BossMotion.Motion, b: Built, out: BossBrain.Output, target: Player?)
    local attack = out.attack
    local step = if attack ~= nil and out.stepIndex > 0 then attack.steps[out.stepIndex] else nil
    local root = if target ~= nil then rootOf(target) else nil
    if out.event == "Ready" then
        local previous = b.model:GetAttribute("MoveStage") == "Recover"
        clearMoves(b)
        -- Sometimes a hop back out of reach before prowling again.
        if previous and root ~= nil and random:NextNumber() < BACKSTEP_CHANCE then
            local away = flat(b.root.Position - root.Position)
            if away.Magnitude > 0.1 then
                BossMotion.dash(m, away, 40, 9, 0.35)
                b.model:SetAttribute("Evade", serverNow())
            end
        end
    elseif out.event == "Tell" and attack ~= nil and step ~= nil then
        BossMotion.stop(m, STOP_ACCEL)
        if root ~= nil then
            BossMotion.face(m, root.Position, 14)
        end
        setAttributes(b.model, {
            Move = attack.id,
            MoveStep = out.stepIndex,
            MoveStage = "Tell",
            MoveAt = serverNow(),
            MoveSeconds = step.tell,
            Charged = step.charged,
        })
        fx(if attack.kind == "Charge" then "Growl" else "Tell", b.root.Position, step.tell)
    elseif out.event == "Strike" and attack ~= nil and step ~= nil then
        setAttributes(b.model, { MoveStage = "Strike", MoveAt = serverNow(), MoveSeconds = step.active })
        local kind = attack.kind
        if kind == "Jab" or kind == "Bash" then
            startLunge(m, b, step)
            coneHit(b, step, attack, 0)
        elseif kind == "Sweep" then
            startLunge(m, b, step)
            -- The first swing goes right to left, the backhand left to right.
            coneHit(b, step, attack, if out.stepIndex % 2 == 1 then -1 else 1)
        elseif kind == "Smash" then
            startLunge(m, b, step)
            smash(b, step, attack)
        elseif kind == "Charge" then
            startCharge(m, b, step, target)
        elseif kind == "Throw" then
            BossMotion.stop(m, STOP_ACCEL)
            startThrow(b, step, attack, target)
        elseif kind == "Whirlwind" then
            whirl = { nextTickAt = os.clock() }
            fx("Whirlwind", b.root.Position, step.active)
        elseif kind == "LeapSlam" then
            startLeap(m, b, step, target)
        elseif kind == "EmberRain" then
            BossMotion.stop(m, STOP_ACCEL)
            startEmbers(b, step, attack)
        end
        fx("Strike", b.root.Position, step.active)
    elseif out.event == "AttackEnd" and attack ~= nil then
        local last = attack.steps[#attack.steps]
        if attack.kind == "Charge" then
            charge = nil
            fx("Skid", b.root.Position, attack.recover)
        elseif attack.kind == "LeapSlam" then
            land(b, last, attack)
        elseif attack.kind == "Whirlwind" then
            whirl = nil
        end
        BossMotion.stop(m, if attack.kind == "Charge" then 70 else STOP_ACCEL)
        setAttributes(b.model, { MoveStage = "Recover", MoveAt = serverNow(), MoveSeconds = attack.recover })
    elseif out.event == "PhaseChange" then
        clearMoves(b)
        BossMotion.stop(m, STOP_ACCEL)
        sceneDone.rageScream = nil
        sceneDone.rageWeapon = nil
        setAttributes(b.model, { Phase = brain.phase, PhaseAt = serverNow() })
    elseif out.event == "PhaseResume" then
        health = math.min(maxHealth, health + math.round(maxHealth * definition.phaseHeal))
        syncHealth(b)
    elseif out.event == "Plea" then
        clearMoves(b)
        BossMotion.stop(m, STOP_ACCEL)
        b.model:SetAttribute("PleaAt", serverNow())
        fx("Plea", b.root.Position)
        voice(definition.plea.text, definition.plea.speaker, definition.plea.seconds)
    elseif out.event == "PleaEnd" then
        fx("Roar", b.root.Position)
    end
end

local function updateFighters()
    local b = built
    local a = arena
    if b == nil or a == nil then
        return
    end
    for _, player in Players:GetPlayers() do
        local root = rootOf(player)
        if fighters[player] then
            if root == nil then
                -- Fallen: they wake at the Camp, out of the fight.
                leave(player, false)
            elseif not inArena(root.Position, LEAVE_MARGIN) then
                local back = a.entry
                if back ~= nil then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.CFrame = back.CFrame
                    tell(player, "Pulled")
                end
            end
        elseif
            root ~= nil
            and brain.mode ~= "Defeated"
            and inArena(root.Position, 0)
            and PlayerDataService.getData(player) ~= nil
            and not hasBeaten(player)
        then
            join(player)
        end
    end
    if next(fighters) == nil and brain.mode ~= "Dormant" and brain.mode ~= "Defeated" then
        resetFight()
    end
end

-- The intro and the phase change: the moments when he turns, and when he roars.
local function updateScenes(m: BossMotion.Motion, b: Built, now: number)
    if brain.mode == "Awaken" then
        local t = now - brain.modeSince
        local marks = definition.intro.marks
        if t >= marks.turn then
            local target = nearestFighter(b.root.Position)
            local root = if target ~= nil then rootOf(target) else nil
            if root ~= nil then
                -- He turns slowly round to face them, easing into it (his feet step
                -- round under him on every screen).
                BossMotion.face(m, root.Position, 1.15 * math.clamp((t - marks.turn) / 0.8, 0.2, 1))
            end
        else
            BossMotion.face(m, nil, 0.01)
        end
        if t >= marks.roar and not sceneDone.introRoar then
            sceneDone.introRoar = true
            fx("Roar", b.root.Position, 1.5)
        end
    elseif brain.mode == "PhaseChange" then
        local t = now - brain.modeSince
        local target = nearestFighter(b.root.Position)
        local root = if target ~= nil then rootOf(target) else nil
        if root ~= nil then
            BossMotion.face(m, root.Position, 1.5)
        end
        if t >= definition.rage.marks.weapon and not sceneDone.rageWeapon then
            -- The flames take the spear, and it comes out of them a mace.
            sceneDone.rageWeapon = true
            setWeapon(b, "Mace")
            setForm(b, "Burned")
        end
        if t >= definition.rage.marks.scream and not sceneDone.rageScream then
            sceneDone.rageScream = true
            fx("Roar", b.root.Position, 2)
        end
    end
end

local fightersCheckAt = 0

local function update(dt: number)
    local b = built
    local m = motion
    if b == nil or m == nil then
        return
    end
    local now = os.clock()
    if now >= fightersCheckAt then
        fightersCheckAt = now + FIGHTERS_SECONDS
        updateFighters()
    end
    if brain.mode == "Defeated" then
        updateEnding(b, now)
        BossMotion.update(m, dt, arena)
        if ending == nil and resetAt ~= nil and now >= resetAt then
            respawn()
        end
        return
    end
    if brain.mode == "Dormant" then
        return
    end

    local target, distance = nearestFighter(b.root.Position)
    local out = BossBrain.step(brain, definition, {
        now = now,
        targetDistance = distance,
        healthFraction = health / math.max(maxHealth, 1),
        roll = function()
            return random:NextNumber()
        end,
    })
    if out.event ~= "None" then
        onEvent(m, b, out, target)
    end
    -- His last hit may have just felled him.
    if (brain.mode :: BossBrain.Mode) == "Defeated" then
        return
    end

    local attack = brain.attack
    local step = if attack ~= nil and brain.stepIndex > 0 then attack.steps[brain.stepIndex] else nil
    local root = if target ~= nil then rootOf(target) else nil
    if brain.mode == "Stalk" then
        if not BossMotion.dashing(m) then
            updateProwl(m, b, target, distance, now)
        end
    elseif brain.mode == "Tell" and step ~= nil then
        -- He tracks his prey through most of the tell, then commits.
        local since = now - brain.modeSince
        if root ~= nil then
            local rate = if since < 0.15 then 14 elseif since < step.tell * 0.6 then 4 else 0.3
            BossMotion.face(m, root.Position, rate)
        end
    elseif brain.mode == "Active" and attack ~= nil and step ~= nil then
        if attack.kind == "Charge" then
            chargeContact(b, step, attack)
        elseif attack.kind == "Whirlwind" then
            -- The spin drifts after its prey.
            if root ~= nil then
                local toward = flat(root.Position - b.root.Position)
                local speed = attack.speed or 10
                BossMotion.want(m, if toward.Magnitude > 2 then toward.Unit * speed else Vector3.zero, 40)
                BossMotion.face(m, root.Position, 3)
            end
            whirlContact(b, step, attack, now)
        end
    elseif brain.mode == "Recover" then
        if root ~= nil then
            BossMotion.face(m, root.Position, 1.5)
        end
    end
    if throw ~= nil and attack ~= nil and attack.kind == "Throw" then
        throwContact(attack.steps[1])
    end
    updateThrow(now)
    updateEmbers(now)
    updateScenes(m, b, now)
    BossMotion.update(m, dt, arena)
    b.model:SetAttribute("State", brain.mode)
end

-- Spawning -------------------------------------------------------------------------

local function spawnLion(at: CFrame): Built?
    local ground = Vector3.new(at.Position.X, at.Position.Y - 0.5, at.Position.Z)
    local made: Built? = nil
    local template = EnemyModels.template("GateLion")
    if template ~= nil then
        local ok, result = pcall(EnemyModels.gateLionFromArt, template, ground)
        if ok then
            made = result
        else
            warn(`[BossService] The Gate Lion art failed, using the greybox: {result}`)
        end
    end
    if made == nil then
        made = EnemyModels.gateLion(ground)
    elseif template ~= nil then
        -- Phase 2's burned body, if its art is imported.
        local burned = EnemyModels.template("GateLionBurned")
        if burned ~= nil then
            local ok, result = pcall(EnemyModels.addBurnedForm, made, burned)
            if not ok then
                warn(`[BossService] The burned Gate Lion art failed: {result}`)
            end
        end
    end
    return made
end

-- A fresh Lion at his spot (at the start, and after each ending), kneeling.
local function setUpLion(): boolean
    local at = spot
    local parent = folder
    if at == nil or parent == nil then
        return false
    end
    local made = spawnLion(at)
    if made == nil then
        return false
    end
    built = made
    local model = made.model
    model.Name = "GateLion"
    -- Streams in whole, so the client animator always has every joint.
    model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
    health = baseHealth()
    maxHealth = health
    setAttributes(model, {
        EnemyId = BOSS_ID,
        EnemyType = BOSS_ID,
        Boss = true,
        BossId = BOSS_ID,
        DisplayName = definition.displayName,
        Title = definition.title,
        Level = definition.level,
        Health = health,
        MaxHealth = maxHealth,
        State = "Dormant",
        Phase = 1,
        Gait = "Hold",
        Move = "",
        MoveStep = 0,
        MoveStage = "",
        MoveAt = 0,
        MoveSeconds = 0,
        Charged = false,
        Unarmed = false,
        Weapon = "Spear",
        Form = "Beast",
        Evade = 0,
        Ending = "",
        EndingAt = 0,
    })
    local box, boxSize = model:GetBoundingBox()
    model:SetAttribute("TopOffset", box.Position.Y + boxSize.Y / 2 - made.root.Position.Y)
    for _, state in
        {
            Enum.HumanoidStateType.FallingDown,
            Enum.HumanoidStateType.Ragdoll,
            Enum.HumanoidStateType.Climbing,
            Enum.HumanoidStateType.Seated,
        }
    do
        made.humanoid:SetStateEnabled(state, false)
    end
    setUpSpear(made)
    CollisionGroups.assign(model, CollisionGroups.Enemies)
    CollectionService:AddTag(model, "Enemy")
    CollectionService:AddTag(model, "Boss")
    model.Parent = parent
    made.root:SetNetworkOwner(nil)
    motion = BossMotion.new(made.root, made.humanoid)
    kneel()
    EnemyService.addTarget({ id = BOSS_ID, model = model, root = made.root, damage = onDamaged })
    return true
end

respawn = function()
    local old = built
    EnemyService.removeTarget(BOSS_ID)
    built = nil
    motion = nil
    spear = nil
    spearHand = nil
    throw = nil
    table.clear(fighters)
    table.clear(attackers)
    table.clear(embers)
    table.clear(sceneDone)
    ending = nil
    removePrompts()
    resetAt = nil
    BossBrain.reset(brain, os.clock())
    if old ~= nil then
        old.model:Destroy()
    end
    setUpLion()
end

function BossService.start()
    Net.event(Remotes.SkipBossScene).OnServerEvent:Connect(onSkipScene)
    local spotPart: Instance? = CollectionService:GetTagged("GateLionSpot")[1]
    if spotPart == nil or not spotPart:IsA("BasePart") then
        -- No Undercroft in this world (its art isn't imported): no fight.
        return
    end
    spot = spotPart.CFrame
    local box: BasePart? = nil
    local entry: BasePart? = nil
    local obstacles: { BasePart } = {}
    for _, part in CollectionService:GetTagged("BossArena") do
        if part:IsA("BasePart") and part:GetAttribute("Boss") == BOSS_ID then
            box = part
        end
    end
    for _, part in CollectionService:GetTagged("BossEntry") do
        if part:IsA("BasePart") and part:GetAttribute("Boss") == BOSS_ID then
            entry = part
        end
    end
    for _, part in CollectionService:GetTagged("BossObstacle") do
        if part:IsA("BasePart") then
            table.insert(obstacles, part)
        end
    end
    if box == nil then
        warn("[BossService] The Undercroft has no arena mark; the Gate Lion stays asleep")
        return
    end
    arena = BossArena.new(box, obstacles, entry, WALL_INSET)
    local holder = Instance.new("Folder")
    holder.Name = "Bosses"
    holder.Parent = workspace
    folder = holder
    if not setUpLion() then
        return
    end

    Players.PlayerRemoving:Connect(function(player: Player)
        fighters[player] = nil
        attackers[player] = nil
        local current = ending
        if current ~= nil then
            current.witnesses[player] = nil
        end
    end)

    RunService.Heartbeat:Connect(function(dt: number)
        local ok, err = pcall(function(): any
            update(dt)
            return nil
        end)
        if not ok then
            warn(`[BossService] {err}`)
        end
    end)
end

return BossService
