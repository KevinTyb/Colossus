--!strict

--[[
    What the Warden does as his second phase begins (M4, docs 16-Warden-Fight.md), on
    this screen. He never kneels: with one of his hidden hands he catches your blade
    between two fingers, throws you back, and lowers his palm until you are on your knee.
    He turns his back on you and walks up into the air on steps of black glass; the
    hand's chains come out of the dark one after another and pull, until his back gives
    way and six wings tear out of it, one by one; he turns, his own fingers rip his hood
    open on nothing at all, and then its eyes open; he breaks his scythe, and two
    greatswords grow out of the halves; and he spreads his arms as the fingers of the hand
    show behind him, and then the storm shows everything.

    It is slow on purpose (Kevin, 25 Dec): unnerving first, and grand at the end.

    All of it follows from the scene's time (Config/WardenScenes.change), so whoever
    skips it, or comes in late, sees him just where he is. Your side of it, and the
    cameras, are WardenChangeFilm.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Recordings = require(Config:WaitForChild("Recordings"))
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

local scene = WardenScenes.change
local marks = scene.marks

local MOON = Color3.fromHex("#9A93C4")
local MAGENTA = Color3.fromHex("#E8345F")
local LIGHTNING = Color3.fromHex("#C9CEFF")
local GLASS = Color3.fromHex("#0A0810")

-- Where he stands in the air, from where he stood: up, and away from you. In how many
-- steps he gets there.
local RISE, BACK, STEPS = WardenScenes.places.aloft.up, WardenScenes.places.aloft.back, 6
-- His foot joint is this far over the sole.
local SOLE = 0.8
-- Where the blade is caught if there is no sword to be seen (from his spot; he faces -Z).
local CATCH = Vector3.new(0.3, 7.3, -4.7)
-- Where his two fingers meet, from that hand's own wrist.
local PINCH = Vector3.new(WardenStormRig.Pinch[1], WardenStormRig.Pinch[2], WardenStormRig.Pinch[3])
-- How far along the blade from your hand he holds it.
local CAUGHT_AT = 0.72

-- Where the chain for each of WardenStormRig.Hooks comes from (from his spot: his back is
-- to you by then): his hood's right and left, his back's right and left.
local CHAINS_FROM: { Vector3 } = {
    Vector3.new(-120, 150, 105),
    Vector3.new(125, 160, 100),
    Vector3.new(-165, 75, -30),
    Vector3.new(160, 90, -25),
}
local CHAIN_REACH = 205
-- Each takes hold this long after the one before it.
local HOOK_EVERY = 0.7
-- They break off him as his wings open.
local LET_GO = marks.spread
-- When each feather tears out of him (WardenBody.Feathers, from marks.tear): faster and
-- faster. And how long it takes to come out.
local TEARS = { 0, 1.5, 2.7, 3.6, 4.3, 4.8 }
local TEAR_SECONDS = 0.75
-- How long he takes to turn to you.
local TURNING = 2.6
-- From the moment the scythe breaks to the glass coming out of its halves. It grows in
-- this many surges.
local SWORDS, SURGES = 0.6, 3
-- Nothing at all is heard for this long before the strike.
local SILENCE = 0.7

local WardenChange = {}

-- What the scene asks of the field round it (WardenArenaController).
export type Field = {
    -- Lights the clouds from inside at a point (world).
    kindle: (at: Vector3) -> (),
    -- How much cold light comes down on the field, 0 to 1.
    light: (k: number) -> (),
    -- How much of what stands round it is shown, all at once, 0 to 1.
    show: (k: number) -> (),
    -- How many fingers of the hand show, one after another.
    wake: (fingers: number) -> (),
    -- The strike that shows it.
    strike: () -> (),
}

export type Act = {
    body: WardenBody.Body,
    spot: CFrame,
    folder: Folder,
    field: Field,
    -- Whose raised blade he catches on this screen, if this player is in the scene.
    holds: Model?,
    chains: WardenGreatChains.Chains,
    key: PointLight,
    rift: PointLight,
    -- The low note under it all, your heart, and what climbs to the strike.
    dread: Sound,
    heart: Sound,
    -- What climbs to the strike, and stops dead just before it.
    climbing: { Sound },
    done: { [string]: boolean },
    last: number,
}

local function smooth(from: number, to: number, t: number): number
    local x = math.clamp((t - from) / math.max(to - from, 0.001), 0, 1)
    return x * x * (3 - 2 * x)
end

-- Up to 1 by `to`, held, and back to 0.
local function hold(from: number, to: number, away: number, gone: number, t: number): number
    return smooth(from, to, t) * (1 - smooth(away, gone, t))
end

local function softness(): number
    return if GuiService.ReducedMotionEnabled then 0.35 else 1
end

-- How many steps up he has gone, and how far through the next.
local function stepAt(t: number): (number, number)
    local s = math.clamp((t - marks.climb) / (marks.aloft - marks.climb), 0, 1) * STEPS
    local whole = math.min(math.floor(s), STEPS)
    return whole, s - whole
end

local function rung(i: number): Vector3
    local k = math.clamp(i, 0, STEPS) / STEPS
    return Vector3.new(0, RISE * k, BACK * k)
end

-- Where he is `t` seconds in: the ground under his hips, wherever that is.
function WardenChange.place(spot: CFrame, t: number): CFrame
    local whole, part = stepAt(t)
    -- Up as each foot takes his weight, and forward all the while.
    local up = rung(whole):Lerp(rung(whole + 1), smooth(0.35, 0.95, part)).Y
    local back = rung(whole):Lerp(rung(whole + 1), part).Z
    local bob = 0.5 * math.sin((t - marks.aloft) * 1.3) * smooth(marks.aloft, marks.aloft + 1.5, t)
    local yaw = math.pi * (smooth(marks.turn, marks.climb, t) + smooth(marks.face, marks.face + TURNING, t))
    return spot * CFrame.new(0, up + bob, back) * CFrame.Angles(0, yaw, 0)
end

-- The place along `character`'s blade that he holds it by, and nil with no sword.
local function bladeOf(character: Model): Vector3?
    local sword = character:FindFirstChild("EngineeringGauntlet")
    local blade = if sword ~= nil then sword:FindFirstChild("Blade") else nil
    local hand = character:FindFirstChild("RightHand")
    if blade == nil or hand == nil or not blade:IsA("BasePart") or not hand:IsA("BasePart") then
        return nil
    end
    local size = blade.Size
    local along = if size.X >= size.Y and size.X >= size.Z
        then blade.CFrame.XVector * size.X
        elseif size.Y >= size.Z then blade.CFrame.YVector * size.Y
        else blade.CFrame.ZVector * size.Z
    local a, b = blade.Position + along / 2, blade.Position - along / 2
    local tip = if (a - hand.Position).Magnitude > (b - hand.Position).Magnitude then a else b
    return hand.Position:Lerp(tip, CAUGHT_AT)
end

function WardenChange.new(body: WardenBody.Body, spot: CFrame, parent: Instance, field: Field): Act
    local folder = Instance.new("Folder")
    folder.Name = "WardenChange"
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
        holds = nil,
        chains = WardenGreatChains.build(from, CHAIN_REACH, folder),
        key = WardenIntro.lightAt(spot.Position, MOON, 60, 0, folder),
        rift = WardenIntro.lightAt(spot.Position, LIGHTNING, 60, 0, folder),
        dread = SoundPlayer.loop(Sfx.wardenDread.id, Sfx.wardenDread.pitch, folder),
        heart = SoundPlayer.loop(Sfx.wardenHeart.id, Sfx.wardenHeart.pitch, folder),
        climbing = {},
        done = {},
        last = 0,
    }
end

function WardenChange.destroy(act: Act)
    act.field.light(0)
    act.field.show(0)
    act.field.wake(0)
    WardenHand.close(0)
    act.folder:Destroy()
end

-- A slab of black glass under his foot for as long as he stands on it, with a crack of
-- light through it. Then it falls and is gone.
local function slab(act: Act, at: CFrame, index: number)
    local rng = Random.new(index * 13)
    local turn = CFrame.Angles(0, rng:NextNumber(-0.35, 0.35), 0)
    local pieces: { Part } = {}
    for i, look in
        {
            { size = Vector3.new(3.6, 0.4, 5.2), at = CFrame.new(0.2, 0, 0) },
            { size = Vector3.new(2.4, 0.3, 3.4), at = CFrame.new(-1.7, -0.12, 1) * CFrame.Angles(0, 0.6, 0) },
            { size = Vector3.new(0.14, 0.06, 4.4), at = CFrame.new(0.4, 0.2, 0) * CFrame.Angles(0, 0.35, 0) },
        }
    do
        local part = SkyParts.quiet("WardenStep", look.size * 0.2, at * turn * look.at, act.folder)
        part.Material = if i == 3 then Enum.Material.Neon else Enum.Material.Glass
        part.Color = if i == 3 then MAGENTA else GLASS
        part.Reflectance = if i == 3 then 0 else 0.12
        part.Transparency = 0
        TweenService:Create(part, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { Size = look.size }):Play()
        table.insert(pieces, part)
    end
    SoundPlayer.play(Sfx.warden.plant, at.Position, 0.5, 1.5)
    task.delay(1.1, function()
        for _, part in pieces do
            local down = part.CFrame * CFrame.new(0, -7, 0) * CFrame.Angles(0.5, 0, 0.3)
            local fall = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            TweenService:Create(part, fall, { CFrame = down, Transparency = 1 }):Play()
        end
        task.wait(1)
        for _, part in pieces do
            part:Destroy()
        end
    end)
end

type Reaches = { [string]: WardenBody.Reach }

-- A hand whose fingers point along `way`, its palm towards `palm` (both world).
local function handTo(at: Vector3, way: Vector3, palm: Vector3): CFrame
    local y = -way.Unit
    local z = -(palm - way.Unit * palm:Dot(way.Unit)).Unit
    return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

-- The hand that caught your blade, then flicks you away with it.
local function catching(act: Act, ground: CFrame, t: number, reaches: Reaches)
    local much = 1 - smooth(marks.flick + 0.5, marks.flick + 1.7, t)
    if much <= 0 then
        return
    end
    local held = act.holds
    local blade = if held ~= nil and t < marks.flick then bladeOf(held) else nil
    local at = blade or act.spot * CATCH
    -- Down over it from above, no more than resting there; then out, like brushing off dust.
    local flick = smooth(marks.flick, marks.flick + 0.1, t)
    local wrist = handTo(
        Vector3.zero,
        ground:VectorToWorldSpace(Vector3.new(0, -0.92 + flick * 0.9, -0.39 - flick * 0.7)),
        ground:VectorToWorldSpace(Vector3.new(0, -0.39 + flick * 0.5, 0.92))
    )
    local goal = wrist + (at - wrist * PINCH) + ground:VectorToWorldSpace(Vector3.new(0.6, 1.6, -1.6) * flick)
    reaches.Arm3R = {
        to = goal,
        pole = ground:VectorToWorldSpace(Vector3.new(1, -0.1, 0.35)),
        much = much,
    }
end

-- The palm he lowers, and you with it. It goes down again when you try to get up.
local function pressing(ground: CFrame, t: number, reaches: Reaches)
    local much = hold(marks.flick + 0.45, marks.press - 0.15, marks.turn - 0.9, marks.turn + 0.2, t)
    if much <= 0 then
        return
    end
    local down = smooth(marks.press - 0.08, marks.press + 0.2, t)
    local give = hold(marks.press + 1.6, marks.press + 2.6, marks.press + 2.9, marks.press + 3.12, t)
    local height = 20.5 - 5.5 * down + 0.9 * give - 1.2 * smooth(marks.press + 2.95, marks.press + 3.15, t)
    local shiver = 0.05 * math.sin(t * 23) * down
    reaches.ArmR = {
        to = ground
            * handTo(Vector3.new(2.6, height + shiver, -6.2), Vector3.new(-0.05, -0.12, -1), Vector3.new(0, -1, 0)),
        pole = ground:VectorToWorldSpace(Vector3.new(1, 0.5, 0.2)),
        much = much,
    }
end

-- Up a stair that isn't there: each foot goes to the next slab but one.
local function climbing(act: Act, ground: CFrame, t: number, extra: WardenBody.Extra)
    local much = hold(marks.climb, marks.climb + 0.25, marks.aloft + 0.1, marks.aloft + 0.9, t)
    if much <= 0 then
        return
    end
    local whole, part = stepAt(t)
    for side, name in { [0] = "LegL", [1] = "LegR" } do
        local out = if name == "LegR" then 1 else -1
        -- The slab this foot is on, or on its way to.
        local moving = whole % 2 == side
        local from, to = rung(whole - (if moving then 1 else 0)), rung(whole + (if moving then 1 else 0))
        local swing = if moving then smooth(0, 0.6, part) else 0
        local at = from:Lerp(to, swing) + Vector3.new(0, SOLE + 1.8 * math.sin(swing * math.pi), 0)
        local place = act.spot * CFrame.new(at) * CFrame.Angles(0, math.pi, 0) * CFrame.new(out * 0.95, 0, 0)
        extra.reach[name] = {
            to = place * CFrame.Angles(-0.35 * math.sin(swing * math.pi), 0, 0),
            pole = ground:VectorToWorldSpace(Vector3.new(out * 0.12, 0.1, -1)),
            much = much,
        }
        -- The front of his robe rides over the knee that lifts.
        local lift = 0.55 * math.sin(math.clamp(swing * 0.85 + 0.1, 0, 1) * math.pi) * much
        extra.turn[`RobeF_{if out > 0 then "R" else "L"}_1`] = CFrame.Angles(if moving then lift else 0, 0, 0)
        extra.turn[`RobeF_{if out > 0 then "R" else "L"}_2`] = CFrame.Angles(if moving then -lift * 0.6 else 0, 0, 0)
    end
end

-- How far out feather `i` is, `t` seconds in: it comes out hard, and a little too far.
local function feather(i: number, t: number): number
    local k = math.clamp((t - marks.tear - TEARS[i]) / TEAR_SECONDS, 0, 1)
    local left = k - 1
    return 1 + 2.4 * left * left * left + 1.4 * left * left
end

local function feathersOut(t: number): number
    local count = 0
    for _, at in TEARS do
        if t >= marks.tear + at then
            count += 1
        end
    end
    return count
end

-- How far his swords have grown: in surges, with a held breath between them.
local function grownAt(t: number): number
    local k = math.clamp((t - marks.split - SWORDS) / (marks.grown - marks.split - SWORDS), 0, 1) * SURGES
    local whole = math.min(math.floor(k), SURGES - 1)
    return (whole + smooth(0, 0.55, k - whole)) / SURGES
end

-- How far his hood has been torn open: the fingers dig in, pull, pull again, and it rips.
local function tornAt(t: number): number
    return 0.2 * smooth(marks.hood, marks.hood + 1.1, t)
        + 0.13 * smooth(marks.hood + 1.7, marks.hood + 2.3, t)
        + 0.12 * smooth(marks.hood + 2.9, marks.hood + 3.5, t)
        + 0.55 * smooth(marks.ripped, marks.ripped + 0.3, t)
end

-- What his body does: he stands, is pulled open, and takes the scythe in both hands to
-- break it. Then everything is flung wide.
local function bodyAt(t: number): WardenBody.Between
    local held, apart = marks.split - 1.8, marks.grown + 0.4
    if t < held then
        return { from = "Stand", to = "Open", k = smooth(marks.hooked, marks.spread, t) }
    elseif t < marks.split then
        return { from = "Open", to = "SplitHold", k = smooth(held, marks.split - 0.6, t) }
    elseif t < apart then
        return { from = "SplitHold", to = "SplitApart", k = smooth(marks.split, marks.split + 0.4, t) }
    elseif t < marks.dive then
        return { from = "SplitApart", to = "Behold", k = smooth(apart, marks.wake + 2.6, t) }
    end
    return { from = "Behold", to = "Hover", k = smooth(marks.dive, scene.seconds + 0.6, t) }
end

-- And his wings: torn out half open, one by one, then all of them spread; drawn back, and
-- flung out as the arena is shown. They are never quite still.
local function wingsAt(t: number): WardenBody.Between
    local beat = 0.09 + 0.09 * math.sin(t * 2.2)
    if t < marks.spread then
        return { from = "Folded", to = "Half", k = 1 }
    elseif t < marks.spread + 1 then
        return { from = "Half", to = "Hover", k = smooth(marks.spread, marks.spread + 0.45, t) }
    elseif t < marks.reveal - 0.12 then
        local still = smooth(marks.spread + 1, marks.spread + 3, t)
        return {
            from = "Hover",
            to = "Gust",
            k = beat * still + 0.7 * smooth(marks.reveal - 2.6, marks.reveal - 0.3, t),
        }
    elseif t < marks.dive then
        return { from = "Gust", to = "Behold", k = smooth(marks.reveal - 0.3, marks.reveal + 0.35, t) }
    end
    return { from = "Behold", to = "Hover", k = smooth(marks.dive, scene.seconds + 0.6, t) }
end

local function wearAt(t: number): WardenBody.Wear
    local growing = t < marks.grown
    return {
        wings = t >= marks.tear,
        feathers = if t < marks.spread then feathersOut(t) else nil,
        hood = t >= marks.hood - 0.05,
        weapon = if t < marks.split then "Scythe" elseif t < marks.split + SWORDS then "Halves" else "Swords",
        pinch = t < marks.flick + 1.2,
        grown = if growing then grownAt(t) else nil,
    }
end

-- How far he is pulled about by each chain taking hold, then by each feather: jolts that
-- die away (radians).
local function jolt(t: number): number
    local total = 0
    local function blow(at: number, much: number)
        local since = t - at
        if since > 0 then
            total += much * math.exp(-3.2 * since) * math.sin(since * 13)
        end
    end
    for i in CHAINS_FROM do
        blow(marks.hooked + (i - 1) * HOOK_EVERY, 0.06)
    end
    for i, at in TEARS do
        blow(marks.tear + at, 0.08 + 0.012 * i)
    end
    blow(marks.spread, 0.14)
    blow(marks.ripped, 0.1)
    blow(marks.split, 0.08)
    return total
end

-- How hard he is shaking, 0 to 1: more and more until his wings open, again as his hood
-- goes, and as he strains at the scythe.
local function strain(t: number): number
    return math.max(
        hold(marks.hooked + 1.5, marks.tear, marks.spread, marks.spread + 0.4, t),
        0.8 * hold(marks.hood + 0.8, marks.ripped, marks.ripped, marks.ripped + 0.5, t),
        0.7 * hold(marks.split - 1.4, marks.split - 0.1, marks.split, marks.split + 0.3, t)
    )
end

-- How much of the field's wind is heard `t` seconds in, 0 to 1: it dies as he stops your
-- blade, creeps back while he is pulled apart, holds its breath for his face, and stops
-- dead just before the strike.
function WardenChange.wind(t: number): number
    local lost = 1 - 0.95 * smooth(0, 1.2, t)
    local back = 0.2 * smooth(marks.chains, marks.hooked, t) + 0.3 * smooth(marks.tear, marks.spread, t)
    local open = 0.45 * smooth(marks.spread, marks.spread + 0.5, t)
    local held = 0.75 * hold(marks.face, marks.hood, marks.split, marks.wake, t)
    local out = hold(marks.reveal - 1, marks.reveal - 0.6, marks.reveal, marks.reveal + 0.1, t)
    return math.clamp((lost + back + open - held) * (1 - out), 0, 1)
end

-- How loud the low note under it all is: from nothing, up to the wings, and again to the
-- strike.
local function dread(t: number): number
    return math.max(
        0.55 * smooth(marks.turn, marks.chains, t) * (1 - smooth(marks.chains, marks.spread, t))
            + hold(marks.chains, marks.spread - 0.3, marks.spread - 0.2, marks.spread, t),
        0.6 * hold(marks.face + 1, marks.hood + 1, marks.ripped, marks.ripped + 0.4, t),
        hold(marks.eyes, marks.reveal - 1.2, marks.reveal - 0.9, marks.reveal - 0.7, t)
    )
end

-- Your heart, from when you are pushed down until his eyes open: how loud, and how fast.
-- It quickens until his wings are out, and is slow again in front of his face.
local function heartbeat(t: number): (number, number)
    local first = hold(marks.press + 0.6, marks.turn, marks.spread - 0.3, marks.spread, t)
    local second = hold(marks.face + 1, marks.hood, marks.eyes - 0.8, marks.eyes - 0.3, t)
    return math.max(first * (0.7 + 0.3 * smooth(marks.chains, marks.spread, t)), 0.8 * second),
        if t < marks.spread then 1 + 0.7 * smooth(marks.chains, marks.spread, t) else 0.85
end

local function loudness(loop: Sfx.Loop): number
    return loop.volume * Recordings.gain(Sfx.numberOf(loop.id))
end

local function sounds(act: Act, ground: CFrame, t: number)
    local function once(name: string, at: number, fn: () -> ())
        if t >= at and not act.done[name] then
            act.done[name] = true
            -- What was over before this screen came to it stays over.
            if t - at < 0.5 then
                fn()
            end
        end
    end
    local chest = ground.Position + Vector3.new(0, 14, 0)

    act.dread.Volume = loudness(Sfx.wardenDread) * dread(t)
    local loud, fast = heartbeat(t)
    act.heart.Volume = loudness(Sfx.wardenHeart) * loud
    act.heart.PlaybackSpeed = Sfx.wardenHeart.pitch * fast
    -- From its slowest, both times.
    once("heart", marks.press, function()
        act.heart.TimePosition = 0
    end)
    once("heartAgain", marks.spread + 0.5, function()
        act.heart.TimePosition = 0
    end)

    once("flick", marks.flick, function()
        SoundPlayer.play(Sfx.warden.thrust, chest)
        SoundPlayer.play(Sfx.warden.finger, chest, 0.7, 1.3)
    end)
    once("palm", marks.press - 0.9, function()
        SoundPlayer.play(Sfx.warden.robe, chest, 0.7, 0.8)
    end)
    once("turn", marks.turn, function()
        SoundPlayer.play(Sfx.warden.robe, chest)
    end)
    for i = 1, STEPS do
        local each = (marks.aloft - marks.climb) / STEPS
        once(`step{i}`, marks.climb + (i - 1 + 0.55) * each, function()
            local out = if (i - 1) % 2 == 0 then -1 else 1
            slab(act, act.spot * CFrame.new(rung(i)) * CFrame.new(-out * 0.95, -0.2, 0), i)
        end)
    end
    once("whisper", marks.aloft, function()
        SoundPlayer.play(Sfx.warden.whisper, chest)
    end)

    -- The chains: heard coming, and each of them taking hold.
    once("chains", marks.chains, function()
        SoundPlayer.play(Sfx.warden.rattle, chest, 1, 0.6)
    end)
    for i in CHAINS_FROM do
        once(`hook{i}`, marks.hooked + (i - 1) * HOOK_EVERY, function()
            SoundPlayer.play(Sfx.warden.burst, chest, 1, 0.7 + 0.05 * i)
            SoundPlayer.play(Sfx.warden.impact, chest, 0.6, 0.9 + 0.06 * i)
            EnemyFxController.shake(0.35 + 0.08 * i, 0.4)
        end)
    end
    once("strain", marks.hooked + 3, function()
        SoundPlayer.play(Sfx.warden.strain, chest)
        SoundPlayer.play(Sfx.warden.fingers, chest, 0.5, 0.6)
    end)

    -- His wings: bone, cloth and a hard note under each one, and then all of them.
    for i, at in TEARS do
        once(`feather{i}`, marks.tear + at, function()
            SoundPlayer.play(Sfx.warden.rip, chest, 0.8 + 0.05 * i, 0.85 + 0.05 * i)
            SoundPlayer.play(Sfx.warden.fingers, chest, 0.9, 0.55 + 0.05 * i)
            SoundPlayer.play(Sfx.warden.impact, chest, 0.5 + 0.08 * i, 0.7)
            EnemyFxController.shake(0.5 + 0.08 * i, 0.5)
        end)
    end
    once("strainMore", marks.tear + 2.2, function()
        SoundPlayer.play(Sfx.warden.strain, chest, 1, 1.2)
    end)
    once("spread", marks.spread, function()
        SoundPlayer.play(Sfx.warden.doom, chest)
        SoundPlayer.play(Sfx.warden.wings, chest)
        SoundPlayer.play(Sfx.warden.gust, chest)
        SoundPlayer.play(Sfx.warden.thunder, chest)
        SoundPlayer.play(Sfx.warden.burst, chest, 1, 0.8)
        EnemyFxController.shake(1.3, 1.2)
        act.field.kindle(ground.Position + Vector3.new(0, 420, 0))
    end)
    once("slack", marks.spread + 0.6, function()
        SoundPlayer.play(Sfx.warden.rattle, chest, 0.9, 0.8)
    end)

    -- His face.
    once("face", marks.face, function()
        SoundPlayer.play(Sfx.warden.robe, chest, 1, 0.6)
    end)
    -- His head still hanging, he laughs, very low.
    once("laugh", marks.spread + 1.6, function()
        SoundPlayer.play(Sfx.warden.laugh, chest)
    end)
    once("breath", marks.hood - 0.6, function()
        SoundPlayer.play(Sfx.warden.breath, chest, 1, 0.8)
    end)
    for i, since in { 0, 1.7, 2.9 } do
        once(`dig{i}`, marks.hood + since, function()
            SoundPlayer.play(Sfx.warden.finger, chest, 0.7 + 0.1 * i, 0.9 - 0.08 * i)
        end)
    end
    once("ripped", marks.ripped, function()
        SoundPlayer.play(Sfx.warden.rip, chest, 1, 0.9)
        SoundPlayer.play(Sfx.warden.fingers, chest)
        EnemyFxController.shake(0.5, 0.4)
    end)
    once("nothing", marks.ripped + 0.3, function()
        SoundPlayer.play(Sfx.warden.whisper, chest, 1.2, 0.85)
    end)
    once("eyes", marks.eyes, function()
        SoundPlayer.play(Sfx.warden.eyes, chest)
        SoundPlayer.play(Sfx.warden.arc, chest)
        EnemyFxController.shake(0.4, 0.5)
    end)

    -- The scythe, and what grows out of it.
    once("bend", marks.split - 1.2, function()
        SoundPlayer.play(Sfx.warden.strain, chest, 0.9, 1.5)
    end)
    once("split", marks.split, function()
        SoundPlayer.play(Sfx.warden.shatter, chest)
        SoundPlayer.play(Sfx.warden.edge, chest, 1, 0.7)
        EnemyFxController.shake(0.7, 0.5)
    end)
    for i = 1, SURGES do
        once(`surge{i}`, marks.split + SWORDS + (i - 1) / SURGES * (marks.grown - marks.split - SWORDS), function()
            SoundPlayer.play(Sfx.warden.arc, chest, 0.8, 0.85 + 0.1 * i)
            SoundPlayer.play(Sfx.warden.grow, chest, 0.8 + 0.1 * i, 0.9 + 0.1 * i)
            EnemyFxController.shake(0.35 + 0.1 * i, 0.4)
        end)
    end

    -- Behold: everything climbs, stops dead, and then it is there.
    local function climb(s: Sfx.Sound, share: number, pitch: number?)
        local sound = SoundPlayer.play(s, chest, share, pitch)
        if sound ~= nil then
            table.insert(act.climbing, sound)
        end
    end
    local riser = Sfx.wardenRiser
    once("rise", marks.reveal - SILENCE - riser.seconds, function()
        climb(riser.sound, 1)
    end)
    once("silence", marks.reveal - SILENCE, function()
        for _, sound in act.climbing do
            TweenService:Create(sound, TweenInfo.new(0.1), { Volume = 0 }):Play()
        end
    end)
    once("quake", marks.wake, function()
        climb(Sfx.warden.quake, 0.8)
    end)
    for i = 1, WardenHand.Fingers do
        local each = (marks.reveal - 0.8 - marks.wake) / WardenHand.Fingers
        once(`wake{i}`, marks.wake + (i - 1) * each, function()
            climb(Sfx.warden.towers, 0.5 + 0.06 * i, 1.15 - 0.05 * i)
        end)
    end
    once("reveal", marks.reveal, function()
        SoundPlayer.play(Sfx.warden.doom, chest, 1.3, 0.9)
        SoundPlayer.play(Sfx.warden.thunder, chest, 1.2)
        SoundPlayer.play(Sfx.warden.slamRocks, chest)
        SoundPlayer.play(Sfx.warden.wings, chest)
        act.field.strike()
        EnemyFxController.shake(1.6, 1.8)
    end)
    once("stirs", marks.reveal + 1, function()
        SoundPlayer.play(Sfx.warden.quake, chest, 1.2)
    end)
    once("dive", marks.dive, function()
        SoundPlayer.play(Sfx.warden.gust, chest)
    end)
end

-- Him, `t` seconds in. Returns where he is.
function WardenChange.update(act: Act, t: number): CFrame
    local body = act.body
    local ground = WardenChange.place(act.spot, t)
    local extra: WardenBody.Extra = { reach = {}, turn = {} }

    -- He leans down to look at you, straightens as he throws you off, and is pulled open:
    -- his chest forward, his head back, then hanging. He lifts it once he has turned.
    local lean = 1 - smooth(marks.flick, marks.flick + 0.8, t)
    local over = hold(marks.press, marks.press + 1, marks.turn - 0.5, marks.turn + 0.3, t)
    local open = smooth(marks.hooked, marks.spread, t)
    local pulled = hold(marks.hooked + 0.5, marks.tear, marks.spread, marks.spread + 0.5, t)
    local spent = hold(marks.spread + 0.4, marks.spread + 1.6, marks.face + 1.6, marks.hood, t)
    local proud = hold(marks.wake + 0.5, marks.reveal, marks.dive, scene.seconds, t)
    local shaking = strain(t)
    local shiver = shaking * 0.014 * (math.sin(t * 41) + math.sin(t * 57 + 1))
    extra.turn.Torso = CFrame.Angles(
        math.rad(-13 * lean - 5 * over + 11 * pulled - 9 * spent + 5 * proud) + jolt(t) + shiver,
        0,
        jolt(t + 0.07) * 0.5 + shiver * 0.7
    )
    extra.turn.Cowl = CFrame.Angles(
        math.rad(-22 * lean - 24 * over + 20 * pulled - 26 * spent + 8 * proud) - jolt(t) * 0.8,
        shiver * 1.6,
        -shiver
    )

    catching(act, ground, t, extra.reach)
    pressing(ground, t, extra.reach)
    climbing(act, ground, t, extra)

    -- The fingers over his face: one stirs as he looks at you, they twitch as he is pulled
    -- apart, and then they all go to work.
    local torn = tornAt(t)
    local twitch = 0.07 * shaking * math.max(0, math.sin(t * 5.3) * math.sin(t * 2.1))
    local shape = bodyAt(t)
    local each: { [string]: number }? = nil
    if t >= marks.tear and t < marks.spread then
        local out: { [string]: number } = {}
        for i, name in WardenBody.Feathers do
            out[name] = feather(i, t)
        end
        each = out
    end
    WardenBody.wear(body, wearAt(t))
    WardenBody.pose(body, ground, {
        from = shape.from,
        to = shape.to,
        k = shape.k,
        face = if WardenBody.hasStorm(body) then 0.1 * lean + twitch else math.max(0.1 * lean + twitch, torn),
        wings = wingsAt(t),
        wingEach = each,
        hood = if WardenBody.hasStorm(body) and t >= marks.hood then torn else nil,
    }, t, nil, extra)
    WardenBody.fade(body, 0)
    WardenBody.slash(body, false)
    -- The storm in him runs through each feather as it comes, dies down, and comes back with
    -- his eyes.
    local feathers = 0
    for _, at in TEARS do
        local since = t - marks.tear - at
        if since > 0 then
            feathers = math.max(feathers, math.min(since / 0.08, 1) * math.exp(-1.7 * since))
        end
    end
    local eyes = smooth(marks.eyes, marks.eyes + 0.25, t)
    local storm = math.max(
        feathers,
        0.3 * smooth(marks.tear, marks.tear + 0.6, t),
        smooth(marks.spread, marks.spread + 0.4, t)
            * (1 - 0.6 * hold(marks.face, marks.hood, marks.eyes, marks.eyes + 0.2, t))
    )
    WardenBody.glow(body, {
        core = 0.7 + 0.3 * open + 0.3 * shaking * math.sin(t * 8.4),
        -- (It is black in there until they open.)
        eyes = if t < marks.hood then 0.5 * (1 - smooth(marks.spread, marks.face, t)) else eyes,
        blade = open * (0.8 + 0.2 * math.sin(t * 2.1)),
        storm = storm * (0.9 + 0.1 * math.sin(t * 2.7)),
    })

    -- The chains have him until his wings are out; then they break, and fall.
    if t > marks.chains and t < LET_GO + 2.2 then
        local hooks: { Vector3 }, outs: { number }, tights: { number } = {}, {}, {}
        for i, hook in WardenStormRig.Hooks do
            local at = marks.hooked + (i - 1) * HOOK_EVERY
            local out = math.clamp((t - at + marks.hooked - marks.chains) / (marks.hooked - marks.chains), 0, 1)
            hooks[i] = WardenBody.joint(body, hook.joint) * Vector3.new(hook.at[1], hook.at[2], hook.at[3])
            outs[i] = out * out * (0.4 + 0.6 * out)
            -- Slack for a moment, then slowly drawn in.
            tights[i] = 0.55 * smooth(at, at + 0.5, t) + 0.45 * smooth(at + 1, marks.tear, t)
        end
        WardenGreatChains.draw(act.chains, hooks, outs, tights, math.max(0, t - LET_GO))
    elseif t >= LET_GO + 2.2 then
        WardenGreatChains.destroy(act.chains)
    end

    -- Light: a cold one that stays between him and you, one burst as he tears open, and
    -- the field's own.
    local from = act.spot.Rotation + ground.Position;
    (act.key.Parent :: BasePart).Position = (from * CFrame.new(-9, 17, -15)).Position
    act.key.Brightness = 1.5 + 0.7 * open
    local function flare(at: number, much: number): number
        local since = t - at
        return if since > 0 then much * math.min(since / 0.15, 1) * math.exp(-1.7 * math.max(since - 0.15, 0)) else 0
    end
    local burst = flare(marks.spread, 1) + flare(marks.eyes, 0.6)
    for i, at in TEARS do
        burst += flare(marks.tear + at, 0.3 + 0.06 * i)
    end
    for i = 1, SURGES do
        burst += flare(marks.split + SWORDS + (i - 1) / SURGES * (marks.grown - marks.split - SWORDS), 0.45)
    end
    local chest = WardenBody.joint(body, "Torso") * Vector3.new(0, 4, 2.6);
    (act.rift.Parent :: BasePart).Position = chest
    act.rift.Brightness = (7 * math.min(burst, 1.1) + 1.2 * smooth(marks.tear, marks.spread, t)) * softness()
    -- It darkens round him while he is pulled apart, and goes out just before the strike.
    local gloom = 0.5 * hold(marks.aloft, marks.chains, marks.spread - 0.2, marks.spread + 0.4, t)
    local out = hold(marks.reveal - 0.7, marks.reveal - 0.3, marks.reveal, marks.reveal + 0.2, t)
    local lit = (0.34 + 0.3 * smooth(marks.climb, marks.aloft, t)) * (1 - gloom) * (1 - out)
    act.field.light(lit * (1 - smooth(marks.dive, scene.seconds, t)))
    local waking = (t - marks.wake) / (marks.reveal - 0.8 - marks.wake)
    act.field.wake(
        WardenHand.Fingers * math.clamp(waking, 0, 1) * (1 - out) * (1 - smooth(marks.reveal, marks.reveal + 0.1, t))
    )
    act.field.show(hold(marks.reveal, marks.reveal + 0.3, marks.dive, scene.seconds, t))
    -- And the hand stirs, as if it had heard him.
    WardenHand.close(0.2 * hold(marks.reveal + 0.8, marks.reveal + 3.4, marks.dive, scene.seconds - 0.2, t))

    sounds(act, ground, t)
    act.last = t
    return ground
end

return WardenChange
