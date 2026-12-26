--!strict

--[[
    The lost pieces of the expedition "Salvage Run": old technology half in the ground, only on
    the screen of the player who has the job, and only the ones their job asks for.

    A piece glints when you come near. The scanner marks it, and Echo feels it (tag
    "ExpeditionPiece"). Its place comes from Config/Expeditions; if something stands there it
    lies beside it. The server checks each one picked up (ExpeditionService).

    The pieces come from the kit "Expedition" (ReplicatedStorage.Art); blocks stand in for them
    until it is imported.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Expeditions = require(Shared:WaitForChild("Config"):WaitForChild("Expeditions"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local SoundPlayer = require(script.Parent.SoundPlayer)

local TAG = "ExpeditionPiece"
local KIT, PREFIX = "Expedition", "VV_EX_"
local LIGHT = Color3.fromHex("#7CF5DC")
local BRASS, IRON, STONE = Color3.fromHex("#A8793C"), Color3.fromHex("#3B3A38"), Color3.fromHex("#8D8778")
-- The four pieces there are, and how tall each is in the kit (studs), which says whether the
-- importer has scaled it.
local NAMES = { "Gear", "Lens", "Coil", "Tablet" }
local TALL: { [string]: number } = { Gear = 2.63, Lens = 2.47, Coil = 1.81, Tablet = 2.5 }
-- Studs: laid out this near, and put away this far off.
local LAID, GOES = 130, 170
-- A piece needs this much level ground round it (studs), and is looked for this far off its
-- place. The server allows for the last (ExpeditionService).
local ROOM, EVEN = 1.8, 0.6
local ELSEWHERE, WAYS = { 3, 5.5, 8 }, 8
-- Rays go down from this high to this deep, seen from its place.
local OVER, UNDER = 7, 6

type Piece = { spot: number, part: BasePart, folder: Folder, prompt: ProximityPrompt }

local ExpeditionPieces = {}

local laid: { [number]: Piece } = {}
-- Which job they belong to, so that yesterday's never lie among today's.
local laidFor = ""
local home: Folder? = nil

local function rootPosition(): Vector3?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root.Position else nil
end

local function rays(): RaycastParams
    local out: { Instance } = CollectionService:GetTagged("Enemy")
    for _, player in Players:GetPlayers() do
        if player.Character ~= nil then
            table.insert(out, player.Character)
        end
    end
    if home ~= nil then
        table.insert(out, home)
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = out
    params.IgnoreWater = true
    params.RespectCanCollide = true
    return params
end

-- The ground there, or nil if it isn't level, or something stands on it.
local function levelAt(at: Vector3, params: RaycastParams): Vector3?
    local middle: number? = nil
    for i = 0, 4 do
        local angle = i * math.pi / 2
        local far = if i == 0 then 0 else ROOM
        local from = at + Vector3.new(math.sin(angle) * far, OVER, math.cos(angle) * far)
        local hit = workspace:Raycast(from, Vector3.new(0, -(OVER + UNDER), 0), params)
        if hit == nil then
            return nil
        end
        local height = hit.Position.Y
        -- (Something as tall as a rock or a crate is no ground.)
        if math.abs(height - (middle or at.Y)) > (if middle == nil then 1.5 else EVEN) then
            return nil
        end
        middle = middle or height
    end
    return if middle ~= nil then Vector3.new(at.X, middle, at.Z) else nil
end

local function findRoom(at: Vector3): Vector3?
    local params = rays()
    local here = levelAt(at, params)
    if here ~= nil then
        return here
    end
    for _, far in ELSEWHERE do
        for way = 0, WAYS - 1 do
            local angle = way * 2 * math.pi / WAYS
            local there = levelAt(at + Vector3.new(math.sin(angle) * far, 0, math.cos(angle) * far), params)
            if there ~= nil then
                return there
            end
        end
    end
    -- No room anywhere: on its place after all, if the ground has reached this screen.
    local hit = workspace:Raycast(at + Vector3.yAxis * OVER, Vector3.new(0, -(OVER + UNDER), 0), params)
    return if hit ~= nil then hit.Position else nil
end

local function quiet(part: BasePart)
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
end

local function block(size: Vector3, at: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
    local part = Instance.new("Part")
    quiet(part)
    part.Size = size
    part.CFrame = at
    part.Color = color
    part.Material = material
    part.Parent = parent
    return part
end

local function fromKit(name: string, ground: CFrame, parent: Instance): BasePart?
    local art = ReplicatedStorage:FindFirstChild("Art")
    local kit = if art ~= nil then art:FindFirstChild(KIT) else nil
    local original = if kit ~= nil then kit:FindFirstChild(`{PREFIX}{name}`, true) else nil
    if kit == nil or original == nil or not original:IsA("BasePart") then
        return nil
    end
    local scale = TALL[name] / math.max(original.Size.Y, 0.001)
    if math.abs(scale - 1) < 0.02 then
        scale = 1
    end
    local function copy(from: BasePart): BasePart
        local part = from:Clone()
        quiet(part)
        part.Size *= scale
        -- The importer can bake a tilt into pivots: only where they are matters.
        part.CFrame = ground * CFrame.new(-from.PivotOffset.Position * scale)
        return part
    end
    local part = copy(original)
    part.Parent = parent
    local light = kit:FindFirstChild(`{PREFIX}{name}_Glow`, true)
    if light ~= nil and light:IsA("BasePart") then
        local glow = copy(light)
        glow.Name = "Glow"
        glow.Material = Enum.Material.Neon
        glow.Color = LIGHT
        glow.CastShadow = false
        glow.Parent = part
    end
    return part
end

-- Until the kit is there: a tilted housing with a crack of light in it.
local function fromBlocks(name: string, ground: CFrame, parent: Instance): BasePart
    local metal = Enum.Material.Metal
    local tilted = ground * CFrame.new(0, 0.5, 0) * CFrame.Angles(math.rad(24), 0, math.rad(14))
    local main: Part
    if name == "Gear" then
        main = block(Vector3.new(2, 2, 0.6), tilted, BRASS, metal, parent)
        for i = 0, 5 do
            local round = tilted * CFrame.Angles(0, 0, math.rad(i * 60))
            block(Vector3.new(0.55, 0.6, 0.55), round * CFrame.new(0, 1.2, 0), BRASS, metal, main)
        end
    elseif name == "Lens" then
        main = block(Vector3.new(1.9, 2.4, 0.4), tilted, BRASS, metal, parent)
        block(Vector3.new(2.2, 0.4, 0.6), tilted * CFrame.new(0, 1.2, 0), IRON, metal, main)
    elseif name == "Coil" then
        main = block(Vector3.new(2.4, 1.1, 1.1), tilted, BRASS, metal, parent)
        for _, side in { -1.2, 1.2 } do
            block(Vector3.new(0.35, 1.5, 1.5), tilted * CFrame.new(side, 0, 0), IRON, metal, main)
        end
    else
        main = block(Vector3.new(1.8, 2.6, 0.45), tilted, STONE, Enum.Material.Slate, parent)
        block(Vector3.new(2, 0.3, 0.6), tilted * CFrame.new(0, -0.9, 0), BRASS, metal, main)
    end
    local glow = block(
        Vector3.new(0.5, 0.9, 0.2),
        tilted * CFrame.new(0, 0.1, -main.Size.Z / 2) * CFrame.Angles(0, 0, math.rad(20)),
        LIGHT,
        Enum.Material.Neon,
        main
    )
    glow.Name = "Glow"
    glow.CastShadow = false
    return main
end

local function glint(part: BasePart, at: Vector3)
    local here = Instance.new("Attachment")
    here.Parent = part
    here.WorldPosition = at + Vector3.yAxis * 1.4
    local lamp = Instance.new("PointLight")
    lamp.Color = LIGHT
    lamp.Range = 9
    lamp.Brightness = 1.4
    lamp.Shadows = false
    lamp.Parent = here
    local spark = Instance.new("ParticleEmitter")
    spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    spark.Color = ColorSequence.new(LIGHT)
    spark.LightEmission = 1
    spark.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.3, 0.7),
        NumberSequenceKeypoint.new(1, 0),
    })
    spark.Lifetime = NumberRange.new(0.8, 1.4)
    spark.Speed = NumberRange.new(0.4, 1.1)
    spark.SpreadAngle = Vector2.new(40, 40)
    spark.Rate = 2.2
    spark.Parent = here
end

local function lay(spot: number, at: Vector3, remote: RemoteEvent): Piece?
    local ground = findRoom(at)
    if ground == nil then
        return nil
    end
    local folder = Instance.new("Folder")
    folder.Name = `Piece {spot}`
    local name = NAMES[(spot - 1) % #NAMES + 1]
    local frame = CFrame.new(ground) * CFrame.Angles(0, math.rad(spot * 101), 0)
    local part = fromKit(name, frame, folder) or fromBlocks(name, frame, folder)
    part.Name = "Piece"
    glint(part, ground)
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = "Pick up"
    prompt.ObjectText = "Lost piece"
    prompt.HoldDuration = 0.4
    prompt.MaxActivationDistance = Expeditions.PieceReach
    prompt.RequiresLineOfSight = false
    prompt.Triggered:Connect(function()
        remote:FireServer("Spot", "Salvage", spot)
    end)
    prompt.Parent = part
    folder.Parent = home
    CollectionService:AddTag(part, TAG)
    return { spot = spot, part = part, folder = folder, prompt = prompt }
end

-- It comes out of the ground, turns once in the light, and is gone.
local function pickUp(piece: Piece)
    local part = piece.part
    CollectionService:RemoveTag(part, TAG)
    piece.prompt:Destroy()
    SoundPlayer.play(Sfx.sanctuary.shimmer, part, 0.5, 1.15)
    local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local start, lift = part.CFrame, Vector3.yAxis * 2.6
    local moving: { BasePart } = { part }
    for _, inner in part:GetDescendants() do
        if inner:IsA("BasePart") then
            table.insert(moving, inner)
        end
    end
    for _, each in moving do
        local offset = start:ToObjectSpace(each.CFrame)
        local goal = CFrame.new(start.Position + lift) * CFrame.Angles(0, math.rad(170), 0) * start.Rotation * offset
        TweenService:Create(each, info, { CFrame = goal }):Play()
        TweenService:Create(each, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6), {
            Transparency = 1,
        }):Play()
    end
    task.delay(1.05, function()
        piece.folder:Destroy()
    end)
end

local function update(remote: RemoteEvent)
    local view = ExpeditionDay.view("Salvage")
    local from = rootPosition()
    local isOn = view ~= nil and (view.status == "Taken" or view.status == "Ready")
    local set = if view ~= nil and isOn then Expeditions.spotsOf(view.job) else nil
    local job = if view ~= nil and isOn then `{view.job.id} {view.day}` else ""
    for spot, piece in laid do
        local away = if from ~= nil then (piece.part.Position - from).Magnitude else 0
        if job ~= laidFor or away > GOES then
            laid[spot] = nil
            piece.folder:Destroy()
        elseif not ExpeditionDay.isOpen("Salvage", spot) then
            laid[spot] = nil
            pickUp(piece)
        end
    end
    laidFor = job
    if set == nil or from == nil then
        return
    end
    for spot, place in set.spots do
        local at = Vector3.new(set.x + place.x, set.y, set.z + place.z)
        if laid[spot] == nil and (at - from).Magnitude < LAID and ExpeditionDay.isOpen("Salvage", spot) then
            laid[spot] = lay(spot, at, remote) :: any
        end
    end
end

function ExpeditionPieces.start(remote: RemoteEvent)
    local folder = Instance.new("Folder")
    folder.Name = "ExpeditionPieces"
    folder.Parent = workspace
    home = folder
    task.spawn(function()
        while true do
            task.wait(0.25)
            update(remote)
        end
    end)
end

return ExpeditionPieces
