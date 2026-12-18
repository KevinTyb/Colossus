--!strict

--[[
    Draws this player's XP orbs. When an enemy falls, its orbs burst out and settle
    on the ground, bobbing and glowing. Walk within range and they fly to you; each
    one that arrives asks the server to collect it, and a "+XP" number pops up.
    Only you see your own orbs.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local XpOrbs = require(Shared:WaitForChild("Combat"):WaitForChild("XpOrbs"))

local XpSounds = require(script.Parent.XpSounds)

-- Warm gold: XP is the player's own progress, not ancient (teal) energy.
local GOLD = Color3.fromHex("#FFC94D")
local INK = Color3.fromHex("#2B2A33")
local FLY_SPEED = 40
local LIFETIME = XpOrbs.LifetimeSeconds - 5

type LiveOrb = {
    id: number,
    value: number,
    part: BasePart,
    rest: Vector3,
    phase: number,
    flying: boolean,
    speed: number,
    bornAt: number,
}

local XpOrbController = {}

local orbs: { [number]: LiveOrb } = {}
local collectRemote: RemoteEvent? = nil
local folder: Folder? = nil

local function rootPart(): BasePart?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root ~= nil and root:IsA("BasePart") then
        return root
    end
    return nil
end

local function groundBelow(position: Vector3): Vector3
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local exclude: { Instance } = {}
    if folder ~= nil then
        table.insert(exclude, folder)
    end
    if Players.LocalPlayer.Character ~= nil then
        table.insert(exclude, Players.LocalPlayer.Character :: Model)
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies ~= nil then
        table.insert(exclude, enemies)
    end
    params.FilterDescendantsInstances = exclude
    params.RespectCanCollide = true
    local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
    return if hit ~= nil then hit.Position else position
end

local function popText(position: Vector3, value: number)
    local anchor = Instance.new("Part")
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanQuery = false
    anchor.CanTouch = false
    anchor.Transparency = 1
    anchor.Size = Vector3.one * 0.1
    anchor.CFrame = CFrame.new(position)
    anchor.Parent = folder
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.fromOffset(90, 28)
    billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = anchor
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.FredokaOne
    label.TextSize = 20
    label.TextColor3 = GOLD
    label.TextStrokeColor3 = INK
    label.TextStrokeTransparency = 0
    label.Text = `+{value} XP`
    label.Parent = billboard
    TweenService:Create(billboard, TweenInfo.new(0.7), { StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0) }):Play()
    TweenService:Create(label, TweenInfo.new(0.7), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
    task.delay(0.75, function()
        anchor:Destroy()
    end)
end

local function spawnOrb(payload: Remotes.XpOrbPayload)
    local origin = Vector3.new(payload.x, payload.y, payload.z)
    local size = 0.5 + math.min(payload.value, 20) * 0.04
    local part = Instance.new("Part")
    part.Name = "XpOrb"
    part.Shape = Enum.PartType.Ball
    part.Material = Enum.Material.Neon
    part.Color = GOLD
    part.Size = Vector3.one * size
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.CFrame = CFrame.new(origin)
    local light = Instance.new("PointLight")
    light.Color = GOLD
    light.Range = 5
    light.Brightness = 1
    light.Parent = part
    part.Parent = folder

    -- Burst outwards, then settle just above the ground.
    local angle = math.random() * math.pi * 2
    local reach = 2 + math.random() * 3
    local landing = groundBelow(origin + Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach))
    local rest = landing + Vector3.new(0, 1.2, 0)
    local peak = (origin + rest) / 2 + Vector3.new(0, 3, 0)
    local up = TweenService:Create(part, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        CFrame = CFrame.new(peak),
    })
    up:Play()
    up.Completed:Once(function()
        local orb = orbs[payload.id]
        if orb ~= nil and not orb.flying then
            TweenService:Create(part, TweenInfo.new(0.3, Enum.EasingStyle.Bounce), { CFrame = CFrame.new(rest) }):Play()
        end
    end)

    orbs[payload.id] = {
        id = payload.id,
        value = payload.value,
        part = part,
        rest = rest,
        phase = math.random() * math.pi * 2,
        flying = false,
        speed = FLY_SPEED * 0.4,
        bornAt = os.clock(),
    }
end

local function update(dt: number)
    local root = rootPart()
    local now = os.clock()
    for id, orb in orbs do
        local age = now - orb.bornAt
        if age > LIFETIME then
            orb.part:Destroy()
            orbs[id] = nil
        elseif orb.flying and root ~= nil then
            -- Speeds up as it flies, so it never trails behind a sprinting player.
            orb.speed = math.min(orb.speed + 120 * dt, FLY_SPEED * 2)
            local target = root.Position
            local offset = target - orb.part.Position
            if offset.Magnitude < 1.5 then
                orbs[id] = nil
                orb.part:Destroy()
                popText(target, orb.value)
                XpSounds.orbCollected()
                if collectRemote ~= nil then
                    collectRemote:FireServer(id)
                end
            else
                local step = math.min(offset.Magnitude, orb.speed * dt)
                orb.part.CFrame = CFrame.new(orb.part.Position + offset.Unit * step)
            end
        elseif age > 0.55 then
            -- Resting: bob gently and wait for the player.
            orb.phase += dt * 3
            orb.part.CFrame = CFrame.new(orb.rest + Vector3.new(0, math.sin(orb.phase) * 0.25, 0))
            if root ~= nil and (root.Position - orb.rest).Magnitude <= XpOrbs.MagnetRange then
                orb.flying = true
            end
        end
    end
end

function XpOrbController.start(remotes: Folder)
    local created = Instance.new("Folder")
    created.Name = "XpOrbs"
    created.Parent = workspace
    folder = created
    collectRemote = remotes:WaitForChild(Remotes.CollectXpOrb) :: RemoteEvent

    local dropped = remotes:WaitForChild(Remotes.XpOrbsDropped) :: RemoteEvent
    dropped.OnClientEvent:Connect(function(list: any)
        if type(list) ~= "table" then
            return
        end
        for _, payload in list do
            if
                type(payload) == "table"
                and type(payload.id) == "number"
                and type(payload.value) == "number"
                and type(payload.x) == "number"
                and type(payload.y) == "number"
                and type(payload.z) == "number"
            then
                spawnOrb(payload :: Remotes.XpOrbPayload)
            end
        end
    end)
    RunService.Heartbeat:Connect(update)
end

return XpOrbController
