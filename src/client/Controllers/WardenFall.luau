--!strict

--[[
    The Warden's end (M4, docs 17-Warden-Defeat.md), on this screen.

    His swords burst and he drops out of the air onto his feet. His wings fall off him
    feather by feather, and the storm stops. The chains he once called take hold of him by
    themselves, and far off the fingers of the hand begin to move. He holds his hand out to
    you, and says nothing; and he turns to stone from the feet up, as the giants did in the
    Stilling, until the light in his hood goes out and there is a face in there. Then the
    chains pull the statue apart. All that is left is his head, in its hood, on the stone;
    and when morning comes a small light leaves it. It leads the stairs of light up into the
    sky (StairsOfLight draws them).

    All of it follows from the scene's time (Config/WardenScenes.fall), like WardenChange.
    The cameras and his words are WardenFallFilm; the stone is WardenStone.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local HeavenStairs = require(Shared:WaitForChild("World"):WaitForChild("HeavenStairs"))
local Sfx = require(Config:WaitForChild("Sfx"))
local WardenScenes = require(Config:WaitForChild("WardenScenes"))

local EnemyFxController = require(script.Parent.EnemyFxController)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local StairsOfLight = require(script.Parent.StairsOfLight)
local WardenBody = require(script.Parent.WardenBody)
local WardenGreatChains = require(script.Parent.WardenGreatChains)
local WardenHand = require(script.Parent.WardenHand)
local WardenIntro = require(script.Parent.WardenIntro)
local WardenStone = require(script.Parent.WardenStone)

local scene = WardenScenes.fall
local marks = scene.marks

local MOON = Color3.fromHex("#9A93C4")
local LIGHTNING = Color3.fromHex("#C9CEFF")
local GLASS = Color3.fromHex("#0A0810")
local SOUL = Color3.fromHex("#FFF1CF")

-- How high he hangs as the scene begins, over what his hovering pose gives him.
local HANGS = 3
local GRAVITY = 46
-- His feathers go in the order they came, backwards.
local FEATHERS = WardenBody.Feathers
-- The chains: where each comes from (from his spot; he faces -Z), out of the hand, high up;
-- what it takes hold of, there and in that joint's own axes; and what it pulls off him, when.
type Hook = { from: Vector3, joint: string, at: Vector3, takes: WardenStone.Group, pulls: number }
local HOOKS: { Hook } = {
    {
        from = Vector3.new(-84, 176, 90),
        joint = "ArmL_Fore",
        at = Vector3.new(0, -2.6, 0),
        takes = "ArmL",
        pulls = marks.arms + 0.8,
    },
    {
        from = Vector3.new(92, 188, 84),
        joint = "ArmR_Fore",
        at = Vector3.new(0, -2.6, 0),
        takes = "ArmR",
        pulls = marks.arms,
    },
    {
        from = Vector3.new(-118, 136, 40),
        joint = "Hips",
        at = Vector3.new(0, 0.4, 1.25),
        takes = "Legs",
        pulls = marks.legs,
    },
    {
        from = Vector3.new(30, 206, 74),
        joint = "Torso",
        at = Vector3.new(0, 5.2, 1.7),
        takes = "Body",
        pulls = marks.neck,
    },
}
local CHAIN_REACH = 236
-- How long what a chain has torn off takes to be gone, up into the hand.
local HAUL_SECONDS = 1.9
-- The front of the stone goes up him from here to here (studs over the ground), and each
-- piece turns while it passes this far on either side of its place.
local STONE_FROM, STONE_TO, STONE_EDGE = -2, 26, 1.7
-- These break off and are left where he stood: they fall, and are dust.
local CRUMBLES = { "LegR_Foot", "LegL_Foot", "RobeF_R_3", "RobeF_L_3", "RobeS_R_3", "RobeS_L_3" }
local RUBBLE = Color3.fromHex("#6F6B78")
-- How long his head is in the air after it has hit the stone, the first time and the second,
-- and how much of the way to where it lies it has gone by the first and by the second.
local BOUNCES = { 0.46, 0.24 }
local BOUNCED = { 0.62, 0.9 }

local WardenFall = {}

-- Something that has come off him: thrown from where it was at `at` seconds.
-- It lands turned like `flat`, `thick` off the ground; a `heavy` one is heard.
type Piece = {
    part: BasePart,
    from: CFrame,
    speed: Vector3,
    spin: Vector3,
    at: number,
    flat: CFrame,
    thick: number,
    heavy: boolean,
}

-- What the scene asks of the field round it (WardenArenaController).
export type Field = {
    -- How much cold light comes down on the field, 0 to 1.
    light: (k: number) -> (),
    -- How much of what stands round it is shown, all at once, 0 to 1. (But not the chains
    -- between the fingers: they have come for him.)
    show: (k: number) -> (),
    -- How far the stairs of light have grown, 0 to 1.
    stairs: (k: number) -> (),
}

export type Act = {
    body: WardenBody.Body,
    spot: CFrame,
    folder: Folder,
    field: Field,
    chains: WardenGreatChains.Chains,
    -- Him in stone, once that has begun; and as he stands when it is done: each of its blocks,
    -- the middle of each limb, the joint that carries his head, and where the chains have him.
    statue: { WardenStone.Block },
    still: { places: { CFrame }, middles: { [string]: Vector3 }, neck: CFrame, hooks: { Vector3 } }?,
    -- His head on its own, and what it falls from, how fast it gets there.
    head: WardenStone.Head?,
    falls: { from: CFrame, to: CFrame, drop: number, seconds: number }?,
    key: PointLight,
    rift: PointLight,
    pieces: { Piece },
    soul: { part: Part, light: PointLight, trail: Trail }?,
    done: { [string]: boolean },
    last: number,
}

local function smooth(from: number, to: number, t: number): number
    local x = math.clamp((t - from) / math.max(to - from, 0.001), 0, 1)
    return x * x * (3 - 2 * x)
end

local function hold(from: number, to: number, away: number, gone: number, t: number): number
    return smooth(from, to, t) * (1 - smooth(away, gone, t))
end

local function softness(): number
    return if GuiService.ReducedMotionEnabled then 0.35 else 1
end

-- Where he is `t` seconds in: the ground under his hips, wherever that is.
function WardenFall.place(spot: CFrame, t: number): CFrame
    local drop = math.clamp((t - marks.burst - 0.15) / (marks.land - marks.burst - 0.15), 0, 1)
    -- He looks over his shoulder at the hand, and then at you again, faster. (The chains have
    -- him by the arms: he can't turn his back.)
    local yaw = 0.95 * hold(marks.look, marks.look + 1.2, marks.turn, marks.turn + 0.8, t)
    return spot * CFrame.new(0, HANGS * (1 - drop * drop), 0) * CFrame.Angles(0, yaw, 0)
end

function WardenFall.new(body: WardenBody.Body, spot: CFrame, parent: Instance, field: Field): Act
    local folder = Instance.new("Folder")
    folder.Name = "WardenFall"
    folder.Parent = parent
    local from = {}
    for i, hook in HOOKS do
        from[i] = spot * hook.from
    end
    return {
        body = body,
        spot = spot,
        folder = folder,
        field = field,
        chains = WardenGreatChains.build(from, CHAIN_REACH, folder),
        key = WardenIntro.lightAt(spot.Position, MOON, 60, 0, folder),
        rift = WardenIntro.lightAt(spot.Position, LIGHTNING, 50, 0, folder),
        statue = {},
        still = nil,
        head = nil,
        falls = nil,
        pieces = {},
        soul = nil,
        done = {},
        last = 0,
    }
end

-- What was him goes: the statue, or as much as there is of it.
local function clearStatue(act: Act)
    for _, block in act.statue do
        WardenStone.release(block, act.body.faded)
    end
    act.statue = {}
end

-- It is over: only his head is left, lying there.
function WardenFall.destroy(act: Act)
    act.field.light(0)
    act.field.show(0)
    WardenHand.close(0)
    clearStatue(act)
    act.folder:Destroy()
end

-- How something of this size lies on the ground: its longest side along `way`, its thinnest
-- up and down.
local function lyingFlat(size: Vector3, way: Vector3): CFrame
    local along = Vector3.new(way.X, 0, way.Z)
    along = if along.Magnitude > 0.01 then along.Unit else Vector3.xAxis
    local sizes = { size.X, size.Y, size.Z }
    local thin, long = 1, 1
    for i = 2, 3 do
        thin = if sizes[i] < sizes[thin] then i else thin
        long = if sizes[i] >= sizes[long] then i else long
    end
    if thin == long then
        return CFrame.new()
    end
    local axes: { [number]: Vector3 } = { [thin] = Vector3.yAxis, [long] = along }
    -- The third follows from the other two (X from Y and Z, and so on round).
    local left = 6 - thin - long
    axes[left] = axes[left % 3 + 1]:Cross(axes[(left + 1) % 3 + 1])
    return CFrame.fromMatrix(Vector3.zero, axes[1], axes[2], axes[3])
end

-- Lets `part` go, `speed` studs a second and turning by `spin` (radians a second).
local function throw(act: Act, part: BasePart, speed: Vector3, spin: Vector3, t: number, heavy: boolean)
    table.insert(act.pieces, {
        part = part,
        from = part.CFrame,
        speed = speed,
        spin = spin,
        at = t,
        flat = lyingFlat(part.Size, speed),
        thick = math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2,
        heavy = heavy,
    })
end

local function splinter(material: Enum.Material, color: Color3): WedgePart
    local shard = Instance.new("WedgePart")
    shard.Name = "WardenShard"
    shard.Anchored = true
    shard.CanCollide = false
    shard.CanQuery = false
    shard.CanTouch = false
    shard.CastShadow = false
    shard.Material = material
    shard.Color = color
    return shard
end

-- Stone breaking off him, thrown out from `at` (world), so many bits of it.
local function rubble(act: Act, at: Vector3, count: number, t: number)
    local rng = Random.new(count + math.floor(t * 10))
    for i = 1, math.round(count * SkyParts.share()) do
        local bit = splinter(Enum.Material.Slate, RUBBLE)
        bit.Size = Vector3.new(rng:NextNumber(0.4, 1.3), rng:NextNumber(0.4, 1.1), rng:NextNumber(0.5, 1.6))
        bit.CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)))
            * CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), 0)
        bit.Parent = act.folder
        local out = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.2, 1), rng:NextNumber(-1, 1)).Unit
        local spin = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
        throw(act, bit, out * rng:NextNumber(4, 15), spin, t, i == 1)
    end
end

-- A sword that has burst: shards of black glass all along where it was.
local function shatter(act: Act, name: string, t: number)
    local rng = Random.new(#name + string.byte(name, #name))
    local grip = WardenBody.joint(act.body, name)
    for i = 1, math.round(11 * (0.5 + 0.5 * SkyParts.share())) do
        local along = 3 + i * 2.2
        local shard = splinter(Enum.Material.Glass, GLASS)
        shard.Reflectance = 0.18
        shard.Size = Vector3.new(0.35, rng:NextNumber(1.4, 3.2), rng:NextNumber(1, 2.4))
        shard.CFrame = grip
            * CFrame.new(rng:NextNumber(-0.4, 0.4), along, rng:NextNumber(-1, 1))
            * CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), 0)
        shard.Parent = act.folder
        local out = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.1, 1), rng:NextNumber(-1, 1)).Unit
        local spin = Vector3.new(rng:NextNumber(-7, 7), rng:NextNumber(-7, 7), rng:NextNumber(-7, 7))
        throw(act, shard, out * rng:NextNumber(8, 24), spin, t, false)
    end
end

-- One feather, dead stone again: it tips back off his shoulder.
local function moult(act: Act, index: number, t: number)
    local name = FEATHERS[#FEATHERS + 1 - index]
    local out = if string.sub(name, 5, 5) == "R" then 1 else -1
    -- (No two of them fall alike.)
    local rng = Random.new(index * 7)
    local back = act.body.ground:VectorToWorldSpace(
        Vector3.new(out * rng:NextNumber(1, 5), rng:NextNumber(0, 3), rng:NextNumber(3, 7))
    )
    local side = act.body.ground:VectorToWorldSpace(Vector3.new(0.5, 0, -out * 0.35))
    for i, part in WardenBody.shed(act.body, name, act.folder) do
        if part.Material == Enum.Material.Neon then
            -- Its lightning goes out.
            part:Destroy()
            continue
        end
        throw(act, part, back * (0.7 + 0.25 * i), side * (1 + 0.5 * i), t, true)
    end
end

-- Everything that has come off him, falling: it lands flat, lies there, and goes to dust.
local function letFall(act: Act, t: number)
    for index = #act.pieces, 1, -1 do
        local piece = act.pieces[index]
        local since = t - piece.at
        local drop = piece.from.Position.Y - act.spot.Position.Y - piece.thick
        -- When it reaches the stone.
        local speed = piece.speed.Y
        local lands = (speed + math.sqrt(math.max(speed * speed + 2 * GRAVITY * drop, 0))) / GRAVITY
        local x = math.clamp(since, 0, lands)
        local k = x / math.max(lands, 0.01)
        local at = piece.from.Position + piece.speed * x - Vector3.yAxis * (GRAVITY * x * x / 2)
        local spin = piece.spin * x * (1 - k)
        piece.part.CFrame = CFrame.new(at)
            * CFrame.Angles(spin.X, spin.Y, spin.Z)
            * piece.from.Rotation:Lerp(piece.flat, k * k)
        if since >= lands and piece.heavy then
            piece.heavy = false
            EnemyFxController.dust(at, 6, 12, 1.8)
            SoundPlayer.play(Sfx.warden.burstStone, at, 0.35)
        end
        local dust = smooth(lands + 1.6, lands + 3.4, since)
        if dust > 0 then
            piece.part.Transparency = dust
        end
        if dust >= 1 then
            piece.part:Destroy()
            table.remove(act.pieces, index)
        end
    end
end

-- How far the stairs have grown.
function WardenFall.stairs(t: number): number
    return HeavenStairs.growth((t - marks.stairs) / (marks.risen - marks.stairs))
end

-- How far ahead of the stairs it goes (a share of the way), and how high over them.
local LEADS, LEADS_HIGH = 0.06, 5

-- The first light that was ever put out: up out of his hood, to you, back to where he stood,
-- and up, with the stairs behind it, to the gate at the top of them.
local function lightAt(spot: CFrame, t: number): CFrame
    local since = t - marks.light
    local lift = smooth(0, 1.3, since)
    local pass = smooth(1.1, 2.9, since)
    local on = smooth(2.9, marks.stairs - marks.light, since)
    local lies = WardenScenes.places.head
    local at = Vector3.new(lies.x, 1.6 + 4.6 * lift, lies.z)
        :Lerp(Vector3.new(3.4, 5.2, -WardenScenes.places.back + 1), pass)
    local drift = Vector3.new(0.5 * math.sin(since * 1.7), 0.35 * math.sin(since * 2.3), 0.5 * math.cos(since * 1.9))
    local free = spot * (at + drift * lift)
    if on <= 0 then
        return CFrame.new(free)
    end
    local up = WardenFall.stairs(t)
    local lead = StairsOfLight.at(StairsOfLight.originOf(spot), up + LEADS * smooth(0, 0.1, up)).Position
    return CFrame.new(free:Lerp(lead + Vector3.new(0, LEADS_HIGH, 0) + drift * 0.6, on))
end

local function soulLeaves(act: Act, t: number)
    if t < marks.light then
        return
    end
    local soul = act.soul
    if soul == nil then
        local light = WardenIntro.lightAt(act.spot.Position, SOUL, 26, 0, act.folder)
        local part = light.Parent :: Part
        part.Name = "WardenFirstLight"
        part.Size = Vector3.one * 0.55
        part.Material = Enum.Material.Neon
        part.Color = SOUL
        local a, b = Instance.new("Attachment"), Instance.new("Attachment")
        a.Position, b.Position = Vector3.new(0, 0.22, 0), Vector3.new(0, -0.22, 0)
        a.Parent, b.Parent = part, part
        local trail = Instance.new("Trail")
        trail.Attachment0, trail.Attachment1 = a, b
        trail.FaceCamera = true
        trail.Color = ColorSequence.new(SOUL)
        trail.Transparency = NumberSequence.new(0.35, 1)
        trail.WidthScale = NumberSequence.new(1, 0)
        trail.LightEmission = 1
        trail.LightInfluence = 0
        trail.Lifetime = 0.9
        trail.Parent = part
        soul = { part = part, light = light, trail = trail }
        act.soul = soul
    end
    if soul ~= nil then
        local shown = smooth(marks.light, marks.light + 0.8, t)
        soul.part.CFrame = lightAt(act.spot, t)
        soul.part.Transparency = 1 - shown
        soul.light.Brightness = 2.4 * shown
    end
end

-- Where that light is, for the camera.
function WardenFall.lightAt(act: Act, t: number): Vector3
    return lightAt(act.spot, math.max(t, marks.light)).Position
end

type Reaches = { [string]: WardenBody.Reach }

-- A hand whose fingers point along `way`, its palm towards `palm` (both in his frame).
local function handTo(at: Vector3, way: Vector3, palm: Vector3): CFrame
    local y = -way.Unit
    local z = -(palm - way.Unit * palm:Dot(way.Unit)).Unit
    return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

-- With nothing left to hold, his arms hang; then the chains have them, and draw them out and
-- back. But he has others: one of those he holds out to you, open, palm up.
local function arms(ground: CFrame, t: number, reaches: Reaches)
    local much = smooth(marks.burst + 0.2, marks.land + 0.5, t)
    if much <= 0 then
        return
    end
    local caught = smooth(marks.hooked, marks.hooked + 0.35, t)
    local begs = smooth(marks.reach, marks.reach + 1.2, t)
    -- (As far as he can, before it is stone.)
    local further = smooth(marks.stone + 2.4, marks.stone + 4.6, t)
    local alive = 1 - smooth(marks.stone + 2, marks.stone + 5, t)
    local shiver = 0.07 * math.sin(t * 21) * begs * alive
    for name, out in { ArmR = 1, ArmL = -1 } :: { [string]: number } do
        local hangs = handTo(
            Vector3.new(out * 3.6, 9.2 + 0.12 * math.sin(t * 1.4 + out) * alive, -1.6),
            Vector3.new(out * 0.12, -1, -0.12),
            Vector3.new(-out, 0, -0.3)
        )
        local pulled =
            handTo(Vector3.new(out * 5, 10.1, 1.5), Vector3.new(out * 0.5, -0.8, 0.25), Vector3.new(-out * 0.6, 0, -1))
        reaches[name] = {
            to = ground * hangs:Lerp(pulled, caught),
            pole = ground:VectorToWorldSpace(Vector3.new(out * 0.7, -0.5, 0.6)),
            much = much,
        }
    end
    -- (The pair he holds up beside his head sinks as his wings go.)
    local sinks = smooth(marks.crumble, marks.crumbled, t)
    for name, out in { Arm2R = 1, Arm2L = -1 } :: { [string]: number } do
        local goal = handTo(
            Vector3.new(out * 3.1, 10 + 0.1 * math.sin(t * 1.2 - out) * alive, -2.4),
            Vector3.new(out * 0.1, -1, -0.2),
            Vector3.new(-out, 0, -0.4)
        )
        if name == "Arm2R" then
            local held = handTo(
                Vector3.new(1.7, 13.4 + 0.4 * further + shiver, -7.6 - 0.4 * further),
                Vector3.new(-0.12, -0.1, -1),
                Vector3.new(0, 1, 0)
            )
            goal = goal:Lerp(held, begs)
        end
        reaches[name] = {
            to = ground * goal,
            pole = ground:VectorToWorldSpace(Vector3.new(out * 0.7, -0.6, 0.4)),
            much = sinks,
        }
    end
end

-- How far he is shaken by what happens to him: jolts that die away (radians).
local function jolt(t: number): number
    local total = 0
    local function blow(at: number, much: number)
        local since = t - at
        if since > 0 then
            total += much * math.exp(-3.4 * since) * math.sin(since * 12)
        end
    end
    blow(marks.burst, 0.16)
    blow(marks.land, 0.12)
    for i = 1, #FEATHERS do
        blow(marks.crumble + (i - 1) / (#FEATHERS - 1) * (marks.crumbled - marks.crumble), 0.045)
    end
    blow(marks.hooked, 0.15)
    return total
end

-- The stone ---------------------------------------------------------------------------

-- How high up him it has come, and how much of him is still moving: he stiffens before it
-- has reached his head.
local function front(t: number): number
    local x = math.clamp((t - marks.stone) / (marks.stoned - marks.stone), 0, 1)
    return STONE_FROM + (STONE_TO - STONE_FROM) * x
end
local STIFF = marks.stone + 5
local function living(t: number): number
    return 1 - smooth(marks.stone + 1, STIFF, t)
end

-- What he breathes by: it slows, and stops.
local function breathing(t: number): number
    local x = math.clamp(t - marks.stone, 0, STIFF - marks.stone)
    return math.min(t, marks.stone) + x - x * x / (2 * (STIFF - marks.stone))
end

local function about(at: Vector3, turn: CFrame): CFrame
    return CFrame.new(at) * turn * CFrame.new(-at)
end

-- The statue under the chains' pull, as long as it stands: it leans back, and shudders, more
-- each time something breaks.
local function strained(act: Act, t: number): CFrame
    local lean = math.rad(2.4) * smooth(marks.strain, marks.arms, t)
    local function blow(at: number, much: number)
        local since = t - at
        if since > 0 then
            lean += much * math.exp(-4 * since) * math.sin(since * 14)
        end
    end
    blow(marks.strain, 0.012)
    blow(HOOKS[1].pulls, 0.03)
    blow(HOOKS[2].pulls, 0.03)
    local shudder = 0.035 * smooth(marks.strain + 0.3, marks.arms, t) * math.sin(t * 34)
    return about(act.spot.Position, act.spot.Rotation * CFrame.Angles(lean, 0, 0) * act.spot.Rotation:Inverse())
        * CFrame.new(shudder, 0, 0)
end

-- What is left of him once his legs are gone, swinging from the chain in his back.
local function hanging(act: Act, hook: Vector3, t: number): CFrame
    local since = t - marks.legs
    if since <= 0 then
        return strained(act, t)
    end
    local settled = 1 - math.exp(-2.6 * since) * math.cos(since * 7)
    local base = strained(act, marks.legs)
    local at = base * hook
    local turn = act.spot.Rotation
        * CFrame.Angles(math.rad(-17) * settled, 0, math.rad(5) * settled)
        * act.spot.Rotation:Inverse()
    return CFrame.new(0, 1.8 * settled, 0) * about(at, turn) * base
end

-- Something torn loose by its chain, `since` seconds ago: from where the chain has it (`at`)
-- up to `to`, its middle swinging in behind.
local function hauled(at: Vector3, to: Vector3, middle: Vector3, since: number): CFrame
    local k = math.clamp(since / HAUL_SECONDS, 0, 1)
    local gone = 0.96 * (0.02 * smooth(0, 0.1, k) + 0.98 * k ^ 2.2)
    local hangs, behind = middle - at, at - to
    local turn = CFrame.new()
    local axis = hangs:Cross(behind)
    if axis.Magnitude > 0.01 then
        turn = CFrame.fromAxisAngle(axis.Unit, hangs:Angle(behind) * smooth(0, 0.35, k))
    end
    return CFrame.new((to - at) * gone) * about(at, turn)
end

-- Where a chain's end is, and all it holds: how that has moved since he was whole. `middle`
-- is the middle of what it holds, `late` how much later than the chain itself it goes.
local function heldBy(act: Act, index: number, hooks: { Vector3 }, middle: Vector3, late: number, t: number): CFrame
    local hook = HOOKS[index]
    local function before(at: number): CFrame
        return if hook.takes == "Body" then hanging(act, hooks[index], at) else strained(act, at)
    end
    if t <= hook.pulls + late then
        return before(t)
    end
    local base = before(hook.pulls + late)
    local at = base * hooks[index]
    return hauled(at, act.spot * hook.from, base * middle, t - hook.pulls - late) * base
end

-- What stays in one piece on its chain: each arm (with the links he wears at that wrist), and
-- the rest of him. His other arms go a little after the one the chain has.
local function limbOf(block: WardenStone.Block): (string, number)
    if block.group == "ArmR" or block.group == "ArmL" then
        local limb = string.match(block.name, "^Arm%d?[RL]") or block.group
        return limb, 0.08 * ((tonumber(string.sub(limb, 4, 4)) or 1) - 1)
    end
    return block.group, 0
end

local function middles(blocks: { WardenStone.Block }): { [string]: Vector3 }
    local sums: { [string]: Vector3 }, counts: { [string]: number } = {}, {}
    for _, block in blocks do
        local limb = limbOf(block)
        sums[limb] = (sums[limb] or Vector3.zero) + block.source.Position
        counts[limb] = (counts[limb] or 0) + 1
    end
    for limb, sum in sums do
        sums[limb] = sum / counts[limb]
    end
    return sums
end

-- Puts his head where it would be on him, or falling from there, or lying on the stone.
local function headAt(act: Act, still: CFrame, hooks: { Vector3 }, t: number): CFrame
    local head = act.head
    local falls = act.falls
    local on = hanging(act, hooks[4], math.min(t, marks.neck)) * still
    if head == nil or t < marks.neck then
        return on
    end
    if falls == nil then
        local ground = act.spot.Position.Y
        local made = { from = on, to = WardenStone.lies(head, act.spot), drop = 0, seconds = 0 }
        made.drop = math.max(on.Position.Y - WardenStone.height(head, on) - ground, 0.1)
        made.seconds = math.sqrt(2 * made.drop / GRAVITY)
        falls = made
        act.falls = made
    end
    if falls == nil then
        return on
    end
    local since = t - marks.neck
    local first, second = falls.seconds, falls.seconds + BOUNCES[1]
    local third = second + BOUNCES[2]
    local up, over
    if since < first then
        up, over = falls.drop - GRAVITY * since * since / 2, BOUNCED[1] * since / first
    elseif since < second then
        local x = since - first
        up = GRAVITY / 2 * x * (BOUNCES[1] - x)
        over = BOUNCED[1] + (BOUNCED[2] - BOUNCED[1]) * x / BOUNCES[1]
    else
        local x = math.min(since - second, BOUNCES[2])
        up = GRAVITY / 2 * x * (BOUNCES[2] - x)
        over = BOUNCED[2] + (1 - BOUNCED[2]) * x / BOUNCES[2]
    end
    -- Once over itself on the way down; and it rocks a little before it lies still.
    local rolls = smooth(0, 1, since / third)
    local rock = 0.2 * math.exp(-3.4 * math.max(since - third, 0)) * math.sin(math.max(since - third, 0) * 8)
    local round = act.spot.Rotation
        * CFrame.Angles(math.pi * 2 * rolls + rock, 0, rock * 0.6)
        * act.spot.Rotation:Inverse()
    local turn = round * falls.from.Rotation:Lerp(falls.to.Rotation, rolls)
    local at = falls.from.Position:Lerp(falls.to.Position, over)
    return CFrame.new(at.X, act.spot.Position.Y + WardenStone.height(head, turn) + up, at.Z) * turn
end

-- Where his head is, for the camera: on him, falling, or where it lies.
function WardenFall.headAt(act: Act): Vector3
    local head = act.head
    return if head ~= nil then head.parts[1].Position else act.body.face
end

-- The statue: its stone coming up him, and then every piece of it wherever it has got to.
-- Returns where the chains have hold.
local function turnToStone(act: Act, t: number): { Vector3 }
    local body = act.body
    local hooks: { Vector3 } = {}
    for i, hook in HOOKS do
        hooks[i] = WardenBody.joint(body, hook.joint) * hook.at
    end
    if t < marks.stone or t >= marks.black then
        return hooks
    end
    if not act.done.statue then
        act.done.statue = true
        act.statue = WardenStone.statue(body, act.folder)
    end
    local blocks = act.statue
    local reached = front(t)
    for _, block in blocks do
        if t < marks.stoned + 0.2 or block.shown < 1 then
            WardenStone.show(block, smooth(block.at - STONE_EDGE, block.at + STONE_EDGE, reached))
        end
    end
    local still = act.still
    if t < marks.stoned then
        for _, block in blocks do
            block.part.CFrame = WardenStone.at(block)
        end
        return hooks
    elseif still == nil then
        -- He is as he will be now.
        local places: { CFrame } = {}
        for i, block in blocks do
            places[i] = WardenStone.at(block)
        end
        local made = {
            places = places,
            middles = middles(blocks),
            neck = WardenBody.joint(body, "Cowl"),
            hooks = hooks,
        }
        still = made
        act.still = made
    end
    if still == nil then
        return hooks
    end
    -- The camera has just left him: from here on his head is a thing of its own.
    local head = act.head
    if head == nil and t >= marks.strain then
        local made = WardenStone.head(act.folder)
        head = made
        act.head = made
        for _, block in blocks do
            if block.group == "Head" then
                block.part.Transparency = 1
            end
        end
    end
    local top = headAt(act, still.neck, still.hooks, t)
    if head ~= nil then
        WardenStone.place(head, top)
    end
    local parts: { BasePart }, places: { CFrame } = {}, {}
    local onHead = top * still.neck:Inverse()
    for i, block in blocks do
        if block.part.Parent == nil then
            continue
        end
        local moved: CFrame
        if block.group == "Head" or block.group == "Fingers" then
            moved = onHead
        else
            local index = 1
            while HOOKS[index].takes ~= block.group do
                index += 1
            end
            local limb, late = limbOf(block)
            moved = heldBy(act, index, still.hooks, still.middles[limb], late, t)
        end
        table.insert(parts, block.part)
        table.insert(places, moved * still.places[i])
    end
    workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
    for i, hook in still.hooks do
        hooks[i] = heldBy(act, i, still.hooks, hook, 0, t) * hook
    end
    return hooks
end

-- Some blocks of the statue break off and fall by themselves.
local function breakOff(act: Act, take: (block: WardenStone.Block) -> boolean, t: number)
    for i, block in act.statue do
        if block.part.Parent ~= nil and take(block) then
            local rng = Random.new(i * 5)
            local copy = block.part:Clone()
            copy.Parent = act.folder
            block.part:Destroy()
            local out = copy.Position - act.spot.Position
            out = Vector3.new(out.X, 0, out.Z)
            out = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
            local spin = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-2, 2), rng:NextNumber(-3, 3))
            throw(act, copy, out * rng:NextNumber(1, 5) + Vector3.yAxis * rng:NextNumber(0, 5), spin, t, i % 3 == 0)
        end
    end
end

local function happens(act: Act, ground: CFrame, t: number)
    local function once(name: string, at: number, fn: () -> (), always: boolean?)
        if t >= at and not act.done[name] then
            act.done[name] = true
            -- What was over before this screen came to it stays over.
            if t - at < 0.5 or always then
                fn()
            end
        end
    end
    local chest = ground.Position + Vector3.new(0, 14, 0)
    once("crack", marks.burst - 0.9, function()
        SoundPlayer.play(Sfx.warden.finger, chest, 1, 1.4)
        SoundPlayer.play(Sfx.warden.spark, chest)
    end)
    once("burst", marks.burst, function()
        shatter(act, "SwordR", t)
        shatter(act, "SwordL", t)
        SoundPlayer.play(Sfx.warden.shatter, chest)
        SoundPlayer.play(Sfx.warden.bolt, chest)
        SoundPlayer.play(Sfx.warden.pained, chest)
        EnemyFxController.shake(1.1, 0.7)
    end)
    once("land", marks.land, function()
        WardenIntro.crackGround(act.spot, act.folder, 0.6)
        EnemyFxController.dust(act.spot.Position, 24, 16, 2.4)
        EnemyFxController.shake(0.8, 0.5)
        SoundPlayer.play(Sfx.warden.slam, act.spot.Position, 0.8)
    end)
    for i = 1, #FEATHERS do
        local at = marks.crumble + (i - 1) / (#FEATHERS - 1) * (marks.crumbled - marks.crumble)
        once(`feather{i}`, at, function()
            moult(act, i, t)
            SoundPlayer.play(Sfx.warden.slamStone, chest, 0.45, 0.8 + 0.07 * i)
        end, true)
    end
    once("chains", marks.chains, function()
        SoundPlayer.play(Sfx.warden.rattle, chest, 1, 0.55)
    end)
    once("hooked", marks.hooked, function()
        SoundPlayer.play(Sfx.warden.burst, chest, 1, 0.7)
        EnemyFxController.shake(0.7, 0.5)
    end)
    once("fingers", marks.fingers, function()
        SoundPlayer.play(Sfx.warden.fingers, chest, 1, 0.45)
        SoundPlayer.play(Sfx.warden.quake, chest)
        EnemyFxController.shake(0.5, 2.2)
    end)
    once("turn", marks.turn, function()
        SoundPlayer.play(Sfx.warden.robe, chest, 1, 1.2)
    end)
    -- Stone on stone, all the way up him.
    for i = 0, 4 do
        once(`stone{i}`, marks.stone + i * 1.45, function()
            local at = act.spot * Vector3.new(0, math.max(front(t), 0), 0)
            SoundPlayer.play(Sfx.warden.grind, at, 0.7 + 0.1 * i, 0.85 + 0.06 * i)
            EnemyFxController.dust(at, 5, 5, 1.2)
        end)
    end
    once("stoned", marks.stoned, function()
        SoundPlayer.play(Sfx.warden.impact, chest, 0.7, 0.6)
    end)
    once("strain", marks.strain, function()
        SoundPlayer.play(Sfx.warden.strain, chest, 1, 0.85)
        SoundPlayer.play(Sfx.warden.rattle, chest, 0.8, 0.6)
        EnemyFxController.dust(chest, 10, 6, 1.6)
        EnemyFxController.shake(0.35, 1.6)
    end)
    for i, name in { "ArmR_Upper", "Torso", "ArmL_Upper" } do
        once(`crack{i}`, marks.strain + 0.45 * i, function()
            local at = WardenBody.joint(act.body, name).Position
            SoundPlayer.play(Sfx.warden.burstStone, at, 0.35 + 0.1 * i, 1.25 - 0.1 * i)
            EnemyFxController.dust(at, 6, 5, 1.1)
        end)
    end
    for _, i in { 2, 1 } do
        local hook = HOOKS[i]
        once(`pull{i}`, hook.pulls, function()
            local at = WardenBody.joint(act.body, `{hook.takes}_Upper`).Position
            SoundPlayer.play(Sfx.warden.hook, at, 1, 0.65)
            SoundPlayer.play(Sfx.warden.slamStone, at, 0.8, 0.9 + 0.1 * i)
            rubble(act, at, 9, t)
            EnemyFxController.dust(at, 14, 10, 1.8)
            EnemyFxController.shake(0.8, 0.5)
        end)
    end
    once("legs", marks.legs, function()
        local at = WardenBody.joint(act.body, "Hips").Position
        breakOff(act, function(block)
            return table.find(CRUMBLES, block.name) ~= nil
        end, t)
        rubble(act, at, 14, t)
        SoundPlayer.play(Sfx.warden.hook, at, 1, 0.55)
        SoundPlayer.play(Sfx.warden.slamStone, at, 1)
        SoundPlayer.play(Sfx.warden.slamRocks, at, 0.8)
        EnemyFxController.dust(act.spot.Position, 24, 14, 2.4)
        EnemyFxController.shake(1, 0.7)
    end)
    once("neck", marks.neck, function()
        local at = WardenBody.joint(act.body, "Neck").Position
        rubble(act, at, 8, t)
        SoundPlayer.play(Sfx.warden.hook, at, 1, 0.6)
        SoundPlayer.play(Sfx.warden.burstStone, at)
        EnemyFxController.dust(at, 12, 8, 1.6)
        EnemyFxController.shake(0.7, 0.5)
    end)
    local falls = act.falls
    if falls ~= nil then
        local at = act.spot * Vector3.new(WardenScenes.places.head.x, 0, WardenScenes.places.head.z)
        once("lands", marks.neck + falls.seconds, function()
            -- The fingers that hid his face let go of it at last.
            breakOff(act, function(block)
                return block.group == "Fingers"
            end, t)
            SoundPlayer.play(Sfx.warden.slamStone, at, 0.9)
            EnemyFxController.dust(at, 16, 10, 1.8)
            EnemyFxController.shake(0.5, 0.35)
        end)
        for i, wait in { BOUNCES[1], BOUNCES[1] + BOUNCES[2] } do
            once(`bounce{i}`, marks.neck + falls.seconds + wait, function()
                SoundPlayer.play(Sfx.warden.burstStone, at, 0.45 - 0.15 * i, 1.1)
                EnemyFxController.dust(at, 5, 6, 1.1)
            end)
        end
    end
    once("close", marks.close, function()
        SoundPlayer.play(Sfx.warden.slam, chest)
        SoundPlayer.play(Sfx.warden.doom, chest)
        SoundPlayer.play(Sfx.warden.fingers, chest, 1, 0.5)
        EnemyFxController.shake(1.6, 1.4)
    end)
    once("light", marks.light, function()
        local lies = WardenScenes.places.head
        SoundPlayer.play(Sfx.warden.eyes, act.spot * Vector3.new(lies.x, 1.5, lies.z), 0.5, 1.6)
    end)
end

-- Him, `t` seconds in. Returns where he is.
function WardenFall.update(act: Act, t: number): CFrame
    local body = act.body
    local ground = WardenFall.place(act.spot, t)
    local extra: WardenBody.Extra = { reach = {}, turn = {} }

    -- Bent over by the fall, he straightens to say it; sways as his wings go; looks up at
    -- the hand; and leans out to you. As the stone takes his feet he looks down at it, and
    -- then only at you.
    local alive = living(t)
    local bent = hold(marks.burst, marks.land + 0.15, marks.land + 0.8, marks.land + 2.4, t)
    local proud = hold(marks.land + 1.2, marks.land + 2.4, marks.crumble, marks.crumble + 0.6, t)
    local spent = hold(marks.crumble + 0.3, marks.crumbled, marks.hooked, marks.hooked + 0.3, t)
    local up = hold(marks.look + 0.3, marks.look + 1.3, marks.turn, marks.turn + 0.6, t)
    local begs = smooth(marks.reach, marks.reach + 1.2, t)
    local down = hold(marks.stone + 0.5, marks.stone + 1.5, marks.stone + 2.9, marks.stone + 4.1, t)
    local sway = 0.035 * math.sin(t * 1.9) * smooth(marks.land, marks.crumbled, t) * alive
    local shaken = jolt(t) * alive
    extra.turn.Torso = CFrame.Angles(
        math.rad(-26 * bent + 4 * proud - 15 * spent + 9 * up - 11 * begs - 4 * down) + shaken,
        0.4 * up,
        sway + jolt(t + 0.08) * 0.5 * alive
    )
    extra.turn.Cowl = CFrame.Angles(
        math.rad(-24 * bent + 6 * proud - 16 * spent + 26 * up + 6 * begs - 34 * down) - shaken * 0.7,
        0.5 * up,
        -sway
    )
    arms(ground, t, extra.reach)

    -- (His wings hang as they go, and his crown of fingers draws in as he begs.)
    local droop = smooth(marks.burst, marks.land + 0.6, t)
    local left = #FEATHERS
    for i = 1, #FEATHERS do
        left -= if act.done[`feather{i}`] then 1 else 0
    end
    WardenBody.wear(body, {
        wings = true,
        feathers = left,
        hood = true,
        weapon = if t < marks.burst then "Swords" else "None",
        pinch = false,
    })
    WardenBody.pose(body, ground, {
        -- His swords crossed over him, then nothing left in his hands.
        from = "Crossed",
        to = "Open",
        k = smooth(marks.burst, marks.land + 0.25, t),
        face = 1 - 0.55 * smooth(marks.reach, marks.reach + 1.4, t),
        wings = { from = "Hover", to = "Half", k = droop },
        hood = if WardenBody.hasStorm(body) then 1 else nil,
    }, breathing(t), nil, extra)
    local gone = t >= marks.black
    WardenBody.slash(body, false)

    -- The storm in him: it flares as his swords go, and then it is running out. It wells up
    -- once more before the stone puts it out.
    local cracks = smooth(marks.burst - 1, marks.burst, t) * (1 - smooth(marks.burst, marks.burst + 0.3, t))
    local out = 1 - smooth(marks.stoned - 1.5, marks.stoned, t)
    local last = hold(marks.stoned - 3, marks.stoned - 1.9, marks.stoned - 1.5, marks.stoned, t)
    local lit = (1 - 0.55 * smooth(marks.crumble, marks.crumbled, t)) * out + 0.4 * last
    WardenBody.glow(body, {
        core = 0.9 * lit * (1 - smooth(13, 16, front(t))),
        eyes = lit,
        blade = 0,
        heat = cracks,
        storm = lit * (0.85 + 0.15 * math.sin(t * 9) * (1 - lit)),
    })

    local hooks = turnToStone(act, t)
    happens(act, ground, t)
    letFall(act, t)
    soulLeaves(act, t)

    if gone then
        -- (Only once: the head is what stays.)
        if #act.chains.parts > 0 then
            clearStatue(act)
            WardenGreatChains.destroy(act.chains)
        end
        WardenBody.fade(body, 1)
        WardenStone.lay(act.folder.Parent :: Instance, act.spot)
        if act.head ~= nil then
            act.head.model:Destroy()
            act.head = nil
        end
    else
        WardenBody.fade(body, 0)
        local flown = math.clamp((t - marks.chains) / (marks.hooked - marks.chains), 0, 1)
        local far, tight = flown * flown * (0.4 + 0.6 * flown), smooth(marks.hooked, marks.hooked + 0.7, t)
        local outs: { number }, tights: { number } = {}, {}
        for i, hook in HOOKS do
            outs[i] = if t < hook.pulls + HAUL_SECONDS then far else 0
            -- (They slacken again as he turns to stone, until they pull.)
            tights[i] = tight * (1 - 0.35 * hold(marks.stone, marks.stoned, marks.strain, marks.strain + 0.5, t))
        end
        if t > marks.chains then
            WardenGreatChains.draw(act.chains, hooks, outs, tights, 0)
        end
    end

    -- The hand: it stirs, and then shuts on what the chains bring it.
    WardenHand.close(
        if gone then 0 else 0.3 * smooth(marks.fingers, marks.stoned, t) + 0.7 * smooth(marks.legs, marks.close, t)
    )

    local from = act.spot.Rotation + ground.Position;
    (act.key.Parent :: BasePart).Position = (from * CFrame.new(-9, 17, -15)).Position
    act.key.Brightness = if gone then 0 else 1.7
    (act.rift.Parent :: BasePart).Position = body.face
    act.rift.Brightness = if gone then 0 else (0.9 * lit + 5 * cracks) * softness()
    local shown = hold(marks.fingers - 0.3, marks.fingers + 1.2, marks.close, marks.black, t)
    act.field.light(if gone then 0 else 0.4 + 0.3 * shown)
    act.field.show(0.62 * shown)
    act.field.stairs(WardenFall.stairs(t))

    act.last = t
    return ground
end

return WardenFall
