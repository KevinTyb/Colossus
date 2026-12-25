--!strict

--[[
    What the Warden does as his second phase begins (M4, docs 16-Warden-Fight.md), on
    this screen. He never kneels: with one of his hidden hands he catches your blade
    between two fingers, throws you back, and lowers his palm until you are on your knee.
    He turns his back on you and walks up into the air on steps of black glass; the
    hand's chains come out of the dark and pull his back open into wings; he turns, his
    own fingers tear his hood apart, he breaks his scythe into two greatswords, and he
    spreads his arms as the storm shows everything.

    All of it follows from the scene's time (Config/WardenScenes.change), so whoever
    skips it, or comes in late, sees him just where he is. Your side of it, and the
    cameras, are WardenChangeFilm.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sfx = require(Config:WaitForChild("Sfx"))
local WardenScenes = require(Config:WaitForChild("WardenScenes"))
local WardenStormRig = require(Config:WaitForChild("WardenStormRig"))

local EnemyFxController = require(script.Parent.EnemyFxController)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenBody = require(script.Parent.WardenBody)
local WardenGreatChains = require(script.Parent.WardenGreatChains)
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
-- When they break off him: once his wings are out.
local LET_GO = marks.face - 0.1
-- From the moment the scythe breaks to the swords growing out of its halves, and grown.
local SWORDS, GROWN = 0.42, 0.8

local WardenChange = {}

-- What the scene asks of the field round it (WardenArenaController).
export type Field = {
    -- Lights the clouds from inside at a point (world).
    kindle: (at: Vector3) -> (),
    -- How much cold light comes down on the field, 0 to 1.
    light: (k: number) -> (),
    -- How much of what stands round it is shown, all at once, 0 to 1.
    show: (k: number) -> (),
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
    local yaw = math.pi * (smooth(marks.turn, marks.climb, t) + smooth(marks.face, marks.face + 1.5, t))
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
        done = {},
        last = 0,
    }
end

function WardenChange.destroy(act: Act)
    act.field.light(0)
    act.field.show(0)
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

-- What his body does: he stands, opens, and takes the scythe in both hands to break it.
-- Then everything is flung wide.
local function bodyAt(t: number): WardenBody.Between
    if t < marks.split - 0.8 then
        return { from = "Stand", to = "Open", k = smooth(marks.hooked, marks.tear + 0.9, t) }
    elseif t < marks.split then
        return { from = "Open", to = "SplitHold", k = smooth(marks.split - 0.8, marks.split - 0.1, t) }
    elseif t < marks.split + 0.9 then
        return { from = "SplitHold", to = "SplitApart", k = smooth(marks.split, marks.split + 0.3, t) }
    elseif t < marks.dive then
        return { from = "SplitApart", to = "Behold", k = smooth(marks.split + 0.9, marks.split + 3.2, t) }
    end
    return { from = "Behold", to = "Hover", k = smooth(marks.dive, scene.seconds + 0.6, t) }
end

-- And his wings: torn out half open, then spread; drawn back, and flung out as the arena
-- is shown. They are never quite still.
local function wingsAt(t: number): WardenBody.Between
    local beat = 0.09 + 0.09 * math.sin(t * 2.2)
    if t < marks.tear + 0.55 then
        return { from = "Folded", to = "Half", k = smooth(marks.tear, marks.tear + 0.5, t) }
    elseif t < marks.face + 0.4 then
        return { from = "Half", to = "Hover", k = smooth(marks.tear + 0.55, marks.face + 0.3, t) }
    elseif t < marks.reveal - 0.12 then
        local still = smooth(marks.face + 0.4, marks.face + 1.6, t)
        return {
            from = "Hover",
            to = "Gust",
            k = beat * still + 0.7 * smooth(marks.reveal - 1.9, marks.reveal - 0.3, t),
        }
    elseif t < marks.dive then
        return { from = "Gust", to = "Behold", k = smooth(marks.reveal - 0.3, marks.reveal + 0.35, t) }
    end
    return { from = "Behold", to = "Hover", k = smooth(marks.dive, scene.seconds + 0.6, t) }
end

local function wearAt(t: number): WardenBody.Wear
    local grown = smooth(marks.split + SWORDS, marks.split + GROWN, t)
    return {
        wings = t >= marks.tear,
        hood = t >= marks.hood - 0.05,
        weapon = if t < marks.split then "Scythe" elseif t < marks.split + SWORDS then "Halves" else "Swords",
        pinch = t < marks.flick + 1.2,
        grown = if t < marks.split + GROWN then grown else nil,
    }
end

-- How far he is pulled about by the chains taking hold, then tearing: two jolts that die
-- away (radians).
local function jolt(t: number): number
    local total = 0
    for _, blow in { { marks.hooked, 0.09 }, { marks.tear, 0.16 } } do
        local since = t - blow[1]
        if since > 0 then
            total += blow[2] * math.exp(-3.2 * since) * math.sin(since * 13)
        end
    end
    return total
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
    once("chains", marks.chains, function()
        SoundPlayer.play(Sfx.warden.hook, chest, 1, 0.6)
        SoundPlayer.play(Sfx.warden.rattle, chest, 1, 0.6)
    end)
    once("hooked", marks.hooked, function()
        SoundPlayer.play(Sfx.warden.burst, chest, 1, 0.7)
        SoundPlayer.play(Sfx.warden.slamStone, chest, 0.6)
        EnemyFxController.shake(0.6, 0.5)
    end)
    once("tear", marks.tear, function()
        SoundPlayer.play(Sfx.warden.fingers, chest, 1, 0.6)
        SoundPlayer.play(Sfx.warden.thunder, chest)
        SoundPlayer.play(Sfx.warden.slam, chest)
        EnemyFxController.shake(1.2, 1.2)
        act.field.kindle(ground.Position + Vector3.new(0, 420, 0))
    end)
    once("snap", LET_GO, function()
        SoundPlayer.play(Sfx.warden.burst, chest, 1, 0.8)
        EnemyFxController.shake(0.5, 0.4)
    end)
    once("face", marks.face, function()
        SoundPlayer.play(Sfx.warden.robe, chest, 1, 0.7)
    end)
    once("hood", marks.hood, function()
        SoundPlayer.play(Sfx.warden.fingers, chest)
        SoundPlayer.play(Sfx.warden.eyes, chest)
    end)
    once("split", marks.split, function()
        SoundPlayer.play(Sfx.warden.hook, chest, 1, 0.8)
        SoundPlayer.play(Sfx.warden.cleave, chest)
        EnemyFxController.shake(0.7, 0.5)
    end)
    once("swords", marks.split + SWORDS, function()
        SoundPlayer.play(Sfx.warden.slamStone, chest, 0.8, 1.4)
        SoundPlayer.play(Sfx.warden.thunder, chest, 0.6, 1.2)
        EnemyFxController.shake(0.8, 0.6)
    end)
    once("reveal", marks.reveal, function()
        SoundPlayer.play(Sfx.warden.slam, chest)
        act.field.strike()
        EnemyFxController.shake(1.6, 1.8)
    end)
end

-- Him, `t` seconds in. Returns where he is.
function WardenChange.update(act: Act, t: number): CFrame
    local body = act.body
    local ground = WardenChange.place(act.spot, t)
    local extra: WardenBody.Extra = { reach = {}, turn = {} }

    -- He leans down to look at you, straightens as he throws you off, and is pulled open.
    local lean = 1 - smooth(marks.flick, marks.flick + 0.8, t)
    local over = hold(marks.press, marks.press + 1, marks.turn - 0.5, marks.turn + 0.3, t)
    local open = smooth(marks.hooked, marks.tear + 0.9, t)
    local proud = hold(marks.reveal - 1.6, marks.reveal, marks.dive, scene.seconds, t)
    extra.turn.Torso = CFrame.Angles(math.rad(-13 * lean - 5 * over + 5 * proud) + jolt(t), 0, jolt(t + 0.07) * 0.5)
    extra.turn.Cowl = CFrame.Angles(math.rad(-22 * lean - 24 * over + 8 * proud) - jolt(t) * 0.8, 0, 0)

    catching(act, ground, t, extra.reach)
    pressing(ground, t, extra.reach)
    climbing(act, ground, t, extra)

    -- The fingers over his face: one stirs as he looks at you, then they all go to work.
    local torn = smooth(marks.hood, marks.hood + 1.4, t)
    local shape = bodyAt(t)
    WardenBody.wear(body, wearAt(t))
    WardenBody.pose(body, ground, {
        from = shape.from,
        to = shape.to,
        k = shape.k,
        face = if WardenBody.hasStorm(body) then 0.1 * lean else math.max(0.1 * lean, torn),
        wings = wingsAt(t),
        hood = if WardenBody.hasStorm(body) and t >= marks.hood then torn else nil,
    }, t, nil, extra)
    WardenBody.fade(body, 0)
    WardenBody.slash(body, false)
    WardenBody.glow(body, {
        core = 0.7 + 0.3 * open,
        eyes = 0.5 + 0.5 * smooth(marks.hood, marks.hood + 0.8, t),
        blade = open * (0.8 + 0.2 * math.sin(t * 2.1)),
        storm = smooth(marks.tear, marks.tear + 0.6, t) * (0.9 + 0.1 * math.sin(t * 2.7)),
    })

    -- The chains have him until his wings are out; then they break, and fall.
    if t > marks.chains and t < LET_GO + 2.2 then
        local hooks: { Vector3 } = {}
        for i, hook in WardenStormRig.Hooks do
            hooks[i] = WardenBody.joint(body, hook.joint) * Vector3.new(hook.at[1], hook.at[2], hook.at[3])
        end
        local out = math.clamp((t - marks.chains) / (marks.hooked - marks.chains), 0, 1)
        WardenGreatChains.draw(
            act.chains,
            hooks,
            out * out * (0.4 + 0.6 * out),
            smooth(marks.hooked, marks.tear, t),
            math.max(0, t - LET_GO)
        )
    elseif t >= LET_GO + 2.2 then
        WardenGreatChains.destroy(act.chains)
    end

    -- Light: a cold one that stays between him and you, one burst as he tears open, and
    -- the field's own.
    local from = act.spot.Rotation + ground.Position;
    (act.key.Parent :: BasePart).Position = (from * CFrame.new(-9, 17, -15)).Position
    act.key.Brightness = 1.5 + 0.7 * open
    local since = t - marks.tear
    local burst = if since > 0 then math.min(since / 0.15, 1) * math.exp(-1.6 * math.max(since - 0.15, 0)) else 0
    local forged = t - marks.split - SWORDS
    burst += if forged > 0 then 0.7 * math.min(forged / 0.15, 1) * math.exp(-1.8 * math.max(forged - 0.15, 0)) else 0
    local chest = WardenBody.joint(body, "Torso") * Vector3.new(0, 4, 2.6);
    (act.rift.Parent :: BasePart).Position = chest
    act.rift.Brightness = (7 * burst + 1.2 * smooth(marks.tear, marks.tear + 1, t)) * softness()
    act.field.light((0.34 + 0.3 * smooth(marks.climb, marks.aloft, t)) * (1 - smooth(marks.dive, scene.seconds, t)))
    act.field.show(hold(marks.reveal, marks.reveal + 0.3, marks.dive, scene.seconds, t))

    sounds(act, ground, t)
    act.last = t
    return ground
end

return WardenChange
