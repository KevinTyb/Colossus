--!strict

--[[
    What the Warden's attacks do to the field on this screen (M4, docs 16-Warden-Fight.md):
    their sounds, the warnings on the stone, the chains, the dark he vanishes into. The
    server says when (Remotes.BossFx); WardenArenaController passes it on here while you
    are on the field.

    Every warning is a shape the blow will have: the chains' lines run along the floor
    where they will come up.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Sfx = require(Config:WaitForChild("Sfx"))

local EnemyFxController = require(script.Parent.EnemyFxController)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

local MAGENTA = Color3.fromHex("#E8345F")
local HOT = Color3.fromHex("#FFD9E4")
local IRON = Color3.fromHex("#1B181F")
local SMOKE = Color3.fromHex("#0A080D")

local SHAKE_RANGE = 90
-- How far apart the chains come up along a line, how high, and how long they stand.
local CHAIN_EVERY = 7.5
local CHAIN_LOW, CHAIN_HIGH = 6.5, 11
local CHAIN_RISE, CHAIN_STAND, CHAIN_SINK = 0.14, 0.55, 0.7

local WardenFx = {}

-- `root` is the server's block (its middle), `folder` holds what is made here.
export type Field = { folder: Instance, root: BasePart, ground: number }

type Lines = { ways: { Vector3 }, length: number, width: number }

local function near(position: Vector3, range: number): number
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root == nil or not root:IsA("BasePart") then
        return 0
    end
    return math.clamp(1 - (root.Position - position).Magnitude / range, 0, 1)
end

local function strip(at: CFrame, size: Vector3, color: Color3, clear: number, folder: Instance): Part
    local part = SkyParts.quiet("WardenLine", size, at, folder)
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Transparency = clear
    return part
end

-- One of the floor's lines, running out from him: a dim band as wide as the chains will
-- reach, and a bright crack down its middle.
local function warnLine(from: Vector3, way: Vector3, lines: Lines, seconds: number, folder: Instance)
    local length = lines.length
    local facing = CFrame.lookAt(from + Vector3.new(0, 0.07, 0), from + Vector3.new(0, 0.07, 0) + way)
    local grown = facing * CFrame.new(0, 0, -length / 2)
    local start = facing * CFrame.new(0, 0, -1)
    local run = TweenInfo.new(seconds * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    for _, look in
        { { width = lines.width, clear = 0.82, color = MAGENTA }, { width = 0.5, clear = 0.1, color = MAGENTA } }
    do
        local part = strip(start, Vector3.new(look.width, 0.06, 2), look.color, look.clear, folder)
        TweenService:Create(part, run, { Size = Vector3.new(look.width, 0.06, length), CFrame = grown }):Play()
        -- It heats up until they come, then goes out.
        TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Color = HOT,
            Transparency = look.clear * 0.8,
        }):Play()
        task.delay(seconds + 0.1, function()
            TweenService:Create(part, TweenInfo.new(0.5), { Transparency = 1 }):Play()
            task.wait(0.6)
            part:Destroy()
        end)
    end
end

-- The chain art (from his reach in the Lion's ending), if this place has it.
local function chainTemplate(): (BasePart?, CFrame)
    local art = ReplicatedStorage:FindFirstChild("Art")
    local reach = if art ~= nil then art:FindFirstChild("WardenReach") else nil
    local link = if reach ~= nil then reach:FindFirstChild("VV_GL_ChainSegment", true) else nil
    if link ~= nil and link:IsA("BasePart") then
        return link, link.CFrame.Rotation
    end
    return nil, CFrame.identity
end

-- One length of chain shooting up out of the stone, and dragged back down.
local function throwChain(at: Vector3, lean: CFrame, height: number, folder: Instance)
    local template, turn = chainTemplate()
    local parts: { { part: BasePart, up: number } } = {}
    local piece = if template ~= nil then math.max(template.Size.X, template.Size.Y, template.Size.Z) else 1.5
    local count = math.max(1, math.ceil(height / piece))
    for i = 1, count do
        local part: BasePart
        if template ~= nil then
            part = template:Clone()
            part.PivotOffset = CFrame.identity
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.Parent = folder
        else
            local made = SkyParts.quiet("WardenChain", Vector3.new(0.9, piece * 1.05, 0.4), CFrame.identity, folder)
            made.Transparency = 0
            made.Material = Enum.Material.Metal
            made.Color = IRON
            part = made
        end
        table.insert(parts, { part = part, up = (i - 0.5) * piece })
    end
    local base = CFrame.new(at) * lean
    local function place(raised: number)
        for i, link in parts do
            local twist = CFrame.Angles(0, if i % 2 == 0 then math.pi / 2 else 0, 0)
            link.part.CFrame = base * CFrame.new(0, link.up - height * (1 - raised), 0) * twist * turn
        end
    end
    local started = os.clock()
    while true do
        local t = os.clock() - started
        if t >= CHAIN_RISE + CHAIN_STAND + CHAIN_SINK then
            break
        end
        local raised = if t < CHAIN_RISE
            then t / CHAIN_RISE
            else 1 - math.clamp((t - CHAIN_RISE - CHAIN_STAND) / CHAIN_SINK, 0, 1) ^ 2
        place(raised)
        task.wait()
    end
    for _, link in parts do
        link.part:Destroy()
    end
end

local function chains(field: Field, from: Vector3, seconds: number, lines: Lines)
    SoundPlayer.play(Sfx.warden.plant, from)
    SoundPlayer.play(Sfx.warden.rattle, from)
    EnemyFxController.shake(0.35 * near(from, SHAKE_RANGE), seconds)
    EnemyFxController.dust(from, 16, 12, 2.4)
    for _, way in lines.ways do
        warnLine(from, way, lines, seconds, field.folder)
    end
    task.delay(seconds, function()
        if field.folder.Parent == nil then
            return
        end
        local rng = Random.new()
        local share = SkyParts.share()
        for _, way in lines.ways do
            local at = 7
            while at < lines.length do
                local spot = from + way * at
                if share >= 1 or rng:NextNumber() < 0.65 then
                    local lean =
                        CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4))
                    task.spawn(throwChain, spot, lean, rng:NextNumber(CHAIN_LOW, CHAIN_HIGH), field.folder)
                end
                at += CHAIN_EVERY * rng:NextNumber(0.8, 1.2)
            end
            EnemyFxController.dust(from + way * 22, 12, 14, 2.4)
        end
        SoundPlayer.play(Sfx.warden.burst, from)
        SoundPlayer.play(Sfx.warden.burstStone, from)
        EnemyFxController.shake(0.8 * near(from, 120), 0.45)
    end)
end

-- A breath of black smoke, where he was or where he comes back.
local function smoke(at: Vector3, folder: Instance, count: number)
    local part = SkyParts.quiet("WardenSmoke", Vector3.new(4, 14, 4), CFrame.new(at + Vector3.new(0, 8, 0)), folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(SMOKE, Color3.fromHex("#1D1626"))
    emitter.LightEmission = 0
    emitter.LightInfluence = 0.4
    emitter.Size = NumberSequence.new(5, 12)
    emitter.Transparency = NumberSequence.new(0.15, 1)
    emitter.Lifetime = NumberRange.new(0.7, 1.4)
    emitter.Speed = NumberRange.new(3, 11)
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-60, 60)
    emitter.Drag = 2
    emitter.Rate = 0
    emitter.Parent = part
    emitter:Emit(math.ceil(count * SkyParts.share()))
    task.delay(1.6, function()
        part:Destroy()
    end)
end

-- By WardenFight.Kind.
local STRIKE_SOUNDS: { [string]: Sfx.Sound? } = {
    Reap = Sfx.warden.cut,
    Glide = Sfx.warden.glide,
    Rise = Sfx.warden.cut,
    Hook = Sfx.warden.hook,
    Butt = Sfx.warden.thrust,
    Cleave = Sfx.warden.cleave,
}

local function strike(field: Field, kind: string)
    local swing = STRIKE_SOUNDS[kind]
    if swing ~= nil then
        SoundPlayer.play(swing, field.root)
    end
    local floor = Vector3.new(field.root.Position.X, field.ground, field.root.Position.Z)
    if kind == "Vanish" then
        SoundPlayer.play(Sfx.warden.vanish, field.root)
        smoke(floor, field.folder, 26)
    elseif kind == "Glide" then
        EnemyFxController.dust(floor, 14, 12, 2.2)
    end
end

-- What the server says he has done (Remotes.BossFx, for him).
function WardenFx.play(field: Field, kind: unknown, position: unknown, seconds: unknown, extra: unknown)
    local root = field.root
    local floor = Vector3.new(root.Position.X, field.ground, root.Position.Z)
    local at: Vector3 = if typeof(position) == "Vector3" then position else floor
    local length: number = if type(seconds) == "number" then seconds else 1
    if kind == "Tell" then
        SoundPlayer.play(Sfx.warden.draw, root, math.clamp(length, 0.4, 1))
    elseif kind == "Strike" and type(extra) == "string" then
        strike(field, extra)
    elseif kind == "Chains" and type(extra) == "table" then
        chains(field, at, length, extra :: Lines)
    elseif kind == "Return" then
        -- Behind you: the one warning you get.
        smoke(at, field.folder, 14)
        SoundPlayer.play(Sfx.warden.back, at + Vector3.new(0, 10, 0))
    elseif kind == "Cleave" then
        SoundPlayer.play(Sfx.warden.burstStone, at)
        EnemyFxController.dust(at, 26, 16, 3)
        EnemyFxController.shake(0.9 * near(at, SHAKE_RANGE), 0.5)
    elseif kind == "Finger" then
        SoundPlayer.play(Sfx.warden.finger, root)
        EnemyFxController.shake(0.25 * near(floor, SHAKE_RANGE), 0.3)
    elseif kind == "Open" then
        SoundPlayer.play(Sfx.warden.fingers, floor)
        SoundPlayer.play(Sfx.warden.slam, floor)
        SoundPlayer.play(Sfx.warden.robe, floor)
        EnemyFxController.dust(floor, 40, 40, 8)
        EnemyFxController.shake(1.1 * near(floor, 160), 1)
    elseif kind == "Close" then
        SoundPlayer.play(Sfx.warden.grind, floor)
    end
end

return WardenFx
