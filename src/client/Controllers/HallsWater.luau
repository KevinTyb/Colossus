--!strict

--[[
    The river in the drowned halls of the dungeon, on this screen: the water that falls out of the
    broken drains and from the great face's eyes (tag "DungeonFall"), and teal light that wanders
    over the still water (tag "DungeonWater"). And the light that comes down where the roof is
    broken (tag "DungeonSkylight"). The server says where (World/DungeonBuild).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sfx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Sfx"))

local FallingWater = require(script.Parent.FallingWater)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

local FOAM, GLINT = Color3.fromHex("#BFE9E2"), Color3.fromHex("#7FF0DC")
local SKY = Color3.fromHex("#CFF5EC")
-- The light in the air under the broken roof: rays, each so far to the side, so wide at the top and
-- at the floor, and so clear.
type Ray = { aside: number, along: number, top: number, foot: number, clear: number }
local RAYS: { Ray } = {
    { aside = 0, along = 0, top = 8, foot = 15, clear = 0.7 },
    { aside = -2.5, along = 1.5, top = 3, foot = 5.5, clear = 0.72 },
    { aside = 2, along = -2, top = 2, foot = 4.5, clear = 0.7 },
}

local HallsWater = {}

local function addFall(lip: Instance)
    if not lip:IsA("BasePart") then
        return
    end
    local way, wide = lip:GetAttribute("Way"), lip.Size.X
    if typeof(way) ~= "Vector3" then
        return
    end
    local function point(at: Vector3, along: Vector3): Attachment
        local made = Instance.new("Attachment")
        made.CFrame = CFrame.fromMatrix(at, along, Vector3.new(0, 0, 1):Cross(along))
        made.Parent = lip
        return made
    end
    -- It sets out into the room if it is to come out of the wall, and else keeps to its bed.
    local leaps = lip:GetAttribute("Splashes") == true and way.Z > 0.5
    local top = point(Vector3.zero, if leaps then Vector3.new(0, -0.5, 0.87).Unit else way.Unit)
    local foot = point(way, if leaps then -Vector3.yAxis else way.Unit)
    FallingWater.sheets(top, foot, {
        wide = wide,
        foot = if leaps then wide * 1.25 else wide,
        bend = if leaps then way.Z * 0.9 else 0,
        hang = if leaps then -way.Y * 0.5 else 0,
        color = FOAM,
        long = 0.6,
        ends = 0.5,
        even = not leaps,
    })
    if lip:GetAttribute("Splashes") ~= true then
        return
    end
    FallingWater.spray(foot, FOAM, 10)
    SoundPlayer.water(Sfx.hallsFall, lip)
end

-- Small lights that open and close on the water.
local function addWater(water: Instance)
    if not water:IsA("BasePart") then
        return
    end
    local glints = Instance.new("ParticleEmitter")
    glints.Color = ColorSequence.new(GLINT)
    glints.LightEmission = 1
    glints.LightInfluence = 0
    glints.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.5, 0.3, 0.1),
        NumberSequenceKeypoint.new(1, 0),
    })
    glints.Transparency = NumberSequence.new(0.45)
    glints.Lifetime = NumberRange.new(1, 2.2)
    glints.Speed = NumberRange.new(0)
    glints.Rate = water.Size.Z / 7 * SkyParts.share()
    glints.Parent = water
end

local function addSkylight(hole: Instance)
    if not hole:IsA("BasePart") then
        return
    end
    local high = hole:GetAttribute("High")
    if type(high) ~= "number" then
        return
    end
    for _, ray in RAYS do
        local ends: { Attachment } = {}
        for _, down in { 0, high } do
            local made = Instance.new("Attachment")
            -- (They spread a little on the way.)
            local wider = if down == 0 then 1 else 1.7
            made.Position = Vector3.new(ray.aside * wider, -down, ray.along * wider)
            made.Parent = hole
            table.insert(ends, made)
        end
        local beam = Instance.new("Beam")
        beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
        beam.FaceCamera = true
        beam.Segments = 1
        beam.Width0, beam.Width1 = ray.top, ray.foot
        -- (One soft puff drawn out over the whole length: no hard edges.)
        beam.Texture, beam.TextureMode, beam.TextureLength = SkyParts.Smoke, Enum.TextureMode.Stretch, 1
        beam.Color = ColorSequence.new(SKY)
        beam.LightEmission, beam.LightInfluence = 0.6, 0
        beam.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, ray.clear - 0.1),
            NumberSequenceKeypoint.new(0.6, ray.clear),
            NumberSequenceKeypoint.new(1, 1),
        })
        beam.Parent = hole
    end
end

function HallsWater.start()
    for _, part in CollectionService:GetTagged("DungeonFall") do
        addFall(part)
    end
    CollectionService:GetInstanceAddedSignal("DungeonFall"):Connect(addFall)
    for _, part in CollectionService:GetTagged("DungeonWater") do
        addWater(part)
    end
    CollectionService:GetInstanceAddedSignal("DungeonWater"):Connect(addWater)
    for _, part in CollectionService:GetTagged("DungeonSkylight") do
        addSkylight(part)
    end
    CollectionService:GetInstanceAddedSignal("DungeonSkylight"):Connect(addSkylight)
end

return HallsWater
