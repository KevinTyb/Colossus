--!strict

--[[
    The blessings of a run in the dungeon on this screen (server DungeonPowers): three stones of
    old light to choose from once a room is cleared, and what the ones you have do as you fight:
    the wave, the fire, what leaps from one machine to the next, the burst. Each has one colour
    (Blessings), in its stone, its name and its effects.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Blessings = require(Shared:WaitForChild("Dungeon"):WaitForChild("Blessings"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local DungeonFx = require(script.Parent.DungeonFx)
local EnemyFxController = require(script.Parent.EnemyFxController)
local Look = require(script.Parent.Look)
local SoundPlayer = require(script.Parent.SoundPlayer)

-- A stone stands on its corner, this high over the floor, and turns.
local STONE, HIGH, TURN_SECONDS = 1.7, 4.2, 9
local BOB, BOB_SECONDS = 0.25, 3.4
-- They come up out of the floor one after the other.
local RISE_SECONDS, RISE_APART = 0.9, 0.18
local ON_CORNER = CFrame.Angles(math.atan(1 / math.sqrt(2)), 0, 0) * CFrame.Angles(0, 0, math.pi / 4)
-- The wave: a bow of blades that runs out over the floor.
local WAVE_SECONDS, WAVE_BLADES, WAVE_BEND = 0.38, 7, 0.9

type Stone = { id: Blessings.BlessingId, part: Part, holder: Part, at: Vector3, phase: number, from: number }

local DungeonBlessings = {}

local stones: { Stone } = {}
local connection: RBXScriptConnection? = nil

-- The colour of one of them, everywhere.
function DungeonBlessings.color(id: Blessings.BlessingId): Color3
    return Color3.fromHex(Blessings.get(id).colorHex)
end

local function lightPart(name: string, size: Vector3, at: CFrame, color: Color3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Size = size
    part.CFrame = at
    part.Parent = workspace
    return part
end

local function fadeOut(part: BasePart, seconds: number, goal: { [string]: any }?)
    local all: { [string]: any } = { Transparency = 1 }
    if goal ~= nil then
        for name, value in goal do
            all[name] = value
        end
    end
    TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), all):Play()
    task.delay(seconds + 0.05, function()
        part:Destroy()
    end)
end

-- The choice ------------------------------------------------------------------------------

local function turn()
    local now = os.clock()
    for _, stone in stones do
        local risen = math.clamp((now - stone.from) / RISE_SECONDS, 0, 1)
        local eased = 1 - (1 - risen) ^ 3
        local bob = math.sin(now * math.pi * 2 / BOB_SECONDS + stone.phase) * BOB * eased
        local angle = now * math.pi * 2 / TURN_SECONDS + stone.phase
        stone.part.CFrame = CFrame.new(stone.at + Vector3.yAxis * (HIGH * eased + bob))
            * CFrame.Angles(0, angle, 0)
            * ON_CORNER
    end
end

-- They go out: all of them, the one you took with a flash.
function DungeonBlessings.clear(taken: number?)
    for i, stone in stones do
        for _, child in stone.holder:GetDescendants() do
            if child:IsA("ProximityPrompt") or child:IsA("BillboardGui") then
                child:Destroy()
            elseif child:IsA("ParticleEmitter") then
                child.Enabled = false
            end
        end
        local size = if i == taken then STONE * 3 else STONE * 0.2
        fadeOut(stone.part, if i == taken then 0.6 else 0.35, { Size = Vector3.one * size })
        local holder = stone.holder
        task.delay(2, function()
            holder:Destroy()
        end)
    end
    table.clear(stones)
    if connection ~= nil then
        connection:Disconnect()
        connection = nil
    end
end

-- What stands there now, in order.
function DungeonBlessings.offered(): { Blessings.BlessingId }
    local ids: { Blessings.BlessingId } = {}
    for _, stone in stones do
        table.insert(ids, stone.id)
    end
    return ids
end

local function sign(id: Blessings.BlessingId, count: number, holder: Part)
    local eye = Instance.new("Attachment")
    eye.Position = Vector3.new(0, HIGH + 2.6, 0)
    eye.Parent = holder
    local board = Instance.new("BillboardGui")
    board.Name = "Sign"
    board.Size = UDim2.fromOffset(170, 74)
    board.MaxDistance = 90
    board.LightInfluence = 0
    board.AlwaysOnTop = true
    board.Adornee = eye
    board.Parent = holder
    local name = Look.floating(board, Blessings.called(id, count + 1), 25, DungeonBlessings.color(id))
    name.Size = UDim2.new(1, 0, 0, 28)
    local words = Look.floating(board, Blessings.words(id, count + 1), 16, Look.Ink)
    words.Position = UDim2.fromOffset(0, 28)
    words.Size = UDim2.new(1, 0, 1, -28)
    words.TextWrapped = true
    words.TextYAlignment = Enum.TextYAlignment.Top
end

-- Puts them up. `onTaken` runs with the number of the one you press at.
function DungeonBlessings.offer(
    ids: { Blessings.BlessingId },
    places: { Vector3 },
    held: Blessings.Held,
    onTaken: (index: number) -> ()
)
    DungeonBlessings.clear()
    for i, id: Blessings.BlessingId in ids do
        local at = places[i]
        local color = DungeonBlessings.color(id)
        local holder = DungeonFx.glow("Blessing", at, 1.6, color)
        local part = lightPart("BlessingStone", Vector3.one * STONE, CFrame.new(at), color)
        sign(id, Blessings.countOf(held, id), holder)
        local hand = Instance.new("Attachment")
        hand.Position = Vector3.new(0, 3, 0)
        hand.Parent = holder
        local prompt = Instance.new("ProximityPrompt")
        prompt.ActionText = "Take it"
        prompt.ObjectText = Blessings.get(id).name
        prompt.HoldDuration = 0.25
        prompt.MaxActivationDistance = Blessings.Reach
        prompt.RequiresLineOfSight = false
        prompt.Parent = hand
        prompt.Triggered:Connect(function()
            onTaken(i)
        end)
        table.insert(stones, {
            id = id,
            part = part,
            holder = holder,
            at = at,
            phase = i * 2.1,
            from = os.clock() + (i - 1) * RISE_APART,
        })
    end
    turn()
    if #stones > 0 then
        connection = RunService.Heartbeat:Connect(turn)
        SoundPlayer.play(Sfx.dungeon.lightRises, places[math.ceil(#places / 2)])
    end
end

-- In the fight ------------------------------------------------------------------------------

-- A bow of light runs out from `from` along `look`.
local function wave(from: Vector3, look: Vector3)
    SoundPlayer.play(Sfx.dungeon.wave, from)
    local start = CFrame.lookAt(from, from + look) * CFrame.new(0, -0.6, -3)
    local each = Blessings.WaveWide / WAVE_BLADES
    local color = DungeonBlessings.color("Wave")
    for i = 1, WAVE_BLADES do
        local side = (i - (WAVE_BLADES + 1) / 2) / ((WAVE_BLADES - 1) / 2)
        local at = start
            * CFrame.new(side * Blessings.WaveWide / 2, 0, side * side * 3)
            * CFrame.Angles(0, -side * WAVE_BEND, 0)
        local blade = lightPart("Wave", Vector3.new(each * 1.25, 2.6 - 1.6 * math.abs(side), 0.25), at, color)
        blade.Transparency = 0.25
        local far = CFrame.new(look * (Blessings.WaveReach - 3)) * at
        fadeOut(blade, WAVE_SECONDS, { CFrame = far, Size = Vector3.new(each * 1.25, 0.4, 0.15) })
    end
end

-- A jagged line of light from one machine to the next.
local function leap(from: Vector3, to: Vector3)
    SoundPlayer.play(Sfx.dungeon.leap, to)
    local last = from
    local count, color = 4, DungeonBlessings.color("Leap")
    for i = 1, count do
        local loose = if i == count then 0 else 1.6
        local at = from:Lerp(to, i / count)
            + Vector3.new(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5) * loose
        local long = (at - last).Magnitude
        if long > 0.05 then
            local piece = lightPart("Leap", Vector3.new(0.3, 0.3, long), CFrame.lookAt(last:Lerp(at, 0.5), at), color)
            fadeOut(piece, 0.3, { Size = Vector3.new(0.05, 0.05, long) })
        end
        last = at
    end
end

local function burst(at: Vector3)
    SoundPlayer.play(Sfx.dungeon.burst, at)
    EnemyFxController.shake(0.15, 0.2)
    EnemyFxController.dust(at, 8, 22, 1.6)
    DungeonFx.sparks(at, DungeonBlessings.color("Burst"), 26)
end

function DungeonBlessings.show(what: unknown, a: unknown, b: unknown)
    if what == "Wave" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
        wave(a, b)
    elseif what == "Leap" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
        leap(a, b)
    elseif what == "Burst" and typeof(a) == "Vector3" then
        burst(a)
    elseif what == "Ember" and typeof(a) == "Instance" and type(b) == "number" then
        if a:IsA("Model") and a.PrimaryPart ~= nil then
            DungeonFx.burning(a.PrimaryPart, DungeonBlessings.color("Ember"), b)
        end
    elseif what == "Thorns" and typeof(a) == "Vector3" then
        DungeonFx.sparks(a, DungeonBlessings.color("Thorns"), 10)
    elseif what == "Heal" and Blessings.isBlessing(a) then
        DungeonFx.mended(DungeonBlessings.color(a :: Blessings.BlessingId))
    elseif what == "NotYet" or what == "Mending" then
        DungeonFx.mended(if what == "NotYet" then DungeonBlessings.color("NotYet") else Look.Light)
        EnemyFxController.shake(0.5, 0.5)
        SoundPlayer.play(Sfx.dungeon.notYet, Vector3.zero)
    end
end

return DungeonBlessings
