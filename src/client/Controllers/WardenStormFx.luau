--!strict

--[[
    What the Warden's phase 2 attacks do to the field on this screen (M4, docs
    16-Warden-Fight.md): the warnings on the stone, the bolts, the waves, the blades of
    wind. WardenFx passes on what the server says; what his weight does to you is in
    BossController.

    Whatever travels is worked out from when it began (Config/WardenStorm.front), as on
    the server, so it hits you where you see it. Bolts light the stone round them, never
    the whole screen, and less of it for a player who asks for reduced motion.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local WardenStorm = require(Shared:WaitForChild("Config"):WaitForChild("WardenStorm"))

local EnemyFxController = require(script.Parent.EnemyFxController)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)
local WardenIntro = require(script.Parent.WardenIntro)

local MAGENTA = Color3.fromHex("#E8345F")
local LIGHTNING = Color3.fromHex("#D9D4FF")
local STONE = Color3.fromHex("#2A2433")
local WIND = Color3.fromHex("#CFC8E2")
local CLOTH = Color3.fromHex("#0E0B14")

local SHAKE_RANGE = 130
-- How high a bolt starts, and how many bends it has: closer together lower down, where
-- you see it.
local BOLT_HEIGHT, BOLT_BENDS = 130, 9
local BOLT_FADE = 0.32
-- A wave: this many slabs of stone round its front, how high they are thrown up, and how
-- long it takes to get up to that.
local WAVE_SLABS, WAVE_HEIGHT, WAVE_RISE = 26, 5.2, 0.12
local BLADE_HEIGHT = 10
-- How far back a blade of wind's ends are swept (radians).
local SWEEP = 0.35
-- What he lands on stays split open this long, then heals.
local SCAR_SECONDS = 6

local WardenStormFx = {}

export type Field = { folder: Instance, root: BasePart, ground: number }

type Mark = { spokes: { Part }, holder: Part, light: PointLight, follows: BasePart?, stops: number, at: Vector3 }

-- The falling star's mark that is on the stone now.
local falling: Mark? = nil

local function softness(): number
    return if GuiService.ReducedMotionEnabled then 0.35 else 1
end

local function near(position: Vector3, range: number): number
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root == nil or not root:IsA("BasePart") then
        return 0
    end
    return math.clamp(1 - (root.Position - position).Magnitude / range, 0, 1)
end

local function piece(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, folder: Instance)
    local part = SkyParts.quiet(name, size, at, folder)
    part.Color = color
    part.Material = material
    part.Transparency = 0
    return part
end

local function fadeOut(part: BasePart, seconds: number)
    TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
    task.delay(seconds + 0.05, function()
        part:Destroy()
    end)
end

-- Runs `fn` with the seconds since now, every frame until it says it is done or the field
-- is gone.
local function every(folder: Instance, fn: (t: number) -> boolean, done: () -> ())
    local started = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.Heartbeat:Connect(function()
        if folder.Parent == nil or fn(os.clock() - started) then
            connection:Disconnect()
            done()
        end
    end)
end

-- The bolts --------------------------------------------------------------------------

-- Cracks of light opening in the stone where something is about to land: bent, uneven
-- and as long as it reaches.
local function spokes(at: Vector3, radius: number, folder: Instance): { Part }
    local rng = Random.new()
    local made: { Part } = {}
    local count = math.clamp(math.round(radius * 0.9), 5, 10)
    local turn = rng:NextNumber(0, math.pi)
    for i = 1, count do
        local angle = turn + (i / count) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
        local reach = radius * rng:NextNumber(0.82, 1)
        local bend = rng:NextNumber(-0.5, 0.5)
        local from = Vector3.zero
        for j = 1, 2 do
            local way = Vector3.new(math.sin(angle + bend * (j - 1)), 0, math.cos(angle + bend * (j - 1)))
            local to = from + way * reach * (if j == 1 then 0.55 else 0.45)
            local size = Vector3.new(if j == 1 then 0.55 else 0.32, 0.08, (to - from).Magnitude + 0.3)
            local frame = CFrame.lookAt(at + (from + to) / 2, at + to) + Vector3.new(0, 0.07, 0)
            local crack = piece("WardenMark", size, frame, MAGENTA, Enum.Material.Neon, folder)
            table.insert(made, crack)
            from = to
        end
    end
    return made
end

-- Lit from the middle out, brighter and whiter until it lands.
local function kindle(parts: { Part }, seconds: number)
    for i, part in parts do
        part.Transparency = 1
        local first = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, (i % 2) * 0.06)
        TweenService:Create(part, first, { Transparency = 0.15 }):Play()
        local rest = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        TweenService:Create(part, rest, { Color = LIGHTNING }):Play()
    end
end

-- One straight run of a bolt.
local function run(from: Vector3, to: Vector3, width: number, seconds: number, folder: Instance)
    local size = Vector3.new(width, width, (to - from).Magnitude + width * 0.6)
    local at = CFrame.lookAt((from + to) / 2, to)
    fadeOut(piece("WardenBolt", size, at, LIGHTNING, Enum.Material.Neon, folder), seconds)
end

-- One bolt out of the clouds onto the stone, with a fork or two that miss.
local function throwBolt(at: Vector3, power: number, folder: Instance)
    local rng = Random.new()
    local lean = Vector3.new(rng:NextNumber(-26, 26), 0, rng:NextNumber(-26, 26))
    local from = at + lean + Vector3.new(0, BOLT_HEIGHT, 0)
    for i = 1, BOLT_BENDS do
        local k = i / BOLT_BENDS
        -- Closer bends lower down, thrown to one side and then the other.
        local left = (1 - k) ^ 1.9
        local wander = if i == BOLT_BENDS then 0 else 1.6 + 7 * left
        local side = if i % 2 == 0 then 1 else -1
        local to = at:Lerp(at + lean, left)
            + Vector3.new(
                side * wander * rng:NextNumber(0.6, 1.1),
                BOLT_HEIGHT * left,
                side * wander * rng:NextNumber(-1, 1)
            )
        local width, seconds = (0.45 + 0.6 * k) * power, BOLT_FADE * (0.7 + 0.5 * k)
        run(from, to, width, seconds, folder)
        if i == BOLT_BENDS - 2 or i == BOLT_BENDS - 4 then
            local way = Vector3.new(-side * rng:NextNumber(4, 8), -rng:NextNumber(4, 7), rng:NextNumber(-5, 5))
            local bend = to + way * 0.5 + Vector3.new(0, 1.2, 0)
            run(to, bend, width * 0.5, seconds * 0.8, folder)
            run(bend, to + way, width * 0.3, seconds * 0.7, folder)
        end
        from = to
    end
    local light = WardenIntro.lightAt(at + Vector3.new(0, 7, 0), LIGHTNING, 34, 5 * power * softness(), folder)
    TweenService:Create(light, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
    task.delay(0.6, function()
        local holder = light.Parent
        if holder ~= nil then
            holder:Destroy()
        end
    end)
    EnemyFxController.dust(at, math.round(12 * power), 14, 2)
    EnemyFxController.shake(0.5 * power * near(at, 60), 0.25)
    SoundPlayer.play(Sfx.warden.bolt, at, 0.5 + 0.5 * power)
end

-- The warning, then the bolt. A `radius` of 0 is the one he comes back out of.
local function bolt(field: Field, at: Vector3, seconds: number, radius: number)
    local brings = radius <= 0
    local marks = spokes(at, if brings then 5 else radius, field.folder)
    kindle(marks, seconds)
    SoundPlayer.play(Sfx.warden.spark, at, if brings then 1 else 0.7)
    task.delay(seconds, function()
        if field.folder.Parent ~= nil then
            throwBolt(at, if brings then 1.25 else 1, field.folder)
        end
        for _, part in marks do
            fadeOut(part, 0.5)
        end
    end)
end

-- The falling star --------------------------------------------------------------------

local function dropMark(over: number)
    local mark = falling
    if mark == nil then
        return
    end
    falling = nil
    for _, part in mark.spokes do
        fadeOut(part, over)
    end
    local fade = TweenInfo.new(over)
    TweenService:Create(mark.light, fade, { Brightness = 0 }):Play()
    task.delay(over + 0.05, function()
        mark.holder:Destroy()
    end)
end

type FallExtra = { follows: BasePart?, stops: number, radius: number }

-- Follows whoever he has picked over the stone, stops, and burns up until he lands.
local function fallMark(field: Field, at: Vector3, seconds: number, extra: FallExtra)
    dropMark(0.1)
    local parts = spokes(at, extra.radius, field.folder)
    local offsets: { CFrame } = {}
    for i, part in parts do
        offsets[i] = part.CFrame - at
        part.Transparency = 1
        TweenService:Create(part, TweenInfo.new(0.3), { Transparency = 0.35 }):Play()
    end
    local light = WardenIntro.lightAt(at + Vector3.new(0, 26, 0), LIGHTNING, 60, 0, field.folder)
    TweenService:Create(
        light,
        TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { Brightness = 3.2 * softness() }
    ):Play()
    local mark: Mark = {
        spokes = parts,
        holder = light.Parent :: Part,
        light = light,
        follows = extra.follows,
        stops = extra.stops,
        at = at,
    }
    falling = mark
    SoundPlayer.play(Sfx.warden.spark, at)
    every(field.folder, function(t: number): boolean
        if falling ~= mark or t > seconds + 0.4 then
            return true
        end
        local who = mark.follows
        if who ~= nil and who.Parent ~= nil and t < mark.stops then
            mark.at = Vector3.new(who.Position.X, field.ground, who.Position.Z)
        end
        for i, part in parts do
            part.CFrame = offsets[i] + mark.at
        end
        mark.holder.Position = mark.at + Vector3.new(0, 26, 0)
        return false
    end, function()
        if falling == mark then
            dropMark(0.3)
        end
    end)
end

-- It has stopped: here, and now.
local function fallLock(at: Vector3)
    local mark = falling
    if mark == nil then
        return
    end
    mark.follows, mark.at = nil, at
    for _, part in mark.spokes do
        part.Transparency = 0
        TweenService:Create(
            part,
            TweenInfo.new(WardenStorm.MarkStops, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
            { Color = LIGHTNING }
        ):Play()
    end
    SoundPlayer.play(Sfx.warden.fall, at)
end

-- He comes down on it out of the clouds, burning as he did the first time you saw him.
local function dive(field: Field, at: Vector3, seconds: number)
    local high = Vector3.new(0, WardenStorm.CloudHeight, 0)
    local star = WardenIntro.meteorAt(at + high, field.folder)
    WardenIntro.burn(star, true)
    star.light.Brightness = 5 * softness()
    every(field.folder, function(t: number): boolean
        local k = math.clamp(t / seconds, 0, 1)
        star.part.Position = at + high * (1 - WardenStorm.along("Fall", k)) + Vector3.new(0, 9 * (1 - k), 0)
        return k >= 1
    end, function()
        WardenIntro.burn(star, false)
        star.light.Brightness = 0
        task.delay(1.2, function()
            star.part:Destroy()
        end)
    end)
end

local function fall(field: Field, at: Vector3)
    dropMark(0.25)
    local scars = WardenIntro.crackGround(CFrame.new(at), field.folder, 1)
    task.delay(SCAR_SECONDS, function()
        for _, scar in scars do
            fadeOut(scar, 2)
        end
    end)
    EnemyFxController.dust(at, 40, 26, 4)
    EnemyFxController.shake(1.5 * near(at, 200), 0.8)
    SoundPlayer.play(Sfx.warden.slam, at)
    SoundPlayer.play(Sfx.warden.slamStone, at)
    SoundPlayer.play(Sfx.warden.crash, at)
    SoundPlayer.play(Sfx.warden.landing, at)
end

-- What runs out over the floor ---------------------------------------------------------

type WaveExtra = { speed: number, reach: number }

-- Slabs of the field thrown up in a jagged ring, running outwards.
local function wave(field: Field, from: Vector3, extra: WaveExtra)
    local rng = Random.new()
    local count = math.round(WAVE_SLABS * (0.5 + 0.5 * SkyParts.share()))
    local slabs: { { stone: Part, edge: Part, angle: number, tall: number, tilt: number } } = {}
    for i = 1, count do
        local stone = piece("WardenWave", Vector3.one, CFrame.new(from), STONE, Enum.Material.Slate, field.folder)
        local edge = piece("WardenWave", Vector3.one, CFrame.new(from), MAGENTA, Enum.Material.Neon, field.folder)
        table.insert(slabs, {
            stone = stone,
            edge = edge,
            angle = (i + rng:NextNumber(-0.25, 0.25)) / count * math.pi * 2,
            tall = rng:NextNumber(0.7, 1.15),
            tilt = rng:NextNumber(0.25, 0.6),
        })
    end
    SoundPlayer.play(Sfx.warden.wave, from)
    every(field.folder, function(t: number): boolean
        local front = WardenStorm.front(extra.speed, t)
        if front > extra.reach then
            return true
        end
        -- It sinks as it goes, and is gone at its end.
        local left = 1 - math.clamp((front / extra.reach - 0.72) / 0.28, 0, 1)
        local up = math.min(t / WAVE_RISE, 1) * left
        local width = front * math.pi * 2 / count
        for _, slab in slabs do
            local out = Vector3.new(math.sin(slab.angle), 0, math.cos(slab.angle))
            local tall = math.max(WAVE_HEIGHT * slab.tall * up, 0.1)
            local foot = from + out * front
            local size = Vector3.new(math.clamp(width * 0.82, 0.4, 13), tall, 1.5)
            local frame = CFrame.lookAt(foot, foot + out)
                * CFrame.Angles(-slab.tilt, 0, 0)
                * CFrame.new(0, tall / 2 - 0.4, 0)
            slab.stone.Size, slab.stone.CFrame = size, frame
            slab.edge.Size = Vector3.new(size.X * 0.9, 0.22, 0.3)
            slab.edge.CFrame = frame * CFrame.new(0, tall / 2, -0.6)
        end
        return false
    end, function()
        for _, slab in slabs do
            slab.stone:Destroy()
            slab.edge:Destroy()
        end
    end)
end

type GaleExtra = { ways: { Vector3 }, speed: number, reach: number, width: number }

-- One blade of wind: a long thin shard standing on the floor, its ends swept back. Made of
-- four wedges, each a quarter of it.
local function shard(way: Vector3, width: number, folder: Instance): { { part: WedgePart, turn: CFrame } }
    local made: { { part: WedgePart, turn: CFrame } } = {}
    local facing = CFrame.lookAt(Vector3.zero, way) + Vector3.new(0, BLADE_HEIGHT / 2 + 0.2, 0)
    for _, side in { 1, -1 } do
        for _, up in { 1, -1 } do
            local part = Instance.new("WedgePart")
            part.Name = "WardenWind"
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.CastShadow = false
            part.Material = Enum.Material.Neon
            part.Color = WIND
            part.Transparency = 0.45
            -- A wedge is tall at its back (+Z) and runs out to nothing at its front.
            part.Size = Vector3.new(0.25, BLADE_HEIGHT / 2, width)
            local turn = facing
                * CFrame.Angles(0, side * -math.pi / 2 - side * SWEEP, 0)
                * CFrame.new(0, up * BLADE_HEIGHT / 4, -width / 2)
                * CFrame.Angles(0, 0, if up == 1 then 0 else math.pi)
            part.Parent = folder
            table.insert(made, { part = part, turn = turn })
        end
    end
    return made
end

-- The gust of his wings, with the blades of wind in it, and a gap between each two.
local function gale(field: Field, from: Vector3, extra: GaleExtra)
    local blades: { { part: WedgePart, turn: CFrame, way: Vector3 } } = {}
    for _, way in extra.ways do
        for _, one in shard(way, extra.width, field.folder) do
            one.part.CFrame = one.turn + from
            table.insert(blades, { part = one.part, turn = one.turn, way = way })
        end
    end
    SoundPlayer.play(Sfx.warden.gust, field.root)
    SoundPlayer.play(Sfx.warden.wings, field.root)
    EnemyFxController.dust(from, 34, 40, 4)
    EnemyFxController.shake(0.7 * near(from, SHAKE_RANGE), 0.5)
    every(field.folder, function(t: number): boolean
        local front = WardenStorm.front(extra.speed, t)
        if front > extra.reach then
            return true
        end
        local left = 1 - math.clamp((front / extra.reach - 0.75) / 0.25, 0, 1)
        for _, blade in blades do
            blade.part.CFrame = blade.turn + from + blade.way * front
            blade.part.Transparency = 1 - 0.55 * left
        end
        return false
    end, function()
        for _, blade in blades do
            blade.part:Destroy()
        end
    end)
end

-- Him, gone and back -------------------------------------------------------------------

-- Black scraps of cloth where he was, that drift down.
local function scraps(at: Vector3, folder: Instance)
    local holder = SkyParts.quiet("WardenScraps", Vector3.new(6, 14, 6), CFrame.new(at + Vector3.new(0, 11, 0)), folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(CLOTH)
    emitter.LightInfluence = 0.5
    emitter.Size = NumberSequence.new(1.6, 0.5)
    emitter.Squash = NumberSequence.new(1.8)
    emitter.Transparency = NumberSequence.new(0, 1)
    emitter.Lifetime = NumberRange.new(0.9, 1.9)
    emitter.Speed = NumberRange.new(5, 16)
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-160, 160)
    emitter.Acceleration = Vector3.new(0, -9, 0)
    emitter.Drag = 2.4
    emitter.Rate = 0
    emitter.Parent = holder
    emitter:Emit(math.ceil(46 * SkyParts.share()))
    task.delay(2.1, function()
        holder:Destroy()
    end)
end

local DRAWN: { [string]: Sfx.Sound? } = { Gale = Sfx.warden.wings, Judge = Sfx.warden.wings, Rise = Sfx.warden.wings }
-- All of them at once, the first the loudest.
local BLOWS: { [string]: { Sfx.Sound }? } = {
    Reap = { Sfx.warden.greatCut, Sfx.warden.arc },
    Scissor = { Sfx.warden.greatCut, Sfx.warden.edge },
    Cross = { Sfx.warden.greatCut, Sfx.warden.edge, Sfx.warden.arc },
    Rise = { Sfx.warden.wings, Sfx.warden.gust },
    Slam = { Sfx.warden.thrust, Sfx.warden.gust },
}
local LAYER = 0.55

-- What the server says he has done. True if it was one of phase 2's.
function WardenStormFx.play(field: Field, kind: unknown, at: Vector3, seconds: number, extra: unknown): boolean
    if kind == "Blow" and extra == "Fall" then
        dive(field, at, seconds)
    elseif kind == "Draw" and type(extra) == "string" then
        SoundPlayer.play(DRAWN[extra] or Sfx.warden.draw, field.root, math.clamp(seconds, 0.4, 1))
        if DRAWN[extra] == nil then
            SoundPlayer.play(Sfx.warden.arc, field.root, 0.4, 0.8)
        end
    elseif kind == "Blow" and type(extra) == "string" then
        local blow: { Sfx.Sound } = BLOWS[extra] or {}
        for i, sound in blow do
            SoundPlayer.play(sound, field.root, if i == 1 then 1 else LAYER)
        end
    elseif kind == "Bolt" and type(extra) == "number" then
        bolt(field, at, seconds, extra)
    elseif kind == "FallMark" and type(extra) == "table" then
        fallMark(field, at, seconds, extra :: any)
    elseif kind == "FallLock" then
        fallLock(at)
    elseif kind == "Fall" then
        fall(field, at)
    elseif kind == "Wave" and type(extra) == "table" then
        wave(field, at, extra :: any)
    elseif kind == "Gale" and type(extra) == "table" then
        gale(field, at, extra :: any)
    elseif kind == "Blink" then
        SoundPlayer.play(Sfx.warden.vanish, at + Vector3.new(0, 10, 0))
        SoundPlayer.play(Sfx.warden.whisper, at + Vector3.new(0, 10, 0))
        scraps(at, field.folder)
    elseif kind == "Slam" then
        SoundPlayer.play(Sfx.warden.burstStone, at)
        SoundPlayer.play(Sfx.warden.crash, at)
        EnemyFxController.dust(at, 22, 18, 3)
        EnemyFxController.shake(0.8 * near(at, SHAKE_RANGE), 0.4)
    elseif kind == "Press" then
        SoundPlayer.play(Sfx.warden.slam, at, 0.8)
        SoundPlayer.play(Sfx.warden.doom, at, 0.7, 1.15)
        SoundPlayer.play(Sfx.warden.laugh, at)
        EnemyFxController.dust(at, 26, 34, 3)
        EnemyFxController.shake(0.5 * near(at, SHAKE_RANGE), 0.4)
    elseif kind == "Beaten" then
        dropMark(0.2)
        SoundPlayer.play(Sfx.warden.slam, at)
        SoundPlayer.play(Sfx.warden.doom, at)
        SoundPlayer.play(Sfx.warden.fingers, at, 1, 0.6)
        EnemyFxController.shake(1.2 * near(at, 200), 1)
    else
        return false
    end
    return true
end

return WardenStormFx
