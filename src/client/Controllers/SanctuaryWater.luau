--!strict

--[[
    The water of the sanctuary, on this screen: light that wanders over the two pools, and the
    two falls where they run over the edge into the clouds. Shared/World/SanctuaryPlan says where
    the water is; its still surface is the server's.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Plan = require(Shared:WaitForChild("World"):WaitForChild("SanctuaryPlan"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

local FOAM, GLINT = Color3.fromHex("#F4FBFC"), Color3.fromHex("#FFF3D2")
-- Two sheets of it, one over the other: how wide each is (a share of the fall), how clear, how
-- long its pattern is, and how fast it runs.
type Sheet = { wide: number, clear: number, long: number, speed: number }
local SHEETS: { Sheet } = {
    { wide = 1, clear = 0.45, long = 26, speed = 0.55 },
    { wide = 0.7, clear = 0.3, long = 15, speed = 1.1 },
}
-- Where light wanders on a pool: these points of its two sides, and what is halfway between.
local GLINTS = { { 3, 14 }, { 5, 12 }, { 6, 11 } }

local SanctuaryWater = {}

local function fall(floor: CFrame, side: number, folder: Folder)
    local where = Plan.fall
    local out = Vector3.new(side * where.toX, 0, where.toZ).Unit
    local lip = Vector3.new(side * where.x, where.y, where.z)
    local holder = SkyParts.quiet("SanctuaryFallAir", Vector3.one, floor * CFrame.new(lip), folder)
    local function point(at: Vector3, way: Vector3): Attachment
        local made = Instance.new("Attachment")
        made.CFrame = CFrame.fromMatrix(at - lip, way, out:Cross(Vector3.yAxis))
        made.Parent = holder
        return made
    end
    -- On down the way the stone sends it, and then straight.
    local top = point(lip, (out - Vector3.yAxis * where.steep).Unit)
    local foot = point(lip + out * where.out - Vector3.yAxis * where.down, -Vector3.yAxis)
    for _, sheet in SHEETS do
        local beam = Instance.new("Beam")
        beam.Attachment0 = top
        beam.Attachment1 = foot
        beam.CurveSize0 = where.bend
        beam.CurveSize1 = where.hang
        beam.Segments = 16
        beam.FaceCamera = true
        beam.Width0 = where.wide * sheet.wide
        beam.Width1 = where.foot * sheet.wide
        beam.Texture = SkyParts.Smoke
        beam.TextureMode = Enum.TextureMode.Wrap
        beam.TextureLength = sheet.long
        beam.TextureSpeed = sheet.speed
        beam.Color = ColorSequence.new(FOAM)
        beam.LightInfluence = 0.5
        beam.LightEmission = 0.25
        beam.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, sheet.clear + 0.15),
            NumberSequenceKeypoint.new(0.15, sheet.clear),
            NumberSequenceKeypoint.new(0.6, sheet.clear + 0.1),
            NumberSequenceKeypoint.new(1, 1),
        })
        beam.Parent = holder
    end
    -- A little spray where it goes over.
    local spray = Instance.new("ParticleEmitter")
    spray.Texture = SkyParts.Smoke
    spray.Color = ColorSequence.new(FOAM)
    spray.LightInfluence = 0.5
    spray.Size = NumberSequence.new(0.5, 2.4)
    spray.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.2, 0.7),
        NumberSequenceKeypoint.new(1, 1),
    })
    spray.Lifetime = NumberRange.new(1.2, 2)
    spray.Speed = NumberRange.new(0.6, 1.8)
    spray.SpreadAngle = Vector2.new(60, 60)
    spray.Acceleration = Vector3.new(0, -2.5, 0)
    spray.Rate = 7 * SkyParts.share()
    spray.Parent = holder
    SoundPlayer.water(Sfx.sanctuaryWater.falls, holder)
    -- And mist where it goes into the clouds, so that nobody sees where it ends.
    local below = lip + out * where.out - Vector3.yAxis * where.down * 0.9
    local mist = Instance.new("ParticleEmitter")
    mist.Texture = SkyParts.Smoke
    mist.Color = ColorSequence.new(FOAM)
    mist.LightInfluence = 0.6
    mist.LightEmission = 0.1
    mist.Size = NumberSequence.new(14, 24)
    mist.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.3, 0.55),
        NumberSequenceKeypoint.new(1, 1),
    })
    mist.Lifetime = NumberRange.new(5, 8)
    mist.Speed = NumberRange.new(0.5, 1.5)
    mist.SpreadAngle = Vector2.new(180, 180)
    mist.RotSpeed = NumberRange.new(-6, 6)
    mist.Rate = 2.5 * SkyParts.share()
    mist.Parent = SkyParts.quiet("SanctuaryFallMist", Vector3.new(12, 6, 6), floor * CFrame.new(below), folder)
end

-- Small lights that open and close on the water, lying where the sun would catch it.
local function glints(floor: CFrame, side: number, folder: Folder)
    for _, across in GLINTS do
        local a, b = Plan.pool[across[1]], Plan.pool[across[2]]
        local at = Vector3.new(side * (a.x + b.x) / 2, Plan.WaterHigh + 0.05, (a.z + b.z) / 2)
        local size = Vector3.new(math.abs(b.x - a.x) * 0.7, 0.1, 16)
        local emitter = Instance.new("ParticleEmitter")
        emitter.Color = ColorSequence.new(GLINT)
        emitter.LightEmission = 1
        emitter.LightInfluence = 0
        emitter.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.5, 0.42, 0.15),
            NumberSequenceKeypoint.new(1, 0),
        })
        emitter.Transparency = NumberSequence.new(0.35)
        emitter.Lifetime = NumberRange.new(0.8, 1.6)
        emitter.Speed = NumberRange.new(0)
        emitter.Rate = 5 * SkyParts.share()
        emitter.Parent = SkyParts.quiet("SanctuaryGlints", size, floor * CFrame.new(at), folder)
    end
end

-- `floor` is the crystal's place on the floor.
function SanctuaryWater.build(floor: CFrame, folder: Folder)
    for _, side in { -1, 1 } do
        fall(floor, side, folder)
        glints(floor, side, folder)
        -- And the channel can be heard beside the walk, about halfway down it.
        local near, far = Plan.channel.sides[1], Plan.channel.sides[2]
        local x = (near[1].x + near[2].x + far[1].x + far[2].x) / 4
        local z = (near[1].z + near[2].z + far[1].z + far[2].z) / 4
        local at = floor * CFrame.new(side * x, Plan.WaterHigh, z)
        SoundPlayer.water(Sfx.sanctuaryWater.stream, SkyParts.quiet("SanctuaryStream", Vector3.one, at, folder))
    end
end

return SanctuaryWater
