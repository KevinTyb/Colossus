--!strict

--[[
    Water that falls, on this screen: two sheets of it, one over the other, that run down from one
    point to another, and spray. (The sanctuary's two falls, and the river in the drowned halls.)
]]

local SkyParts = require(script.Parent.SkyParts)

-- How wide each sheet is (a share of the fall), how clear, how long its pattern is, and how fast
-- it runs.
type Sheet = { wide: number, clear: number, long: number, speed: number }
local SHEETS: { Sheet } = {
    { wide = 1, clear = 0.45, long = 26, speed = 0.55 },
    { wide = 0.7, clear = 0.3, long = 15, speed = 1.1 },
}

export type Fall = {
    -- How wide it is at the top and at its foot.
    wide: number,
    foot: number,
    -- How far it keeps to the way it sets out, and how far it hangs straight before its foot.
    bend: number,
    hang: number,
    color: Color3,
    -- Its pattern is this much longer than usual, and it is this clear at its foot.
    long: number,
    ends: number,
    -- As clear as this from its top to its foot (nil: it fades in and out).
    even: boolean?,
}

local FallingWater = {}

function FallingWater.sheets(top: Attachment, foot: Attachment, fall: Fall)
    for _, sheet in SHEETS do
        local beam = Instance.new("Beam")
        beam.Attachment0 = top
        beam.Attachment1 = foot
        beam.CurveSize0 = fall.bend
        beam.CurveSize1 = fall.hang
        beam.Segments = 16
        beam.FaceCamera = true
        beam.Width0 = fall.wide * sheet.wide
        beam.Width1 = fall.foot * sheet.wide
        beam.Texture = SkyParts.Smoke
        beam.TextureMode = Enum.TextureMode.Wrap
        beam.TextureLength = sheet.long * fall.long
        beam.TextureSpeed = sheet.speed
        beam.Color = ColorSequence.new(fall.color)
        beam.LightInfluence = 0.5
        beam.LightEmission = 0.25
        beam.Transparency = if fall.even
            then NumberSequence.new(sheet.clear)
            else NumberSequence.new({
                NumberSequenceKeypoint.new(0, sheet.clear + 0.15),
                NumberSequenceKeypoint.new(0.15, sheet.clear),
                NumberSequenceKeypoint.new(0.6, sheet.clear + 0.1),
                NumberSequenceKeypoint.new(1, math.max(fall.ends, sheet.clear)),
            })
        beam.Parent = top.Parent
    end
end

-- So many puffs a second.
function FallingWater.spray(parent: Instance, color: Color3, rate: number)
    local spray = Instance.new("ParticleEmitter")
    spray.Texture = SkyParts.Smoke
    spray.Color = ColorSequence.new(color)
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
    spray.Rate = rate * SkyParts.share()
    spray.Parent = parent
end

return FallingWater
