--!strict

--[[
    The Warden's end (M4, docs 17-Warden-Defeat.md, "The hand closes"), on this screen. He
    told you at the start that he begged, and that you will; so he is the one who begs.

    His swords burst and he drops out of the air onto his feet. His wings fall off him
    feather by feather, and the storm stops. The chains he once called come for him by
    themselves, and far off the fingers of the hand begin to move. He holds his hand out to
    you, and they drag him up into the dark, where the hand shuts. Then morning comes: his
    empty hood drifts down onto the stone, and a small light leaves it.

    All of it follows from the scene's time (Config/WardenScenes.fall), like WardenChange.
    The cameras and his words are WardenFallFilm.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sfx = require(Config:WaitForChild("Sfx"))
local WardenScenes = require(Config:WaitForChild("WardenScenes"))
local WardenStormRig = require(Config:WaitForChild("WardenStormRig"))

local EnemyFxController = require(script.Parent.EnemyFxController)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenBody = require(script.Parent.WardenBody)
local WardenGreatChains = require(script.Parent.WardenGreatChains)
local WardenHand = require(script.Parent.WardenHand)
local WardenIntro = require(script.Parent.WardenIntro)

local scene = WardenScenes.fall
local marks = scene.marks

local MOON = Color3.fromHex("#9A93C4")
local LIGHTNING = Color3.fromHex("#C9CEFF")
local GLASS = Color3.fromHex("#0A0810")
local SOUL = Color3.fromHex("#FFF1CF")

-- How high he hangs as the scene begins, over what his hovering pose gives him.
local HANGS = 3
-- How far up the chains take him, and how far back.
local DRAGGED, DRAWN = 215, 46
local GRAVITY = 46
-- Which feathers go, in what order.
local FEATHERS = { "WingR3", "WingL2", "WingL3", "WingR2", "WingR1", "WingL1" }
-- Where the chains come from (from his spot; he faces -Z): out of the hand, high up.
local CHAINS_FROM: { Vector3 } = {
    Vector3.new(-84, 176, 90),
    Vector3.new(92, 188, 84),
    Vector3.new(-128, 128, 36),
    Vector3.new(124, 140, 30),
}
local CHAIN_REACH = 236
-- Where his empty hood comes to lie.
local HOOD_LIES = Vector3.new(0.8, 1.1, -5)
local HOOD_FROM = 62
local HOOD_TURN = CFrame.Angles(-1.2, 0.5, 0)
local HOOD = "WardenHood"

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
}

export type Act = {
    body: WardenBody.Body,
    spot: CFrame,
    folder: Folder,
    field: Field,
    chains: WardenGreatChains.Chains,
    key: PointLight,
    rift: PointLight,
    pieces: { Piece },
    hood: BasePart?,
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

-- How far along being dragged off he is: a first hard pull, then faster and faster.
local function dragged(t: number): number
    local x = math.clamp((t - marks.drag) / (marks.close - marks.drag), 0, 1)
    return 0.025 * smooth(0, 0.08, x) + 0.975 * x ^ 2.6
end

-- Where he is `t` seconds in: the ground under his hips, wherever that is.
function WardenFall.place(spot: CFrame, t: number): CFrame
    local drop = math.clamp((t - marks.burst - 0.15) / (marks.land - marks.burst - 0.15), 0, 1)
    local up = HANGS * (1 - drop * drop) + DRAGGED * dragged(t)
    -- He turns his back on you to look at the hand, and then to you again, faster.
    local yaw = math.pi * hold(marks.look, marks.look + 1.2, marks.turn, marks.turn + 0.8, t)
    return spot * CFrame.new(0, up, DRAWN * dragged(t)) * CFrame.Angles(0, yaw, 0)
end

function WardenFall.new(body: WardenBody.Body, spot: CFrame, parent: Instance, field: Field): Act
    local folder = Instance.new("Folder")
    folder.Name = "WardenFall"
    folder.Parent = parent
    local from = {}
    for i, start in CHAINS_FROM do
        from[i] = spot * start
    end
    return {
        body = body,
        spot = spot,
        folder = folder,
        field = field,
        chains = WardenGreatChains.build(from, CHAIN_REACH, folder),
        key = WardenIntro.lightAt(spot.Position, MOON, 60, 0, folder),
        rift = WardenIntro.lightAt(spot.Position, LIGHTNING, 50, 0, folder),
        pieces = {},
        hood = nil,
        soul = nil,
        done = {},
        last = 0,
    }
end

-- His hood, as it was when you met him, for the ground.
local function emptyHood(body: WardenBody.Body, parent: Instance): BasePart?
    local rig = body.rig
    local whole: BasePart? = if rig ~= nil then rig.made.Cowl else nil
    if whole == nil then
        return nil
    end
    local part = whole:Clone()
    part.Name = HOOD
    part.Transparency = 0
    part.LocalTransparencyModifier = 0
    part.Anchored = true
    part.Parent = parent
    return part
end

-- Lays his empty hood on the stone, where it stays for as long as he is beaten here.
function WardenFall.leaveHood(body: WardenBody.Body, spot: CFrame, parent: Instance)
    if parent:FindFirstChild(HOOD) ~= nil then
        return
    end
    local part = emptyHood(body, parent)
    if part ~= nil then
        part.CFrame = spot * CFrame.new(HOOD_LIES) * HOOD_TURN
    end
end

function WardenFall.takeHood(parent: Instance)
    local part = parent:FindFirstChild(HOOD)
    if part ~= nil then
        part:Destroy()
    end
end

-- It is over: only the hood is left, lying there.
function WardenFall.destroy(act: Act)
    act.field.light(0)
    act.field.show(0)
    WardenHand.close(0)
    local left = act.folder.Parent
    act.folder:Destroy()
    if left ~= nil then
        WardenFall.leaveHood(act.body, act.spot, left)
    end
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

-- A sword that has burst: shards of black glass all along where it was.
local function shatter(act: Act, name: string, t: number)
    local rng = Random.new(#name + string.byte(name, #name))
    local grip = WardenBody.joint(act.body, name)
    for i = 1, math.round(11 * (0.5 + 0.5 * SkyParts.share())) do
        local along = 3 + i * 2.2
        local shard = Instance.new("WedgePart")
        shard.Name = "WardenShard"
        shard.Anchored = true
        shard.CanCollide = false
        shard.CanQuery = false
        shard.CanTouch = false
        shard.CastShadow = false
        shard.Material = Enum.Material.Glass
        shard.Color = GLASS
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
    local name = FEATHERS[index]
    local out = if string.sub(name, 5, 5) == "R" then 1 else -1
    -- (No two of them fall alike.)
    local rng = Random.new(index * 7)
    local back = act.body.ground:VectorToWorldSpace(
        Vector3.new(out * rng:NextNumber(1.5, 8), rng:NextNumber(0, 3), rng:NextNumber(3, 10))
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

-- His hood, with nobody in it: down through the light like a leaf.
local function hoodFalls(act: Act, t: number)
    if t < marks.hood then
        return
    end
    local hood = act.hood or emptyHood(act.body, act.folder)
    act.hood = hood
    if hood == nil then
        return
    end
    local k = math.clamp((t - marks.hood) / (marks.lands - marks.hood), 0, 1)
    local left = 1 - k
    local sway = math.sin(k * 11) * left
    local at = HOOD_LIES + Vector3.new(7 * sway, HOOD_FROM * left ^ 1.35, 3 * math.cos(k * 8) * left)
    hood.CFrame = act.spot
        * CFrame.new(at)
        * CFrame.Angles(0, 2.6 * left, 0)
        * CFrame.new():Lerp(HOOD_TURN, smooth(0.55, 1, k))
        * CFrame.Angles(0.35 * math.cos(k * 11) * left, 0, -0.55 * sway)
end

-- The first light that was ever put out: up out of his hood, round you, and on.
local function lightAt(spot: CFrame, t: number): CFrame
    local since = t - marks.light
    local lift = smooth(0, 1.3, since)
    local pass = smooth(1.1, 3, since)
    local on = smooth(2.7, 4.6, since)
    local at = (HOOD_LIES + Vector3.new(0, 4.6 * lift, 0))
        :Lerp(Vector3.new(3.4, 5.2, -WardenScenes.places.back + 1), pass)
        :Lerp(Vector3.new(-9, 13, -46), on)
    local drift = Vector3.new(0.5 * math.sin(since * 1.7), 0.35 * math.sin(since * 2.3), 0.5 * math.cos(since * 1.9))
    return spot * CFrame.new(at + drift * lift)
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

-- With nothing left to hold, his arms hang. Then he holds one out to you, palm up.
local function arms(ground: CFrame, t: number, reaches: Reaches)
    local much = smooth(marks.burst + 0.2, marks.land + 0.5, t)
    if much <= 0 then
        return
    end
    local begs = smooth(marks.reach, marks.reach + 1, t)
    local shiver = 0.07 * math.sin(t * 21) * begs
    for name, out in { ArmR = 1, ArmL = -1 } :: { [string]: number } do
        local hangs = handTo(
            Vector3.new(out * 3.6, 9.2 + 0.12 * math.sin(t * 1.4 + out), -1.6),
            Vector3.new(out * 0.12, -1, -0.12),
            Vector3.new(-out, 0, -0.3)
        )
        local goal = hangs
        if name == "ArmR" then
            local held =
                handTo(Vector3.new(1.5, 13.6 + shiver, -8.6), Vector3.new(-0.12, -0.1, -1), Vector3.new(0, 1, 0))
            goal = hangs:Lerp(held, begs)
        end
        reaches[name] = {
            to = ground * goal,
            pole = ground:VectorToWorldSpace(Vector3.new(out * 0.7, -0.5, 0.6)),
            much = much,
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
    blow(marks.drag, 0.2)
    return total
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
    once("drag", marks.drag, function()
        SoundPlayer.play(Sfx.warden.hook, chest, 1, 0.6)
        SoundPlayer.play(Sfx.warden.rattle, chest, 1, 0.7)
        SoundPlayer.play(Sfx.warden.pained, chest, 1, 0.9)
        EnemyFxController.dust(act.spot.Position, 20, 14, 2)
        EnemyFxController.shake(0.9, 0.6)
    end)
    once("close", marks.close, function()
        SoundPlayer.play(Sfx.warden.slam, chest)
        SoundPlayer.play(Sfx.warden.doom, chest)
        SoundPlayer.play(Sfx.warden.fingers, chest, 1, 0.5)
        EnemyFxController.shake(1.6, 1.4)
    end)
    once("lands", marks.lands, function()
        SoundPlayer.play(Sfx.warden.robe, act.spot * HOOD_LIES, 0.4, 1.3)
    end)
    once("light", marks.light, function()
        SoundPlayer.play(Sfx.warden.eyes, act.spot * HOOD_LIES, 0.5, 1.6)
    end)
end

-- What his body does: his swords crossed over him, then nothing left in his hands.
local function bodyAt(t: number): WardenBody.Between
    if t < marks.drag then
        return { from = "Crossed", to = "Open", k = smooth(marks.burst, marks.land + 0.25, t) }
    end
    return { from = "Open", to = "Hover", k = smooth(marks.drag, marks.drag + 0.7, t) }
end

-- Him, `t` seconds in. Returns where he is.
function WardenFall.update(act: Act, t: number): CFrame
    local body = act.body
    local ground = WardenFall.place(act.spot, t)
    local extra: WardenBody.Extra = { reach = {}, turn = {} }

    -- Bent over by the fall, he straightens to say it; sways as his wings go; looks up at
    -- the hand; and leans out to you, begging.
    local bent = hold(marks.burst, marks.land + 0.15, marks.land + 0.8, marks.land + 2.4, t)
    local proud = hold(marks.land + 1.2, marks.land + 2.4, marks.crumble, marks.crumble + 0.6, t)
    local spent = hold(marks.crumble + 0.3, marks.crumbled, marks.hooked, marks.hooked + 0.3, t)
    local up = hold(marks.look + 0.3, marks.look + 1.3, marks.turn, marks.turn + 0.6, t)
    local begs = hold(marks.reach, marks.reach + 1, marks.drag, marks.drag + 0.2, t)
    local pulled = smooth(marks.drag, marks.drag + 0.3, t)
    local sway = 0.035 * math.sin(t * 1.9) * smooth(marks.land, marks.crumbled, t)
    extra.turn.Torso = CFrame.Angles(
        math.rad(-26 * bent + 4 * proud - 15 * spent + 12 * up - 11 * begs + 16 * pulled) + jolt(t),
        0,
        sway + jolt(t + 0.08) * 0.5
    )
    extra.turn.Cowl = CFrame.Angles(
        math.rad(-24 * bent + 6 * proud - 16 * spent + 30 * up + 6 * begs - 14 * pulled) - jolt(t) * 0.7,
        0,
        -sway
    )
    arms(ground, t, extra.reach)

    -- (His wings hang as they go, and his crown of fingers draws in as he begs.)
    local shape = bodyAt(t)
    local droop = smooth(marks.burst, marks.land + 0.6, t)
    WardenBody.wear(body, {
        wings = true,
        hood = true,
        weapon = if t < marks.burst then "Swords" else "None",
        pinch = false,
    })
    WardenBody.pose(body, ground, {
        from = shape.from,
        to = shape.to,
        k = shape.k,
        face = 1 - 0.55 * smooth(marks.reach, marks.reach + 1.4, t),
        wings = { from = "Hover", to = "Half", k = droop },
        hood = if WardenBody.hasStorm(body) then 1 else nil,
    }, t, nil, extra)
    local gone = t >= marks.black
    WardenBody.fade(body, if gone then 1 else 0)
    WardenBody.slash(body, false)

    -- The storm in him: it flares as his swords go, and then it is running out.
    local cracks = smooth(marks.burst - 1, marks.burst, t) * (1 - smooth(marks.burst, marks.burst + 0.3, t))
    local left = 1 - 0.55 * smooth(marks.crumble, marks.crumbled, t) - 0.45 * smooth(marks.drag + 1, marks.close, t)
    WardenBody.glow(body, {
        core = 0.9 * left,
        eyes = left,
        blade = 0,
        heat = cracks,
        storm = left * (0.85 + 0.15 * math.sin(t * 9) * (1 - left)),
    })

    happens(act, ground, t)
    letFall(act, t)
    hoodFalls(act, t)
    soulLeaves(act, t)

    if t > marks.chains and not gone then
        local hooks: { Vector3 } = {}
        for i, hook in WardenStormRig.Hooks do
            hooks[i] = WardenBody.joint(body, hook.joint) * Vector3.new(hook.at[1], hook.at[2], hook.at[3])
        end
        local out = math.clamp((t - marks.chains) / (marks.hooked - marks.chains), 0, 1)
        local far, tight = out * out * (0.4 + 0.6 * out), smooth(marks.hooked, marks.hooked + 0.7, t)
        WardenGreatChains.draw(act.chains, hooks, table.create(#hooks, far), table.create(#hooks, tight), 0)
    elseif gone then
        WardenGreatChains.destroy(act.chains)
    end

    -- The hand: it stirs, and then shuts on him.
    WardenHand.close(
        if gone then 0 else 0.3 * smooth(marks.fingers, marks.drag, t) + 0.7 * smooth(marks.drag - 0.4, marks.close, t)
    )

    local from = act.spot.Rotation + ground.Position;
    (act.key.Parent :: BasePart).Position = (from * CFrame.new(-9, 17, -15)).Position
    act.key.Brightness = if gone then 0 else 1.7
    (act.rift.Parent :: BasePart).Position = body.face
    act.rift.Brightness = if gone then 0 else (0.9 * left + 5 * cracks) * softness()
    local shown = hold(marks.fingers - 0.3, marks.fingers + 1.2, marks.close, marks.black, t)
    act.field.light(if gone then 0 else 0.4 + 0.3 * shown)
    act.field.show(0.62 * shown)

    act.last = t
    return ground
end

return WardenFall
