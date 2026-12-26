--!strict

--[[
    The moment the Guardian gives his daily gift, about seven seconds: he bends his head to look
    at you, his Core brightens, and one drop of its light falls all the way down him into the
    bowl. What was in the light rises out of it and comes to you.

    Only this player sees it. It moves the real Guardian's head on this screen, and puts it back
    exactly as it was. Skipping it gives the gift at once.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianGift = require(Shared:WaitForChild("Restoration"):WaitForChild("GuardianGift"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local Cinematic = require(script.Parent.Cinematic)
local Look = require(script.Parent.Look)
local SoundPlayer = require(script.Parent.SoundPlayer)

export type Place = {
    guardian: Model,
    -- The point in front of his Core the light leaves from, and where things lie in the bowl.
    core: Vector3,
    hollow: Vector3,
    glow: BasePart?,
}

local LIGHT, DEEP = Color3.fromHex("#7CF5DC"), Color3.fromHex("#12A89A")
local BOWS = math.rad(13)
-- When (seconds): the drop leaves the Core, lands, and the camera goes home.
local LEAVES, LANDS, HOME, ENDS = 2.5, 4.1, 6.2, 7.1
-- And when it cuts from his face to the player's side: the drop has just let go.
local CUTS = 2.8
local BOW_IN, BOW_OUT = 2, 1.6
-- His gifts rise out of the bowl one after another, and take this long to reach you.
local APART, RISES, FLIES = 0.16, 0.55, 0.6

local GuardianGiftScene = {}

local function smooth(t: number): number
    local u = math.clamp(t, 0, 1)
    return u * u * (3 - 2 * u)
end

type Turned = { part: BasePart, start: CFrame, hinge: CFrame }

-- What turns with his head, as it stands now.
local function head(guardian: Model): { Turned }
    local turned: { Turned } = {}
    for _, part in guardian:GetDescendants() do
        local pivot = if part:IsA("BasePart") then part:GetAttribute("AwakenedPivot") else nil
        if part:IsA("BasePart") and typeof(pivot) == "Vector3" then
            table.insert(turned, { part = part, start = part.CFrame, hinge = CFrame.new(pivot) })
        end
    end
    return turned
end

local function bow(turned: { Turned }, share: number)
    for _, each in turned do
        each.part.CFrame = each.hinge * CFrame.Angles(BOWS * share, 0, 0) * each.hinge:Inverse() * each.start
    end
end

local function lampAt(position: Vector3, range: number, folder: Instance): (Part, PointLight)
    local holder = Instance.new("Part")
    holder.Name = "Light"
    holder.Size = Vector3.new(0.6, 1.1, 0.6)
    holder.Anchored = true
    holder.CanCollide, holder.CanTouch, holder.CanQuery = false, false, false
    holder.CastShadow = false
    holder.Transparency = 1
    holder.Position = position
    holder.Parent = folder
    local lamp = Instance.new("PointLight")
    lamp.Color = LIGHT
    lamp.Range = range
    lamp.Brightness = 0
    lamp.Shadows = false
    lamp.Parent = holder
    return holder, lamp
end

local function sparks(parent: Instance, size: number): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    emitter.Color = ColorSequence.new(LIGHT, DEEP)
    emitter.LightEmission = 1
    emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
    emitter.Lifetime = NumberRange.new(0.5, 1.1)
    emitter.Speed = NumberRange.new(1, 3)
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Rate = 0
    emitter.Parent = parent
    return emitter
end

-- The falling drop: a bright grain, pointed where it goes, with a tail of light behind it.
local function buildDrop(at: Vector3, folder: Instance): (Part, ParticleEmitter)
    local drop, lamp = lampAt(at, 26, folder)
    drop.Name = "Drop"
    drop.Material = Enum.Material.Neon
    drop.Color = LIGHT
    drop.Transparency = 0
    lamp.Brightness = 3
    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType = Enum.MeshType.Sphere
    mesh.Scale = Vector3.new(1, 1.7, 1)
    mesh.Parent = drop
    local above, below = Instance.new("Attachment"), Instance.new("Attachment")
    above.Position, below.Position = Vector3.new(0, 0.6, 0.3), Vector3.new(0, 0.6, -0.3)
    above.Parent, below.Parent = drop, drop
    local tail = Instance.new("Trail")
    tail.Attachment0, tail.Attachment1 = above, below
    tail.Color = ColorSequence.new(LIGHT, DEEP)
    tail.Transparency = NumberSequence.new(0.25, 1)
    tail.WidthScale = NumberSequence.new(1, 0)
    tail.LightEmission = 1
    tail.FaceCamera = true
    tail.Lifetime = 0.45
    tail.Parent = drop
    local dust = sparks(drop, 0.7)
    dust.Rate = 26
    return drop, dust
end

-- One thing out of the bowl: its picture and how many, in the light.
local function buildThing(id: Items.ItemId, amount: number, at: Vector3, folder: Instance): Part
    local holder = lampAt(at, 7, folder)
    local icon: UiArt.SpriteName? = UiArt.iconOf(id)
    local board = Instance.new("BillboardGui")
    board.Name = "Thing"
    board.Size = UDim2.fromScale(1.5, 1.5)
    board.LightInfluence = 0
    board.AlwaysOnTop = false
    board.Parent = holder
    if icon ~= nil then
        local picture = Look.icon(board, icon, 0)
        picture.Size = UDim2.fromScale(1, 1)
    end
    local count = Instance.new("BillboardGui")
    count.Name = "Count"
    count.Size = UDim2.fromOffset(90, 30)
    count.StudsOffset = Vector3.new(0, -1, 0)
    count.LightInfluence = 0
    count.Parent = holder
    Look.floating(count, `+{amount}`, 22, Look.Light)
    return holder
end

local function chest(): Vector3?
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return if root ~= nil and root:IsA("BasePart") then root.Position else nil
end

--[[
    Plays it, and calls `give` once: as the light lands, or as soon as it is skipped. Comes back
    when the camera is the player's again. False if another scene is playing: nothing happened.
]]
function GuardianGiftScene.play(place: Place, gift: GuardianGift.Gift, give: () -> ()): boolean
    local me = chest()
    local shot = if me ~= nil then Cinematic.begin() else nil
    if shot == nil or me == nil then
        return false
    end
    local home = shot.camera.CFrame
    local core, hollow = place.core, place.hollow
    local folder = Instance.new("Folder")
    folder.Name = "GuardianGift"
    folder.Parent = workspace

    local turned = head(place.guardian)
    local crown = if #turned > 0 then turned[1].hinge.Position + Vector3.yAxis * 6 else core + Vector3.yAxis * 18
    local coreHolder, coreLamp = lampAt(core, 34, folder)
    local bowlHolder, bowlLamp = lampAt(hollow, 14, folder)
    local splash = sparks(bowlHolder, 0.6)
    splash.Speed = NumberRange.new(5, 11)
    splash.SpreadAngle = Vector2.new(38, 38)
    splash.EmissionDirection = Enum.NormalId.Top
    splash.Acceleration = Vector3.new(0, -20, 0)

    -- Which side of the bowl the player stands on: the camera takes the other one, near enough
    -- that the Core's repair post is behind it.
    local side = if me.X >= hollow.X then -1 else 1
    local low = Vector3.new(hollow.X + side * 7, hollow.Y + 1.2, hollow.Z + 7.5)
    local near = Vector3.new(hollow.X + side * 6.8, hollow.Y + 3.4, hollow.Z + 5.6)

    -- His gifts rise side by side as the camera sees them.
    local toward = Vector3.new(hollow.X - near.X, 0, hollow.Z - near.Z)
    local along = toward.Unit:Cross(Vector3.yAxis)

    local drop: Part? = nil
    local dust: ParticleEmitter? = nil
    local landed = false
    local things: { { holder: Part, at: number, from: Vector3 } } = {}

    local function dropAt(t: number): Vector3
        -- It lets go slowly and falls faster and faster; out over the bowl in its first third.
        local fallen = math.clamp((t - LEAVES) / (LANDS - LEAVES), 0, 1)
        local out = smooth(fallen * 3)
        return Vector3.new(
            core.X + (hollow.X - core.X) * out,
            core.Y + (hollow.Y - core.Y) * fallen ^ 2,
            core.Z + (hollow.Z - core.Z) * out
        )
    end

    local started = os.clock()
    local function step()
        local t = os.clock() - started
        bow(turned, smooth(t / BOW_IN) - smooth((t - HOME + 0.6) / BOW_OUT))
        coreLamp.Brightness = 5 * smooth((t - 1.2) / 1) * (1 - 0.75 * smooth((t - LEAVES) / 1.6))
        if t >= LEAVES and drop == nil and not landed then
            drop, dust = buildDrop(core, folder)
            SoundPlayer.play(Sfx.sanctuary.stair, core, 1, 0.75)
        end
        if drop ~= nil and not landed then
            drop.Position = dropAt(t)
        end
        if t >= LANDS and not landed then
            landed = true
            if drop ~= nil and dust ~= nil then
                dust.Rate = 0
                drop.Transparency = 1
            end
            splash:Emit(34)
            SoundPlayer.play(Sfx.sanctuary.note, hollow, 0.9, 1)
            SoundPlayer.play(Sfx.sanctuary.shimmer, hollow, 0.6, 1)
            give()
            local count = 0
            for _, id: Items.ItemId in Items.order do
                local amount: number? = gift.items[id]
                if amount ~= nil then
                    local holder = buildThing(id, amount, hollow, folder)
                    table.insert(things, { holder = holder, at = LANDS + 0.15 + count * APART, from = hollow })
                    count += 1
                end
            end
        end
        if landed then
            bowlLamp.Brightness = 4 * (1 - 0.6 * smooth((t - LANDS) / 2.2))
            local to = chest() or me
            for i, thing in things do
                -- Up out of the bowl beside the others, wait for a breath, then to the player.
                local spread = (i - (#things + 1) / 2) * 1.5
                local up = smooth((t - thing.at) / RISES)
                local fly = smooth((t - thing.at - RISES - 0.7) / FLIES)
                local over = thing.from + along * spread * up + Vector3.yAxis * 1.9 * up
                thing.holder.Position = over:Lerp(to, fly * fly)
                for _, board in thing.holder:GetChildren() do
                    if board:IsA("BillboardGui") then
                        board.Enabled = up > 0.05 and fly < 0.96
                    end
                end
            end
        end
    end
    local moving = RunService.RenderStepped:Connect(step)

    SoundPlayer.play(Sfx.guardian.grind, crown, 0.45, 1)
    shot:caption(gift.line)
    shot:follow(function(t: number): CFrame
        if t < CUTS then
            -- High in front of him, slowly nearer, as he bends his head.
            local eye = core + Vector3.new(side * (22 - 2 * t), -9 - t, 56 - 3.5 * t)
            return CFrame.lookAt(eye, crown - Vector3.yAxis * 9)
        end
        -- Beside the player, from his chest down to the bowl, a little behind the drop.
        local down = math.clamp((t - LEAVES - 0.1) / (LANDS - LEAVES), 0, 1)
        local eye = low:Lerp(near, smooth((t - LEAVES) / (LANDS - LEAVES + 0.4)))
        local look = core:Lerp(hollow + Vector3.yAxis * 1.1, smooth(down ^ 1.6))
        return CFrame.lookAt(eye, look)
    end)
    local ok = shot:wait(HOME)
    if ok then
        shot:caption(nil)
        shot:tween(home, ENDS - HOME)
        ok = shot:wait(ENDS - HOME)
    end

    moving:Disconnect()
    if not landed then
        give()
    end
    shot:finish()
    -- (Skipped, nothing may be left hanging in the air.)
    for _, thing in things do
        thing.holder:Destroy()
    end
    if drop ~= nil then
        drop:Destroy()
    end
    -- The head goes on back up if the scene ended before it was.
    task.spawn(function()
        local from = os.clock() - started
        local share = smooth(from / BOW_IN) - smooth((from - HOME + 0.6) / BOW_OUT)
        local since = os.clock()
        while share > 0 do
            local left = 1 - smooth((os.clock() - since) / 0.9)
            bow(turned, share * left)
            if left <= 0 then
                break
            end
            task.wait()
        end
        bow(turned, 0)
    end)
    for _, lamp in { coreLamp, bowlLamp } do
        TweenService:Create(lamp, TweenInfo.new(0.8), { Brightness = 0 }):Play()
    end
    task.delay(1.2, function()
        coreHolder:Destroy()
        folder:Destroy()
    end)
    return true
end

return GuardianGiftScene
