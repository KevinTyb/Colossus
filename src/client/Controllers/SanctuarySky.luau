--!strict

--[[
    The air of the sanctuary, drawn on this screen only: a sea of clouds round and under it as
    far as you can see, and gold dust drifting up through the light. No wind, and no weather.
]]

local SkyParts = require(script.Parent.SkyParts)

local hex = Color3.fromHex
-- Rings of cloud: how far out, how deep, how many, and how big each puff grows.
type Ring = { out: number, y: number, count: number, size: number }
local RINGS: { Ring } = {
    { out = 74, y = -40, count = 7, size = 62 },
    { out = 165, y = -48, count = 9, size = 92 },
    { out = 320, y = -58, count = 11, size = 130 },
    { out = 560, y = -66, count = 13, size = 180 },
}

export type Sky = {
    -- WeatherController leaves the lights in it alone.
    folder: Folder,
    dust: BasePart,
}

local SanctuarySky = {}

local function cloud(at: CFrame, size: number, folder: Folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(hex("#FFF6EA"), hex("#F6CFC4"))
    emitter.LightEmission = 0.12
    emitter.LightInfluence = 0.35
    emitter.Size = NumberSequence.new(size * 0.7, size)
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.25, 0.25),
        NumberSequenceKeypoint.new(0.75, 0.3),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(20, 28)
    emitter.Speed = NumberRange.new(0.3, 1.2)
    emitter.SpreadAngle = Vector2.new(80, 80)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-2, 2)
    emitter.Rate = 0.28 * SkyParts.share()
    emitter.Parent = SkyParts.quiet("SanctuaryCloud", Vector3.new(size, 4, size), at, folder)
    -- Already there when you open your eyes.
    emitter:Emit(math.ceil(7 * SkyParts.share()))
end

local function buildDust(folder: Folder): BasePart
    local part = SkyParts.quiet("SanctuaryDust", Vector3.new(90, 1, 90), CFrame.identity, folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(hex("#FFE2A0"))
    emitter.LightEmission = 0.9
    emitter.LightInfluence = 0
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.1, 0.04),
        NumberSequenceKeypoint.new(1, 0.2, 0.06),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.2, 0.25),
        NumberSequenceKeypoint.new(0.8, 0.4),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(8, 12)
    emitter.Speed = NumberRange.new(0.8, 1.8)
    emitter.SpreadAngle = Vector2.new(20, 20)
    emitter.Rate = 16 * SkyParts.share()
    emitter.Parent = part
    return part
end

-- Builds it round `origin`, the crystal's place on the floor.
function SanctuarySky.build(origin: CFrame): Sky
    local folder = Instance.new("Folder")
    folder.Name = "SanctuaryAir"
    folder.Parent = workspace
    for r, ring in RINGS do
        for i = 1, ring.count do
            local angle = (i + r * 0.37) / ring.count * math.pi * 2
            local place = CFrame.new(math.sin(angle) * ring.out, ring.y, math.cos(angle) * ring.out)
            cloud(origin * place, ring.size, folder)
        end
    end
    return { folder = folder, dust = buildDust(folder) }
end

-- Keeps the dust round the camera.
function SanctuarySky.follow(sky: Sky, eye: Vector3, floor: number)
    sky.dust.Position = Vector3.new(eye.X, floor + 0.5, eye.Z)
end

function SanctuarySky.destroy(sky: Sky)
    sky.folder:Destroy()
end

return SanctuarySky
