--!strict

--[[
    What moves and what is heard in the dungeon's rooms while nothing else goes on, on this
    screen only: the crane that goes to and fro over the foundry (tag "DungeonCrane"), what hangs
    from chains (tag "DungeonSwing"), and the air of the place (Sfx.dungeonAir): its loops, and
    hammers and chains far off.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Recordings = require(Shared:WaitForChild("Config"):WaitForChild("Recordings"))
local RoomPlan = require(Shared:WaitForChild("Dungeon"):WaitForChild("RoomPlan"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local SoundPlayer = require(script.Parent.SoundPlayer)

-- Nothing further away than this moves (studs).
local SEEN = 260
-- How far a chain swings (radians), and how long one swing takes (seconds).
local SWING, SWING_SECONDS = 0.045, 4.6
-- The air of a place comes and goes in this many seconds.
local FADE_SECONDS = 3

-- `rest` is each part's place while the crane stands where it was built.
type Crane = { entry: CFrame, size: RoomPlan.Size, rest: { [BasePart]: CFrame }, from: number }
type Hanging = { pivot: CFrame, offset: CFrame, phase: number }

local DungeonScenery = {}

local cranes: { [Instance]: Crane } = {}
local hanging: { [BasePart]: Hanging } = {}
local crowd: { BasePart }, places: { CFrame } = {}, {}
local connection: RBXScriptConnection? = nil

-- The sounds of the place.
local rng = Random.new()
local loops: { Sound } = {}
local due: { number } = {}
local air: Sfx.Air? = nil

local function addCrane(folder: Instance)
    local entry, deep = folder:GetAttribute("Entry"), folder:GetAttribute("Deep")
    if typeof(entry) ~= "CFrame" or type(deep) ~= "number" then
        return
    end
    local size = RoomPlan.size(deep == RoomPlan.size(true).deep)
    local rest: { [BasePart]: CFrame } = {}
    local function add(part: Instance)
        if part:IsA("BasePart") then
            rest[part] = part.CFrame
        end
    end
    for _, child in folder:GetChildren() do
        add(child)
    end
    folder.ChildAdded:Connect(add)
    cranes[folder] = { entry = entry, size = size, rest = rest, from = RoomPlan.craneAt(size, 0) }
end

local function addHanging(part: Instance)
    if not part:IsA("BasePart") then
        return
    end
    -- What hangs together swings together.
    local pivot = part:GetPivot()
    hanging[part] = {
        pivot = pivot,
        offset = pivot:ToObjectSpace(part.CFrame),
        phase = (pivot.Position.X * 0.7 + pivot.Position.Z * 1.3) % (math.pi * 2),
    }
end

local function swungBy(hung: Hanging, now: number): CFrame
    local way = now * math.pi * 2 / SWING_SECONDS + hung.phase
    return CFrame.Angles(math.sin(way) * SWING, 0, math.cos(way * 0.73) * SWING * 0.6)
end

local function move()
    local camera = workspace.CurrentCamera
    if camera == nil then
        return
    end
    local eye = camera.CFrame.Position
    -- (The server's clock, so that everybody sees the crane in the same place.)
    local now = workspace:GetServerTimeNow() % 100000
    table.clear(crowd)
    table.clear(places)
    for folder, crane in cranes do
        if folder.Parent == nil then
            cranes[folder] = nil
        elseif (crane.entry.Position - eye).Magnitude < SEEN then
            local along = RoomPlan.craneAt(crane.size, now) - crane.from
            local shift = crane.entry:VectorToWorldSpace(Vector3.new(0, 0, along))
            for part, rest in crane.rest do
                local hung = hanging[part]
                table.insert(crowd, part)
                if hung ~= nil then
                    table.insert(places, (hung.pivot + shift) * swungBy(hung, now) * hung.offset)
                else
                    table.insert(places, rest + shift)
                end
            end
        end
    end
    for part, hung in hanging do
        local parent = part.Parent
        if parent == nil then
            hanging[part] = nil
        elseif cranes[parent] == nil and (hung.pivot.Position - eye).Magnitude < SEEN then
            table.insert(crowd, part)
            table.insert(places, hung.pivot * swungBy(hung, now) * hung.offset)
        end
    end
    if #crowd > 0 then
        workspace:BulkMoveTo(crowd, places, Enum.BulkMoveMode.FireCFrameChanged)
    end
    -- What is heard from far off.
    local scape = air
    if scape ~= nil then
        for i, far in scape.far do
            if now >= due[i] then
                due[i] = now + far.every * rng:NextNumber(0.6, 1.4)
                local angle = rng:NextNumber(0, math.pi * 2)
                local way = Vector3.new(math.cos(angle), rng:NextNumber(-0.2, 0.3), math.sin(angle))
                SoundPlayer.play(far.sound, eye + way * far.away)
            end
        end
    end
end

local function silence()
    for _, loop in loops do
        TweenService:Create(loop, TweenInfo.new(FADE_SECONDS), { Volume = 0 }):Play()
        task.delay(FADE_SECONDS, function()
            loop:Destroy()
        end)
    end
    table.clear(loops)
    air = nil
end

-- Changes to the sounds of this place, or to none.
function DungeonScenery.hear(theme: RoomPlan.Theme?)
    silence()
    if theme == nil then
        if connection ~= nil then
            connection:Disconnect()
            connection = nil
        end
        return
    end
    local next = Sfx.dungeonAir[theme :: string]
    local now = workspace:GetServerTimeNow() % 100000
    for i, far in next.far do
        due[i] = now + far.every * rng:NextNumber(0.3, 1)
    end
    air = next
    for _, given in next.loops do
        local loop = SoundPlayer.loop(given.id, given.pitch, SoundService)
        local volume = given.volume * Recordings.gain(Sfx.numberOf(given.id))
        TweenService:Create(loop, TweenInfo.new(FADE_SECONDS), { Volume = volume }):Play()
        table.insert(loops, loop)
    end
    if connection == nil then
        connection = RunService.Heartbeat:Connect(move)
    end
end

function DungeonScenery.start()
    for _, folder in CollectionService:GetTagged("DungeonCrane") do
        addCrane(folder)
    end
    CollectionService:GetInstanceAddedSignal("DungeonCrane"):Connect(addCrane)
    for _, part in CollectionService:GetTagged("DungeonSwing") do
        addHanging(part)
    end
    CollectionService:GetInstanceAddedSignal("DungeonSwing"):Connect(addHanging)
end

return DungeonScenery
