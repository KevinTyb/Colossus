--!strict

--[[
    Your own sword on a page of a menu, lying on its side and turning slowly, in the colour the
    page is about (Config/BladeColours; nil for the colour it has now). It is a copy of the one
    you carry, so it shows your tier and how far you have come. Without a sword the page shows
    the colours themselves.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BladeColours = require(Shared:WaitForChild("Config"):WaitForChild("BladeColours"))

local Look = require(script.Parent.Look)

type Colour = BladeColours.Colour
type Piece = { part: BasePart, from: CFrame }

local SWORD_NAME = "EngineeringGauntlet"
local FIELD_OF_VIEW = 24
-- How it lies: tilted a little, with room at both ends (and for the pommel behind the grip). It turns round once in so many seconds.
local TILT, ROOM, TURN_SECONDS = math.rad(7), 1.36, 9
-- On a page nothing glows, so the aura is a little stronger than in the hand.
local SPIRAL_CLEAR = 0.25

local BladeView = {}

local function paint(model: Model, colour: Colour)
    local aura, glow, second = Color3.fromHex(colour.aura), Color3.fromHex(colour.glow), Color3.fromHex(colour.second)
    for _, part in model:GetChildren() do
        if not part:IsA("BasePart") then
            continue
        end
        local name = part.Name
        if name == "Seams" or (string.sub(name, 1, 3) == "Gem" and part.Material == Enum.Material.Neon) then
            part.Color = glow
        elseif name == "Aura" or name == "AuraSpiral" or name == "AwakenedEdge" then
            part.Color = aura
        elseif name == "AuraSpiralDark" then
            part.Color = second
        end
    end
end

-- A copy of the sword you carry, without what only works in the world, and how long it is.
local function copy(): (Model?, { Piece }, number)
    local pieces: { Piece } = {}
    local character = Players.LocalPlayer.Character
    local sword = if character ~= nil then character:FindFirstChild(SWORD_NAME) else nil
    if sword == nil or not sword:IsA("Model") or sword:GetAttribute("Style") ~= "Sword" then
        return nil, pieces, 0
    end
    local model = sword:Clone()
    local grip, tip = model:FindFirstChild("Grip"), model:FindFirstChild("AuraTip")
    if grip == nil or not grip:IsA("BasePart") then
        model:Destroy()
        return nil, pieces, 0
    end
    local length = 4.5
    if tip ~= nil and tip:IsA("BasePart") then
        length = (tip.Position - grip.Position).Magnitude
    end
    local hold = grip.CFrame
    for _, thing in model:GetDescendants() do
        if thing:IsA("BasePart") then
            thing.Anchored = true
            if thing.Name == "AuraSpiral" then
                thing.Transparency = math.min(thing.Transparency, SPIRAL_CLEAR)
            end
            table.insert(pieces, { part = thing, from = hold:ToObjectSpace(thing.CFrame) })
        elseif thing:IsA("JointInstance") or thing:IsA("WeldConstraint") or thing:IsA("ParticleEmitter") then
            thing:Destroy()
        end
    end
    return model, pieces, length
end

-- The colours side by side, for a player who has no sword yet.
local function strip(parent: Frame, colour: Colour?)
    local bar = Instance.new("Frame")
    bar.Name = "Strip"
    bar.AnchorPoint = Vector2.new(0.5, 0.5)
    bar.Position = UDim2.fromScale(0.5, 0.5)
    bar.Size = UDim2.new(0.9, 0, 0, 10)
    bar.BorderSizePixel = 0
    bar.BackgroundColor3 = Color3.new(1, 1, 1)
    local shades = Instance.new("UIGradient")
    shades.Color = if colour ~= nil
        then ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex(colour.second)),
            ColorSequenceKeypoint.new(0.45, Color3.fromHex(colour.aura)),
            ColorSequenceKeypoint.new(1, Color3.fromHex(colour.glow)),
        })
        else ColorSequence.new(Look.Brass)
    shades.Parent = bar
    bar.Parent = parent
end

-- Fills `parent`, which is so many pixels wide and high.
function BladeView.fill(parent: Frame, wide: number, high: number, colour: Colour?)
    local model, pieces, length = copy()
    if model == nil then
        strip(parent, colour)
        return
    end
    if colour ~= nil then
        paint(model, colour)
    end
    local view = Instance.new("ViewportFrame")
    view.Name = "Blade"
    view.BackgroundTransparency = 1
    view.Size = UDim2.fromScale(1, 1)
    view.Ambient = Color3.fromHex("#9A948A")
    view.LightColor = Color3.fromHex("#FFF1D6")
    view.LightDirection = Vector3.new(-0.4, -1, -0.6)
    local camera = Instance.new("Camera")
    camera.FieldOfView = FIELD_OF_VIEW
    -- Far enough back for its whole length.
    local sideways = math.tan(math.rad(FIELD_OF_VIEW / 2)) * math.max(wide, 1) / math.max(high, 1)
    camera.CFrame = CFrame.new(0, 0, length * ROOM / 2 / sideways)
    camera.Parent = view
    view.CurrentCamera = camera
    model.Parent = view

    -- The blade runs from the grip along -Z: point that to the right, with its middle in the middle.
    local lying = CFrame.Angles(0, 0, TILT) * CFrame.Angles(0, -math.pi / 2, 0)
    local function place(angle: number)
        local at = lying * CFrame.new(0, 0, length * 0.41) * CFrame.Angles(0, 0, angle)
        for _, piece in pieces do
            piece.part.CFrame = at * piece.from
        end
    end
    local began = os.clock()
    place(0)
    local turning = RunService.RenderStepped:Connect(function()
        place((os.clock() - began) / TURN_SECONDS * math.pi * 2)
    end)
    view.Destroying:Connect(function()
        turning:Disconnect()
    end)
    view.Parent = parent
end

return BladeView
