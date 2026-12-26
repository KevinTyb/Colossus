--!strict

--[[
    The stairs of light on this screen (M4, docs 18-Echo.md): pale steps with golden edges that
    come out of the light one after another, from the field where the Warden fell up into the
    clouds (Shared/World/HeavenStairs says where). Only players who have beaten him have them,
    so each screen builds its own, and what you walk on is part of it. WardenArenaController
    says how far they have grown.

    The carved ones are in SanctuaryKit: one step, one length of each side and of what is under
    them, again and again, because the curve is the same all the way. Without it, blocks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeavenStairs = require(Shared:WaitForChild("World"):WaitForChild("HeavenStairs"))
local SanctuarySongs = require(Shared:WaitForChild("Config"):WaitForChild("SanctuarySongs"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local WardenArena = require(Shared:WaitForChild("World"):WaitForChild("WardenArena"))

local ArtKit = require(script.Parent.ArtKit)
local SanctuaryKit = require(script.Parent.SanctuaryKit)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

local hex = Color3.fromHex
local STONE = hex("#F1E9DC")
local STONE_UNDER = hex("#CFC4B8")
local GOLD = hex("#E3B75E")
local LIGHT = hex("#FFE7B0")
-- How thick a step is, and how far it reaches in under the one above it.
local STEP_THICK, STEP_UNDER = 2.4, 0.8
-- How far a step rises into its place.
local RISES = 3.5
-- The unseen ground under the steps, and the unseen walls that keep you on them.
local RAMP_THICK, WALL_HIGH = 2, 14
-- The light in the gate: how wide each sheet of it is, how clear, and how fast it drifts up.
type Sheet = { wide: number, clear: number, speed: number }
local VEIL: { Sheet } = {
    { wide = 15, clear = 0.35, speed = 0.08 },
    { wide = 10, clear = 0.2, speed = 0.14 },
}
-- How often the stairs sing one note of the old song as they come (a share of the whole).
local NOTES = 14

type Piece = { part: BasePart, place: CFrame, step: number, shown: number, clear: number }

export type Stairs = {
    folder: Folder,
    -- The middle of the field, on the ground.
    origin: CFrame,
    pieces: { Piece },
    -- What can be walked on, and how many steps must be there first.
    solid: { { part: BasePart, step: number } },
    -- The sheets of light in the gate.
    veil: { Beam },
    lamp: PointLight,
    clouds: { ParticleEmitter },
    grown: number,
}

local StairsOfLight = {}

local function smooth(from: number, to: number, x: number): number
    local k = math.clamp((x - from) / (to - from), 0, 1)
    return k * k * (3 - 2 * k)
end

-- The middle of the field on the ground, from the Warden's spot (who faces the door).
function StairsOfLight.originOf(spot: CFrame): CFrame
    return spot * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -WardenArena.WardenZ)
end

local function frame(origin: CFrame, place: HeavenStairs.Place): CFrame
    return origin * CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, place.yaw, 0)
end

-- A place on the way up, this share of the way.
function StairsOfLight.at(origin: CFrame, k: number): CFrame
    return frame(origin, HeavenStairs.along(k))
end

local function block(name: string, size: Vector3, at: CFrame, color: Color3, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Size = size
    part.CFrame = at
    part.Color = color
    part.Material = Enum.Material.SmoothPlastic
    part.Transparency = 1
    part.Parent = parent
    return part
end

local STEP, LANDING, GATE = "Step", "Landing", "Gate"
-- Each of these is as long as one straight piece of what you walk on.
local LENGTHS = { "RibIn", "RibOut", "Under" }

local function readArt(): ArtKit.Kit?
    local wanted: { string } = table.clone(LENGTHS)
    for _, name in { STEP, LANDING, GATE } do
        table.insert(wanted, name)
        table.insert(wanted, name .. SanctuaryKit.Glow)
    end
    return SanctuaryKit.read(wanted)
end

-- The carved ones: everything but the veil in the gate.
local function buildFromArt(stairs: Stairs, kit: ArtKit.Kit)
    local origin, folder = stairs.origin, stairs.folder
    local function add(name: string, at: CFrame, step: number)
        local part, rest = ArtKit.copy(kit, name, folder)
        if string.sub(name, -#SanctuaryKit.Glow) == SanctuaryKit.Glow then
            SanctuaryKit.glowing(part, LIGHT)
        end
        part.CFrame = at * rest
        part.Transparency = 1
        table.insert(stairs.pieces, { part = part, place = part.CFrame, step = step, shown = 0, clear = 0 })
    end
    for index = 1, HeavenStairs.Steps do
        local at = frame(origin, HeavenStairs.step(index))
        add(STEP, at, index)
        add(STEP .. SanctuaryKit.Glow, at, index)
    end
    for index = 1, HeavenStairs.ramps() do
        local at = frame(origin, (HeavenStairs.ramp(index)))
        for _, name in LENGTHS do
            add(name, at, index * HeavenStairs.PerRamp)
        end
    end
    local top = HeavenStairs.Steps
    local _, gate, edge = HeavenStairs.landing()
    for _, glow in { "", SanctuaryKit.Glow } do
        add(LANDING .. glow, frame(origin, edge), top)
        add(GATE .. glow, frame(origin, gate), top)
    end
end

local function buildSteps(stairs: Stairs)
    local origin, folder = stairs.origin, stairs.folder
    local width, depth = HeavenStairs.Width, HeavenStairs.depth()
    local function add(part: BasePart, step: number, clear: number?)
        table.insert(stairs.pieces, { part = part, place = part.CFrame, step = step, shown = 0, clear = clear or 0 })
    end
    for index = 1, HeavenStairs.Steps do
        local at = frame(origin, HeavenStairs.step(index))
        add(
            block(
                "HeavenStep",
                Vector3.new(width, STEP_THICK, depth + STEP_UNDER),
                at * CFrame.new(0, -STEP_THICK / 2, -STEP_UNDER / 2),
                STONE,
                folder
            ),
            index
        )
        -- Its golden edge.
        local edge =
            block("HeavenEdge", Vector3.new(width, 0.22, 0.22), at * CFrame.new(0, -0.05, depth / 2), LIGHT, folder)
        edge.Material = Enum.Material.Neon
        edge.CastShadow = false
        add(edge, index)
    end
    -- Along both sides, like the shaft of a feather, and one under the middle.
    for index = 1, HeavenStairs.ramps() do
        local from, to = HeavenStairs.ramp(index)
        local a, b = frame(origin, from), frame(origin, to)
        local step = index * HeavenStairs.PerRamp
        for _, side in { -1, 1 } do
            local p = a * Vector3.new(side * (width / 2 + 0.4), 0.1, 0)
            local q = b * Vector3.new(side * (width / 2 + 0.4), 0.1, 0)
            local size = Vector3.new(0.9, 3.4, (q - p).Magnitude + 0.7)
            add(block("HeavenRib", size, CFrame.lookAt(p:Lerp(q, 0.5), q), GOLD, folder), step)
        end
        local p, q = a.Position, b.Position
        local size = Vector3.new(width * 0.55, 2.6, (q - p).Magnitude + 1)
        local under = CFrame.lookAt(p:Lerp(q, 0.5), q) * CFrame.new(0, -3, 0)
        add(block("HeavenUnder", size, under, STONE_UNDER, folder), step)
    end
end

-- The flat part at the top, and the gate at the end of it.
local function buildTop(stairs: Stairs)
    local origin, folder = stairs.origin, stairs.folder
    local middle, gate = HeavenStairs.landing()
    local top = HeavenStairs.Steps
    local wide, long = HeavenStairs.Width + 4, HeavenStairs.Landing
    local function add(part: BasePart)
        table.insert(stairs.pieces, { part = part, place = part.CFrame, step = top, shown = 0, clear = 0 })
    end
    local at = frame(origin, middle)
    add(block("HeavenLanding", Vector3.new(wide, 3, long), at * CFrame.new(0, -1.5, 0), STONE, folder))
    add(block("HeavenLanding", Vector3.new(wide + 1.4, 1.2, long + 1.4), at * CFrame.new(0, -1.6, 0), GOLD, folder))
    add(block("HeavenLanding", Vector3.new(wide - 5, 5, long - 5), at * CFrame.new(0, -5, 0), STONE_UNDER, folder))
    -- Two tall feathers of stone that lean together.
    local stands = frame(origin, gate)
    for _, side in { -1, 1 } do
        local foot = Vector3.new(side * 7.7, 0, 0)
        local tip = Vector3.new(side * 3, 17, 0)
        local lean = CFrame.lookAt(foot:Lerp(tip, 0.5), tip, Vector3.zAxis)
        add(block("HeavenGate", Vector3.new(1.8, 1.8, (tip - foot).Magnitude), stands * lean, STONE, folder))
        local inner = CFrame.new(side * -1, 0, 0) * lean
        local line =
            block("HeavenGateLine", Vector3.new(0.3, 0.3, (tip - foot).Magnitude - 2), stands * inner, LIGHT, folder)
        line.Material = Enum.Material.Neon
        line.CastShadow = false
        add(line)
    end
end

-- The light in the gate: soft at its edges, like mist with the sun behind it.
local function buildVeil(stairs: Stairs): PointLight
    local _, gate = HeavenStairs.landing()
    local at = frame(stairs.origin, gate) * CFrame.new(0, 6, 0)
    local veil = SkyParts.quiet("HeavenVeil", Vector3.new(10, 1, 1), at, stairs.folder)
    local function point(high: number): Attachment
        local made = Instance.new("Attachment")
        made.Position = Vector3.new(0, high, 0)
        made.Parent = veil
        return made
    end
    local foot, head = point(-6.5), point(9)
    for _, sheet in VEIL do
        local beam = Instance.new("Beam")
        beam.Attachment0 = foot
        beam.Attachment1 = head
        beam.Width0 = sheet.wide
        beam.Width1 = sheet.wide * 0.6
        beam.FaceCamera = true
        beam.Segments = 2
        beam.Texture = SkyParts.Smoke
        beam.TextureMode = Enum.TextureMode.Stretch
        beam.TextureSpeed = sheet.speed
        beam.Color = ColorSequence.new(LIGHT)
        beam.LightEmission = 0.8
        beam.LightInfluence = 0
        beam.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.12, sheet.clear),
            NumberSequenceKeypoint.new(0.6, sheet.clear + 0.1),
            NumberSequenceKeypoint.new(1, 1),
        })
        beam.Enabled = false
        beam.Parent = veil
        table.insert(stairs.veil, beam)
    end
    local lamp = Instance.new("PointLight")
    lamp.Color = LIGHT
    lamp.Range = 40
    lamp.Shadows = false
    lamp.Brightness = 0
    lamp.Parent = veil
    return lamp
end

-- What you walk on: straight pieces under the steps, and walls that keep you there.
local function buildSolid(stairs: Stairs)
    local origin, folder = stairs.origin, stairs.folder
    local function add(size: Vector3, at: CFrame, step: number)
        local part: BasePart = block("HeavenGround", size, at, STONE, folder)
        part.CastShadow = false
        table.insert(stairs.solid, { part = part, step = step })
    end
    local half = HeavenStairs.Width / 2
    for index = 1, HeavenStairs.ramps() do
        local from, to = HeavenStairs.ramp(index)
        local p, q = frame(origin, from).Position, frame(origin, to).Position
        local lies = CFrame.lookAt(p:Lerp(q, 0.5), q)
        local long = (q - p).Magnitude + 1.4
        local step = index * HeavenStairs.PerRamp
        -- (Half a step up, between a step's edge and the back of it.)
        local middle = HeavenStairs.Rise / 2
        add(Vector3.new(half * 2 + 2, RAMP_THICK, long), lies * CFrame.new(0, middle - RAMP_THICK / 2, 0), step)
        for _, side in { -1, 1 } do
            add(Vector3.new(1, WALL_HIGH, long), lies * CFrame.new(side * (half + 0.7), WALL_HIGH / 2, 0), step)
        end
    end
    local at = frame(origin, (HeavenStairs.landing()))
    local wide, long = HeavenStairs.Width + 4, HeavenStairs.Landing
    local top = HeavenStairs.Steps
    add(Vector3.new(wide, 3, long), at * CFrame.new(0, -1.5, 0), top)
    add(Vector3.new(wide, WALL_HIGH, 1), at * CFrame.new(0, WALL_HIGH / 2, -long / 2), top)
    for _, side in { -1, 1 } do
        add(Vector3.new(1, WALL_HIGH, long), at * CFrame.new(side * wide / 2, WALL_HIGH / 2, 0), top)
        -- Beside the last step, where the flat part is wider than the stairs.
        add(Vector3.new(2, WALL_HIGH, 1), at * CFrame.new(side * (wide / 2 - 1), WALL_HIGH / 2, long / 2), top)
    end
end

-- The clouds they go up into.
local function buildClouds(stairs: Stairs)
    local top = HeavenStairs.landing()
    for i = 0, 7 do
        local angle = i * math.pi / 4
        local out = if i % 2 == 0 then 38 else 62
        local place = frame(stairs.origin, top)
            * CFrame.new(math.sin(angle) * out, -26 + (i % 3) * 9, math.cos(angle) * out)
        local emitter = Instance.new("ParticleEmitter")
        emitter.Texture = SkyParts.Smoke
        emitter.Color = ColorSequence.new(hex("#FFF3E2"), hex("#F4D9CE"))
        emitter.LightEmission = 0.25
        emitter.LightInfluence = 0.5
        emitter.Size = NumberSequence.new(26, 44)
        emitter.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.3, 0.55),
            NumberSequenceKeypoint.new(0.7, 0.62),
            NumberSequenceKeypoint.new(1, 1),
        })
        emitter.Lifetime = NumberRange.new(10, 15)
        emitter.Speed = NumberRange.new(0.6, 2)
        emitter.SpreadAngle = Vector2.new(70, 70)
        emitter.Rotation = NumberRange.new(0, 360)
        emitter.RotSpeed = NumberRange.new(-4, 4)
        emitter.Rate = 0.5 * SkyParts.share()
        emitter.Enabled = false
        emitter.Parent = SkyParts.quiet("HeavenCloud", Vector3.new(30, 6, 30), place, stairs.folder)
        table.insert(stairs.clouds, emitter)
    end
end

-- Builds them, still hidden, on the field whose middle is `origin`.
function StairsOfLight.build(origin: CFrame, parent: Instance): Stairs
    local folder = Instance.new("Folder")
    folder.Name = "StairsOfLight"
    folder.Parent = parent
    local stairs = {
        folder = folder,
        origin = origin,
        pieces = {},
        solid = {},
        veil = {},
        clouds = {},
        grown = 0,
    } :: any
    stairs.lamp = buildVeil(stairs)
    local kit = readArt()
    if kit ~= nil then
        buildFromArt(stairs, kit)
    else
        buildTop(stairs)
        buildSteps(stairs)
    end
    buildSolid(stairs)
    buildClouds(stairs)
    return stairs
end

function StairsOfLight.destroy(stairs: Stairs)
    stairs.folder:Destroy()
end

-- The old song, a note at a time, as they come.
local function singing(stairs: Stairs, before: number, grown: number)
    local last, now = math.floor(before * NOTES), math.floor(grown * NOTES)
    if now <= last or grown <= before then
        return
    end
    local songs = SanctuarySongs.songs
    local notes = songs[#songs].notes
    local note = notes[(now - 1) % #notes + 1]
    local at = StairsOfLight.at(stairs.origin, grown).Position
    SoundPlayer.play(Sfx.sanctuary.stair, at, 1, SanctuarySongs.blades[note].pitch)
end

-- Shows them grown this far, from 0 (not there) to 1 (all of them, to the clouds). They sing
-- as they come, unless they are simply there (`quietly`).
function StairsOfLight.grow(stairs: Stairs, grown: number, quietly: boolean?)
    if grown == stairs.grown then
        return
    end
    if not quietly then
        singing(stairs, stairs.grown, grown)
    end
    stairs.grown = grown
    for _, piece in stairs.pieces do
        local shown = HeavenStairs.shown(piece.step, grown)
        if shown ~= piece.shown then
            piece.shown = shown
            piece.part.Transparency = 1 - (1 - piece.clear) * shown
            piece.part.CFrame = piece.place + Vector3.new(0, -RISES * (1 - shown), 0)
        end
    end
    for _, ground in stairs.solid do
        ground.part.CanCollide = HeavenStairs.shown(math.min(ground.step, HeavenStairs.Steps), grown) > 0.9
    end
    stairs.lamp.Brightness = 1.6 * smooth(0.9, 1, grown)
    for _, beam in stairs.veil do
        beam.Enabled = grown > 0.97
    end
    for _, emitter in stairs.clouds do
        if emitter.Enabled ~= (grown > 0.6) then
            emitter.Enabled = grown > 0.6
            if quietly then
                emitter:Emit(4)
            end
        end
    end
end

return StairsOfLight
