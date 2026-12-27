--!strict

--[[
    What a boss's twist looks like on this screen (server DungeonTwists): fire on the floor, the
    armour that closes over it, the stones that run out from where it landed, and what it called
    bursting.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))
local Twists = require(Shared:WaitForChild("Dungeon"):WaitForChild("Twists"))

local DungeonFx = require(script.Parent.DungeonFx)
local EnemyFxController = require(script.Parent.EnemyFxController)
local SoundPlayer = require(script.Parent.SoundPlayer)

local EMBER = Color3.fromHex("#FF8A3A")
local COAL = Color3.fromHex("#5A2A16")
local STONE = Color3.fromHex("#6E675B")
local BRASS = Color3.fromHex("#D9B056")
-- The glowing slabs of a patch of fire: this many, thin, one a little over the other.
local SLABS = 3
-- The ring of stones that runs out: how many, how high they stand and how deep.
local RING_STONES, RING_HIGH, RING_DEEP = 32, 2.4, 1.8

local DungeonTwistFx = {}

local function block(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
    part.Material = material
    part.Color = color
    part.Size = size
    part.CFrame = at
    part.Parent = workspace
    return part
end

-- Hot slabs in the floor with flames over them, for so many seconds.
local function fire(at: Vector3, radius: number, seconds: number)
    DungeonFx.flames(at, radius, seconds)
    for i = 1, SLABS do
        local side = radius * (1.75 - 0.3 * i)
        local turn = CFrame.Angles(0, math.random() * math.pi, 0)
        local size = Vector3.new(side, 0.1, side * 0.8)
        local place = CFrame.new(at + Vector3.yAxis * (0.03 * i)) * turn
        local slab = block("Coals", size, place, COAL, Enum.Material.CrackedLava)
        task.delay(math.max(0, seconds - 0.6), function()
            TweenService:Create(slab, TweenInfo.new(0.7), { Transparency = 1 }):Play()
            task.wait(0.75)
            slab:Destroy()
        end)
    end
end

local function armour(model: Model, isClosed: boolean)
    local there = model:FindFirstChild("Armour")
    if there ~= nil then
        there:Destroy()
    end
    if not isClosed then
        return
    end
    local shell = Instance.new("Highlight")
    shell.Name = "Armour"
    shell.FillColor = BRASS
    shell.FillTransparency = 0.45
    shell.OutlineColor = BRASS
    shell.OutlineTransparency = 0.1
    shell.DepthMode = Enum.HighlightDepthMode.Occluded
    shell.Parent = model
    if model.PrimaryPart ~= nil then
        SoundPlayer.play(Sfx.dungeon.closes, model.PrimaryPart)
    end
end

-- Stones stand up out of the floor in a ring that runs outwards. They are where the blow is.
local function quake(at: Vector3, radius: number)
    -- The server runs its own ring, and what you do reaches it a little later.
    task.wait(math.max(0, Twists.Quake.after - Players.LocalPlayer:GetNetworkPing()))
    SoundPlayer.play(Sfx.dungeon.quake, at)
    EnemyFxController.shake(0.3, 0.8)
    local stones: { Part } = {}
    local tall: { number } = {}
    for i = 1, RING_STONES do
        stones[i] = block("Quake", Vector3.one, CFrame.new(at), STONE, Enum.Material.Slate)
        tall[i] = RING_HIGH * (0.75 + 0.5 * math.random())
    end
    local began = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.Heartbeat:Connect(function()
        local out = Twists.ringAt(radius, os.clock() - began)
        if out == nil then
            connection:Disconnect()
            for _, stone in stones do
                TweenService
                    :Create(stone, TweenInfo.new(0.35), { Position = stone.Position - Vector3.yAxis * RING_HIGH })
                    :Play()
            end
            task.delay(0.4, function()
                for _, stone in stones do
                    stone:Destroy()
                end
            end)
            return
        end
        local wide = 2 * math.pi * out / RING_STONES * 0.94
        for i, stone in stones do
            local angle = (i - 1) / RING_STONES * math.pi * 2
            stone.Size = Vector3.new(wide, tall[i], RING_DEEP)
            stone.CFrame = CFrame.new(at) * CFrame.Angles(0, angle, 0) * CFrame.new(0, tall[i] * 0.35, -out)
        end
    end)
end

function DungeonTwistFx.show(what: unknown, a: unknown, b: unknown, c: unknown)
    if what == "Fire" and type(a) == "table" and type(b) == "number" and type(c) == "number" then
        for i, spot in a :: { unknown } do
            if typeof(spot) == "Vector3" then
                fire(spot, b, c)
                if i == 1 then
                    SoundPlayer.play(Sfx.dungeon.burns, spot)
                end
            end
        end
    elseif what == "Plates" and typeof(a) == "Instance" and a:IsA("Model") then
        armour(a, b == true)
    elseif what == "Breaks" and typeof(a) == "Vector3" and type(b) == "number" then
        SoundPlayer.play(Sfx.dungeon.breaks, a)
        EnemyFxController.shake(0.5, 0.35)
        DungeonFx.sparks(a, BRASS, 40)
        EnemyFxController.dust(a, 14, 24, b)
    elseif what == "Quake" and typeof(a) == "Vector3" and type(b) == "number" then
        quake(a, b)
    elseif what == "Fuse" and typeof(a) == "Vector3" and type(b) == "number" and type(c) == "number" then
        EnemyFxController.slamWarning(a, b, c)
        SoundPlayer.play(Sfx.dungeon.heats, a)
    elseif what == "Blast" and typeof(a) == "Vector3" and type(b) == "number" then
        SoundPlayer.play(Sfx.dungeon.burst, a)
        EnemyFxController.shake(0.35, 0.3)
        EnemyFxController.dust(a, 16, 26, 2)
        DungeonFx.sparks(a + Vector3.yAxis * 2, EMBER, 45)
    end
end

return DungeonTwistFx
