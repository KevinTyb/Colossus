--!strict

--[[
    The Restorer's Blade aura (SwordMesh, SwordConfig). The red spiral always turns
    round the blade. Every two levels it grows a stage: brighter, and climbing further
    up the blade from the guard (its mesh is stretched along the blade and slid toward
    the guard), with a faint haze round the blade from stage 3. Changes ease in over a
    few seconds rather than jumping. Charging an attack spins it up.

    At the top level, after the blade has awakened (flag SeenBladeAwakening, or the sword's
    AuraFused attribute for other players), a dark copy of the spiral turns the other
    way through the red one. The awakening cutscene drives that fusion in by hand with
    setSurge and setFuse. (A sword with another look has other colours: its attributes
    AuraColor and SecondColor.)

    Your own sword follows your level live; other players' swords use the level the
    server stamped on them (AuraLevel). Everything here is local: joint Transforms,
    sizes, transparency, and the dark spiral, which only exists on each screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local SwordConfig = require(Shared:WaitForChild("Config"):WaitForChild("SwordConfig"))

local StateController = require(script.Parent.StateController)
local SwordAnimation = require(script.Parent.SwordAnimation)

local SWORD_NAME = "EngineeringGauntlet"
-- How quickly the aura eases toward a new stage (share of the gap closed per second).
local EASE_RATE = 0.8

local SwordAuraController = {}

type Aura = {
    spiral: BasePart,
    motor: Motor6D,
    size: Vector3,
    -- Which of the spiral's own axes runs along the blade (1 = X, 2 = Y, 3 = Z).
    axis: number,
    length: number,
    angle: number,
    reach: number,
    spiralT: number,
    shellT: number,
    dark: BasePart?,
    darkMotor: Motor6D?,
    darkT: number,
}

local myLevel = 1
local myFused = false
local surge = 0
local fuseOverride: number? = nil
local auras: { [BasePart]: Aura } = {}

local function levelFor(player: Player, sword: Instance): number
    if player == Players.LocalPlayer then
        return myLevel
    end
    local stamped = sword:GetAttribute("AuraLevel")
    return if type(stamped) == "number" then stamped else 1
end

-- 0 to 1: how far the dark aura has fused in.
local function fuseFor(player: Player, sword: Instance): number
    if player == Players.LocalPlayer then
        if fuseOverride ~= nil then
            return fuseOverride
        end
        return if myFused then 1 else 0
    end
    return if sword:GetAttribute("AuraFused") == true then 1 else 0
end

local function auraFor(spiral: BasePart): Aura?
    local existing = auras[spiral]
    if existing ~= nil then
        return existing
    end
    local motor = spiral:FindFirstChild("AuraSpin")
    if motor == nil or not motor:IsA("Motor6D") then
        return nil
    end
    -- The spiral in the hand's space, unturned; the blade runs along the hand's Z.
    local rest = motor.C1:Inverse()
    local columns = { rest.RightVector, rest.UpVector, rest.LookVector }
    local axis, best = 3, -1
    for i, column in columns do
        if math.abs(column.Z) > best then
            axis, best = i, math.abs(column.Z)
        end
    end
    local size = spiral.Size
    local aura: Aura = {
        spiral = spiral,
        motor = motor,
        size = size,
        axis = axis,
        length = if axis == 1 then size.X elseif axis == 2 then size.Y else size.Z,
        angle = 0,
        reach = -1,
        spiralT = spiral.Transparency,
        shellT = 1,
        dark = nil,
        darkMotor = nil,
        darkT = 1,
    }
    auras[spiral] = aura
    return aura
end

-- The spiral's size with its blade-long side at `reach` of full, and `radial` times as wide.
local function sizedFor(aura: Aura, reach: number, radial: number): Vector3
    local s = aura.size
    local function side(i: number, value: number): number
        return if i == aura.axis then value * reach else value * radial
    end
    return Vector3.new(side(1, s.X), side(2, s.Y), side(3, s.Z))
end

-- Resizing a part has a cost, so only when it has visibly changed.
local function setSize(part: BasePart, size: Vector3)
    if (part.Size - size).Magnitude > 0.01 then
        part.Size = size
    end
end

local function makeDark(aura: Aura, sword: Instance)
    local hand = aura.motor.Part0
    if hand == nil then
        return
    end
    local dark = aura.spiral:Clone()
    for _, child in dark:GetChildren() do
        child:Destroy()
    end
    dark.Name = "AuraSpiralDark"
    local second = sword:GetAttribute("SecondColor")
    dark.Color = if typeof(second) == "Color3" then second else Color3.fromHex(SwordConfig.DarkColorHex)
    dark.Material = Enum.Material.Neon
    dark.Transparency = 1
    dark.CastShadow = false
    local motor = Instance.new("Motor6D")
    motor.Name = "AuraSpinDark"
    motor.Part0 = hand
    motor.Part1 = dark
    motor.C1 = aura.motor.C1
    motor.Parent = dark
    dark.Parent = sword
    aura.dark = dark
    aura.darkMotor = motor
end

local function ease(current: number, target: number, dt: number): number
    if current < 0 then
        return target
    end
    return current + (target - current) * math.clamp(dt * EASE_RATE, 0, 1)
end

local function updateSword(player: Player, character: Model, sword: Instance, dt: number)
    local level = levelFor(player, sword)
    local stage = SwordConfig.stage(level)
    local charge = SwordAnimation.chargeOf(character)
    local mine = player == Players.LocalPlayer
    local boost = if mine then surge else 0
    local fuse = fuseFor(player, sword)

    local spiral = sword:FindFirstChild("AuraSpiral")
    local aura = if spiral ~= nil and spiral:IsA("BasePart") then auraFor(spiral) else nil
    if aura ~= nil then
        aura.reach = ease(aura.reach, math.max(stage.reach, boost), dt)
        aura.spiralT = ease(aura.spiralT, stage.spiral, dt)
        local spin = SwordConfig.spinSpeed(level, charge) * (1 + boost * 3)
        aura.angle = (aura.angle + dt * spin) % (math.pi * 2)
        local slide = CFrame.new(0, 0, (1 - aura.reach) * aura.length / 2)
        setSize(aura.spiral, sizedFor(aura, aura.reach, 1))
        aura.spiral.Transparency = math.max(aura.spiralT - charge * 0.2 - boost * 0.3, 0)
        aura.motor.C0 = slide
        aura.motor.Transform = CFrame.Angles(0, 0, aura.angle)

        if fuse > 0 and aura.dark == nil then
            makeDark(aura, sword)
        end
        local dark, darkMotor = aura.dark, aura.darkMotor
        if dark ~= nil and darkMotor ~= nil then
            -- The dark spiral turns the other way, half a turn out of step.
            local target = 1 - (1 - SwordConfig.DarkTransparency) * fuse
            aura.darkT = if fuseOverride ~= nil and mine then target else ease(aura.darkT, target, dt)
            dark.Transparency = aura.darkT
            setSize(dark, sizedFor(aura, aura.reach, 1.06))
            darkMotor.C0 = slide
            darkMotor.Transform = CFrame.Angles(0, 0, -aura.angle * 0.8 + math.pi)
        end
    end

    local shell = sword:FindFirstChild("Aura")
    if shell ~= nil and shell:IsA("BasePart") then
        local current = if aura ~= nil then aura.shellT else shell.Transparency
        local target = math.max(stage.shell - charge * 0.06 - boost * 0.08, 0)
        local value = ease(current, target, dt)
        if aura ~= nil then
            aura.shellT = value
        end
        shell.Transparency = value
    end
end

local function update(dt: number)
    for _, player in Players:GetPlayers() do
        local character = player.Character
        local sword = if character ~= nil then character:FindFirstChild(SWORD_NAME) else nil
        if character ~= nil and sword ~= nil and sword:GetAttribute("Style") == "Sword" then
            updateSword(player, character, sword, dt)
        end
    end
    for spiral in auras do
        if spiral.Parent == nil then
            auras[spiral] = nil
        end
    end
end

-- The awakening cutscene: 0 to 1, how hard your own aura surges (brighter, faster,
-- up the whole blade). Back to 0 when it ends.
function SwordAuraController.setSurge(value: number)
    surge = math.clamp(value, 0, 1)
end

-- The awakening cutscene: how far the dark aura has fused into your own sword (0 to 1),
-- or nil to go back to your saved state.
function SwordAuraController.setFuse(value: number?)
    fuseOverride = if value ~= nil then math.clamp(value, 0, 1) else nil
end

function SwordAuraController.start()
    StateController.subscribe(function(state)
        myLevel = Progression.levelForXp(state.xp)
        myFused = state.flags["SeenBladeAwakening" :: PlayerFlags.FlagId] == true
    end)
    RunService.RenderStepped:Connect(update)
    return nil
end

return SwordAuraController
