--!strict

--[[
    What the swordswoman's blows leave in the air (DuelistActor says when). She was never
    finished, and the gilding still comes off her as she moves: every blow sheds light and leaf of
    gold, and stone where it meets the floor.

      a cut      a crescent of light where the point of the sword went, that opens and is gone
      a thrust   a lance of light along the whole way, a likeness of her here and there on it, and
                 chips of the floor thrown up on both sides
      a fall     a line of light from high up, and slabs of stone broken out of the cracked floor
      a storm    one crescent after the other, on every side of her
      a leap     the likeness of her that stays behind

    Nothing here says where a blow hits: that is the cracks (DuelistFx) and the sword itself.
]]

local DuelistBody = require(script.Parent.DuelistBody)
local SkyParts = require(script.Parent.SkyParts)

local LIGHT, GOLD = Color3.fromHex("#FFF3D0"), Color3.fromHex("#E9B64E")
local STONES = { Color3.fromHex("#8F8676"), Color3.fromHex("#A39A87"), Color3.fromHex("#7A7264") }
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- A crescent runs through so many points, and opens by this many studs as it goes. It follows
-- the sword back for no longer than this (seconds).
local POINTS, OPENS, FOLLOWS = 5, 1.7, 0.2
-- A likeness of her: how clear, and how long it stays.
local LIKENESS_CLEAR, LIKENESS_SECONDS = 0.62, 0.42
-- How bright her sword is while she winds up, and how fast it goes out again (a share a second).
local WIND_GLOW, GLOW_GOES = 0.55, 2.2
local CHIP_FALLS = 60
-- So many threads of light run from you to her when she cuts you, no sooner after the last ones
-- than this (seconds).
local THREADS, THREADS_AGAIN = 3, 0.35

-- One of the ribbons a crescent is made of: a share of its width, and how clear it is.
type Layer = { color: Color3, wide: number, clear: number, isMiddle: boolean, stays: number }
-- A bright line, the glow round it, and a second line where the middle of the blade went (not on a
-- phone).
local LAYERS: { Layer } = {
    { color = LIGHT, wide = 0.42, clear = 0.05, isMiddle = false, stays = 1 },
    { color = GOLD:Lerp(LIGHT, 0.35), wide = 1.7, clear = 0.72, isMiddle = false, stays = 0.8 },
    { color = GOLD, wide = 0.4, clear = 0.35, isMiddle = true, stays = 0.65 },
}
local PHONE_LAYERS = 2

type Ribbon = { holder: Part, points: { Attachment }, beams: { Beam }, isUsed: boolean }
-- Something that runs for so many seconds and is over: `show` draws it `k` of the way through.
type Passing = { since: number, seconds: number, show: (k: number) -> (), over: () -> () }
-- The way of the sword's point, and of the middle of the blade: the newest last.
type Way = { at: number, tip: Vector3, middle: Vector3 }

export type Blows = {
    body: DuelistBody.Body,
    size: number,
    -- 1, or less on a phone.
    share: number,
    folder: Folder,
    clock: number,
    glow: number,
    flakes: ParticleEmitter,
    motes: Part,
    gather: ParticleEmitter,
    ribbons: { Ribbon },
    likenesses: { { BasePart } },
    nextLikeness: number,
    passing: { Passing },
    way: { Way },
    -- The crescent that is being drawn, a ribbon for each of its layers.
    drawing: { Ribbon },
    -- Where a thrust began, and where it last broke the floor.
    from: Vector3?,
    broke: Vector3?,
    -- When she last took something from you.
    tookAt: number,
}
-- How a blow looks: how wide its crescents are and how long they stay.
export type Look = { wide: number, stays: number }

local DuelistBlows = {}

DuelistBlows.Cut = table.freeze({ wide = 1.5, stays = 0.34 }) :: Look
-- The one she held back for so long.
DuelistBlows.Held = table.freeze({ wide = 2.6, stays = 0.55 }) :: Look
DuelistBlows.Storm = table.freeze({ wide = 1.1, stays = 0.3 }) :: Look

local function flakesOf(edge: BasePart): ParticleEmitter
    local flakes = Instance.new("ParticleEmitter")
    flakes.Name = "Gilding"
    flakes.Texture = SPARK
    flakes.Color = ColorSequence.new(LIGHT, GOLD)
    flakes.LightEmission = 0.8
    flakes.LightInfluence = 0
    flakes.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.15),
        NumberSequenceKeypoint.new(0.2, 0.6),
        NumberSequenceKeypoint.new(1, 0),
    })
    flakes.Lifetime = NumberRange.new(0.5, 1.2)
    flakes.Speed = NumberRange.new(1, 5)
    flakes.SpreadAngle = Vector2.new(180, 180)
    flakes.Acceleration = Vector3.new(0, -7, 0)
    flakes.Drag = 1.6
    flakes.Rotation = NumberRange.new(0, 360)
    flakes.RotSpeed = NumberRange.new(-260, 260)
    flakes.Rate = 0
    flakes.Parent = edge
    return flakes
end

-- Light that runs together on her sword.
local function gatherOn(motes: Part): ParticleEmitter
    local gather = Instance.new("ParticleEmitter")
    gather.Texture = SPARK
    gather.Color = ColorSequence.new(GOLD, LIGHT)
    gather.LightEmission = 1
    gather.LightInfluence = 0
    gather.Shape = Enum.ParticleEmitterShape.Sphere
    gather.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
    gather.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
    gather.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.5, 0.7),
        NumberSequenceKeypoint.new(1, 0.1),
    })
    gather.Lifetime = NumberRange.new(0.4, 0.55)
    gather.Speed = NumberRange.new(8, 10)
    gather.LockedToPart = true
    gather.Rate = 0
    gather.Parent = motes
    return gather
end

function DuelistBlows.new(body: DuelistBody.Body): Blows
    local folder = Instance.new("Folder")
    folder.Name = "DuelistBlows"
    folder.Parent = workspace
    local size, share = body.size, SkyParts.share()
    local motes = SkyParts.quiet("Motes", Vector3.new(9, 9, 9) * size, CFrame.identity, folder)
    return {
        body = body,
        size = size,
        share = share,
        folder = folder,
        clock = 0,
        glow = 0,
        flakes = flakesOf(body.edge),
        motes = motes,
        gather = gatherOn(motes),
        ribbons = {},
        likenesses = {},
        nextLikeness = 0,
        passing = {},
        way = {},
        drawing = {},
        from = nil,
        broke = nil,
        tookAt = -1,
    }
end

function DuelistBlows.destroy(blows: Blows)
    blows.folder:Destroy()
end

local function start(blows: Blows, seconds: number, show: (k: number) -> (), over: () -> ())
    table.insert(blows.passing, { since = 0, seconds = seconds, show = show, over = over })
    show(0)
end

-- Ribbons of light ------------------------------------------------------------------------------

local function newRibbon(blows: Blows): Ribbon
    local holder = SkyParts.quiet("Crescent", Vector3.one, CFrame.identity, blows.folder)
    local points: { Attachment }, beams: { Beam } = {}, {}
    for i = 1, POINTS do
        local point = Instance.new("Attachment")
        point.Parent = holder
        points[i] = point
        if i > 1 then
            local beam = Instance.new("Beam")
            beam.Attachment0, beam.Attachment1 = points[i - 1], point
            beam.FaceCamera = true
            beam.Segments = 8
            beam.LightEmission = 1
            beam.LightInfluence = 0
            beam.Enabled = false
            beam.Parent = holder
            beams[i - 1] = beam
        end
    end
    return { holder = holder, points = points, beams = beams, isUsed = false }
end

local function takeRibbon(blows: Blows, color: Color3): Ribbon
    local ribbon: Ribbon? = nil
    for _, one in blows.ribbons do
        if not one.isUsed then
            ribbon = one
            break
        end
    end
    local taken = ribbon or newRibbon(blows)
    if ribbon == nil then
        table.insert(blows.ribbons, taken)
    end
    taken.isUsed = true
    for _, beam in taken.beams do
        beam.Color = ColorSequence.new(color)
    end
    return taken
end

local function giveBack(ribbon: Ribbon)
    ribbon.isUsed = false
    for _, beam in ribbon.beams do
        beam.Enabled = false
    end
end

-- Lays it through these points: thin at both ends, `wide` where it is widest (a share of its
-- length: `crest`), as clear as this.
local function lay(ribbon: Ribbon, through: { Vector3 }, wide: number, crest: number, clear: number)
    local middle = through[3]
    ribbon.holder.CFrame = CFrame.new(middle)
    local widths: { number } = {}
    for i, at in through do
        local tangent = through[math.min(i + 1, POINTS)] - through[math.max(i - 1, 1)]
        tangent = if tangent.Magnitude > 0.01 then tangent.Unit else Vector3.xAxis
        local side = tangent:Cross(Vector3.yAxis)
        side = if side.Magnitude > 0.05 then side.Unit else tangent:Cross(Vector3.xAxis).Unit
        ribbon.points[i].CFrame = CFrame.fromMatrix(at - middle, tangent, side)
        local along = (i - 1) / (POINTS - 1)
        widths[i] = wide * math.sin(math.pi * along ^ (math.log(0.5) / math.log(crest)))
    end
    for i, beam in ribbon.beams do
        local bend = (through[i + 1] - through[i]).Magnitude * 0.36
        beam.CurveSize0, beam.CurveSize1 = bend, bend
        beam.Width0, beam.Width1 = widths[i], widths[i + 1]
        beam.Transparency = NumberSequence.new(clear)
        beam.Enabled = true
    end
end

-- It is left in the air, thins and is gone. It opens away from the point `opens`, if there is one.
local function fade(
    blows: Blows,
    layer: Layer,
    through: { Vector3 },
    wide: number,
    seconds: number,
    opens: Vector3?,
    drawn: Ribbon?
)
    local ribbon = drawn or takeRibbon(blows, layer.color)
    start(blows, seconds * layer.stays, function(k: number)
        local now = through
        if opens ~= nil then
            now = {}
            for i, at in through do
                local out = at - opens
                now[i] = at + (if out.Magnitude > 0.1 then out.Unit else Vector3.zero) * OPENS * blows.size * k
            end
        end
        lay(ribbon, now, wide * layer.wide * (1 - 0.7 * k), 0.5, layer.clear + (1 - layer.clear) * k * k)
    end, function()
        giveBack(ribbon)
    end)
end

-- Cuts --------------------------------------------------------------------------------------------

-- So many points along the way of the sword, from the oldest that still counts to now.
local function wayBack(blows: Blows, isMiddle: boolean): { Vector3 }?
    local way = blows.way
    if #way < 4 then
        return nil
    end
    local through: { Vector3 } = {}
    for i = 1, POINTS do
        local at = 1 + (#way - 1) * (i - 1) / (POINTS - 1)
        local a, b = way[math.floor(at)], way[math.ceil(at)]
        local k = at - math.floor(at)
        through[i] = if isMiddle then a.middle:Lerp(b.middle, k) else a.tip:Lerp(b.tip, k)
    end
    return through
end

-- A crescent grows behind the point of her sword from now on.
function DuelistBlows.cut(blows: Blows)
    table.clear(blows.way)
    for _, ribbon in blows.drawing do
        giveBack(ribbon)
    end
    blows.drawing = {}
    for i = 1, if blows.share == 1 then #LAYERS else PHONE_LAYERS do
        blows.drawing[i] = takeRibbon(blows, LAYERS[i].color)
    end
end

-- It is done: it stays for a moment, opens and is gone.
function DuelistBlows.leave(blows: Blows, look: Look, centre: Vector3)
    for i, ribbon in blows.drawing do
        local layer = LAYERS[i]
        local through = wayBack(blows, layer.isMiddle)
        if through ~= nil then
            fade(blows, layer, through, look.wide * blows.size, look.stays, centre, ribbon)
        else
            giveBack(ribbon)
        end
    end
    blows.drawing = {}
end

local function follow(blows: Blows)
    local tip, middle = DuelistBody.blade(blows.body)
    local way = blows.way
    table.insert(way, { at = blows.clock, tip = tip, middle = middle })
    while blows.clock - way[1].at > FOLLOWS do
        table.remove(way, 1)
    end
    for i, ribbon in blows.drawing do
        local layer = LAYERS[i]
        local through = wayBack(blows, layer.isMiddle)
        if through ~= nil then
            lay(ribbon, through, DuelistBlows.Cut.wide * layer.wide * blows.size, 0.72, layer.clear)
        end
    end
end

-- Stone ---------------------------------------------------------------------------------------------

local function stone(blows: Blows, name: string, size: Vector3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
    part.Material = Enum.Material.Slate
    part.Color = STONES[math.random(#STONES)]
    part.Size = size
    part.Parent = blows.folder
    return part
end

-- Chips of the floor, thrown up and out.
local function chips(blows: Blows, at: Vector3, way: Vector3, count: number)
    for _ = 1, math.ceil(count * blows.share) do
        local size = Vector3.new(0.25 + 0.4 * math.random(), 0.15 + 0.2 * math.random(), 0.3 + 0.5 * math.random())
        local chip = stone(blows, "Chip", size * blows.size)
        local side = Vector3.new(-way.Z, 0, way.X) * (if math.random() < 0.5 then -1 else 1)
        local speed = (
            side * (5 + 9 * math.random())
            + way * 6 * math.random()
            + Vector3.yAxis * (12 + 12 * math.random())
        ) * blows.size
        local turn = Vector3.new(math.random(), math.random(), math.random()) * 9
        local seconds = 2 * speed.Y / CHIP_FALLS
        start(blows, seconds, function(k: number)
            local t = k * seconds
            chip.CFrame = CFrame.new(at + speed * t - Vector3.yAxis * CHIP_FALLS / 2 * t * t)
                * CFrame.Angles(turn.X * t, turn.Y * t, turn.Z * t)
            chip.Transparency = math.clamp((k - 0.8) * 5, 0, 1)
        end, function()
            chip:Destroy()
        end)
    end
end

-- Slabs of it broken out along the cracks (the way each one runs, in radians), all inside
-- `radius`. They sink back.
function DuelistBlows.shatter(blows: Blows, at: Vector3, radius: number, turns: { number })
    for i, turn in turns do
        if i % 2 == 0 and blows.share < 1 then
            continue
        end
        local tall = (1.6 + 2.2 * math.random()) * blows.size
        local slab =
            stone(blows, "Slab", Vector3.new((0.6 + 0.8 * math.random()) * blows.size, tall, 0.45 * blows.size))
        local out = radius * (0.42 + 0.46 * ((i * 0.618) % 1))
        local place = CFrame.new(at)
            * CFrame.Angles(0, turn, 0)
            * CFrame.new(0, 0, -out)
            * CFrame.Angles(-math.rad(18 + 24 * math.random()), math.rad(60 * math.random() - 30), 0)
        start(blows, 1.1 + 0.35 * math.random(), function(k: number)
            -- Up with a jolt, still, and slowly down again.
            local up = if k < 0.1 then 1 - (1 - k / 0.1) ^ 3 else 1 - math.clamp((k - 0.55) / 0.45, 0, 1) ^ 2
            slab.CFrame = place * CFrame.new(0, tall * (up - 0.62), 0)
        end, function()
            slab:Destroy()
        end)
    end
    chips(blows, at, Vector3.xAxis, 6)
    chips(blows, at, Vector3.zAxis, 6)
    blows.flakes:Emit(math.floor(46 * blows.share))
    blows.glow = 1
end

-- Her likeness ----------------------------------------------------------------------------------------

local function newLikeness(blows: Blows): { BasePart }
    local model = Instance.new("Model")
    model.Name = "Likeness"
    local copies: { BasePart } = {}
    for _, part in blows.body.parts do
        if part == blows.body.edge then
            continue
        end
        local copy = part:Clone()
        copy:ClearAllChildren()
        if copy:IsA("MeshPart") then
            copy.TextureID = ""
        end
        copy.Material = Enum.Material.Neon
        copy.Color = GOLD:Lerp(LIGHT, 0.5)
        copy.CastShadow = false
        copy.Transparency = 1
        copy.Parent = model
        table.insert(copies, copy)
    end
    model.Parent = blows.folder
    return copies
end

-- She was here a moment ago.
function DuelistBlows.likeness(blows: Blows)
    local most = if blows.share == 1 then 3 else 1
    blows.nextLikeness = blows.nextLikeness % most + 1
    if #blows.likenesses < blows.nextLikeness then
        table.insert(blows.likenesses, newLikeness(blows))
    end
    local copies = blows.likenesses[blows.nextLikeness]
    local i = 0
    for _, part in blows.body.parts do
        if part ~= blows.body.edge then
            i += 1
            copies[i].CFrame = part.CFrame
        end
    end
    start(blows, LIKENESS_SECONDS, function(k: number)
        for _, copy in copies do
            copy.Transparency = LIKENESS_CLEAR + (1 - LIKENESS_CLEAR) * k
        end
    end, function() end)
end

-- Straight lines --------------------------------------------------------------------------------------

-- A lance of light from one point to another.
local function lance(blows: Blows, from: Vector3, to: Vector3, wide: number, seconds: number)
    local through: { Vector3 } = {}
    for i = 1, POINTS do
        through[i] = from:Lerp(to, (i - 1) / (POINTS - 1))
    end
    for i = 1, PHONE_LAYERS do
        fade(blows, LAYERS[i], through, wide * blows.size, seconds, nil, nil)
    end
end

-- A thrust begins: from here, the point of her sword first.
function DuelistBlows.thrust(blows: Blows)
    blows.from = DuelistBody.blade(blows.body)
    blows.broke = nil
    DuelistBlows.likeness(blows)
end

-- On her way, over the floor at `ground`.
function DuelistBlows.thrusting(blows: Blows, ground: Vector3, way: Vector3)
    local last = blows.broke
    if last == nil or (ground - last).Magnitude > 7 * blows.size then
        blows.broke = ground
        if last ~= nil then
            chips(blows, ground, way, 5)
            DuelistBlows.likeness(blows)
        end
    end
end

function DuelistBlows.thrustOver(blows: Blows)
    local from = blows.from
    if from ~= nil then
        blows.from = nil
        lance(blows, from, (DuelistBody.blade(blows.body)), 1.5, 0.42)
    end
end

-- She has come down from up there.
function DuelistBlows.fell(blows: Blows, high: number, at: Vector3)
    lance(blows, at + Vector3.yAxis * high, at, 2.2, 0.5)
end

-- What she took from you goes over to her, in threads of light.
function DuelistBlows.took(blows: Blows, from: Vector3, to: () -> Vector3)
    if blows.clock - blows.tookAt < THREADS_AGAIN then
        return
    end
    blows.tookAt = blows.clock
    for _ = 1, THREADS do
        local mote = SkyParts.quiet("Thread", Vector3.one * 0.2, CFrame.new(from), blows.folder)
        local ends: { Attachment } = {}
        for i = 1, 2 do
            ends[i] = Instance.new("Attachment")
            ends[i].Position = Vector3.new(0, (i - 1.5) * 0.18 * blows.size, 0)
            ends[i].Parent = mote
        end
        local thread = Instance.new("Trail")
        thread.Attachment0, thread.Attachment1 = ends[1], ends[2]
        thread.Color = ColorSequence.new(LIGHT, GOLD)
        thread.Transparency = NumberSequence.new(0.1, 1)
        thread.WidthScale = NumberSequence.new(1, 0)
        thread.LightEmission = 1
        thread.LightInfluence = 0
        thread.Lifetime = 0.26
        thread.MinLength = 0.1
        thread.FaceCamera = true
        thread.Parent = mote
        local aside = Vector3.new(math.random() - 0.5, 0.2 + math.random() * 0.4, math.random() - 0.5) * 5
        local flies = 0.4 + 0.25 * math.random()
        -- (The thread is still there for a moment once it has arrived.)
        local all = flies + thread.Lifetime
        start(blows, all, function(k: number)
            local way = math.min(k * all / flies, 1)
            mote.CFrame = CFrame.new(from:Lerp(to(), way * way) + aside * math.sin(way * math.pi))
        end, function()
            mote:Destroy()
        end)
    end
end

-- One frame. `winds` (0 to 1): how far she has wound up, `isHeld` for the one she holds back;
-- `strikes`: she is in the middle of a blow.
function DuelistBlows.update(blows: Blows, dt: number, winds: number, isHeld: boolean, strikes: boolean)
    blows.clock += dt
    if #blows.drawing > 0 then
        follow(blows)
    end
    local goal = if strikes then 1 else winds * winds * (if isHeld then 1 else WIND_GLOW)
    blows.glow = math.max(goal, blows.glow - dt * GLOW_GOES)
    DuelistBody.glow(blows.body, blows.glow)
    blows.flakes.Rate = if strikes then 130 * blows.share else 0
    blows.gather.Rate = if isHeld and winds > 0.1 and winds < 0.85 then 70 * blows.share else 0
    if isHeld then
        local _, middle = DuelistBody.blade(blows.body)
        blows.motes.CFrame = CFrame.new(middle)
    end
    local passing = blows.passing
    for i = #passing, 1, -1 do
        local one = passing[i]
        one.since += dt
        if one.since >= one.seconds then
            table.remove(passing, i)
            one.over()
        else
            one.show(one.since / one.seconds)
        end
    end
end

return DuelistBlows
