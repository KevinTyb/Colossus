--!strict

--[[
    Puts a placeholder Engineering Gauntlet on each player's right hand, in the look of
    their tier. Everyone sees it, because a player's gauntlet tier is public.
    Tiers with final art (ServerStorage.Art.Gauntlet_Tn) use GauntletMesh; the rest,
    and non-R15 characters, keep the placeholder.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gauntlets = require(ReplicatedStorage.Shared.Config.Gauntlets)
local Progression = require(ReplicatedStorage.Shared.Progression.Progression)

local GauntletMesh = require(script.Parent.GauntletMesh)
local SwordMesh = require(script.Parent.SwordMesh)
local PlayerDataService = require(script.Parent.PlayerDataService)

local GAUNTLET_NAME = "EngineeringGauntlet"
-- For comparing looks: set the Workspace attribute WeaponStyle to "Sword" (in Studio,
-- or live while playtesting) and everyone carries the Restorer's Blade (SwordMesh)
-- instead of the gauntlet, where its art is imported. Anything else means the gauntlet.
local STYLE_ATTRIBUTE = "WeaponStyle"

local function wantsSword(): boolean
    return workspace:GetAttribute(STYLE_ATTRIBUTE) == "Sword"
end

type Look = { body: Color3, trim: Color3, vial: Color3, size: Vector3 }

-- Brass with one gauge and one glowing vial; each tier is bulkier and brighter (art bible).
local LOOKS: { [number]: Look } = {
    [1] = {
        body = Color3.fromHex("#8C6A3A"),
        trim = Color3.fromHex("#C8963E"),
        vial = Color3.fromHex("#5FD3C2"),
        size = Vector3.new(1.3, 1.1, 1.3),
    },
    [2] = {
        body = Color3.fromHex("#C8963E"),
        trim = Color3.fromHex("#E8C27A"),
        vial = Color3.fromHex("#3EF2D0"),
        size = Vector3.new(1.55, 1.35, 1.55),
    },
    [3] = {
        body = Color3.fromHex("#E8C27A"),
        trim = Color3.fromHex("#FFF1C9"),
        vial = Color3.fromHex("#9BF7FF"),
        size = Vector3.new(1.8, 1.6, 1.8),
    },
}

local GauntletService = {}

local function handOf(character: Model): BasePart?
    local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
    if hand ~= nil and hand:IsA("BasePart") then
        return hand
    end
    return nil
end

local function weldedPart(
    name: string,
    size: Vector3,
    color: Color3,
    offset: CFrame,
    hand: BasePart,
    parent: Model
): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.Material = Enum.Material.Metal
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.CFrame = hand.CFrame * offset
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = hand
    weld.Part1 = part
    weld.Parent = part
    part.Parent = parent
    return part
end

local function equip(player: Player, tier: number, level: number)
    local character = player.Character
    if character == nil then
        return
    end
    local hand = handOf(character)
    if hand == nil then
        return
    end
    local style = if wantsSword() and SwordMesh.template(tier) ~= nil then "Sword" else "Gauntlet"
    local existing = character:FindFirstChild(GAUNTLET_NAME)
    if existing ~= nil then
        if existing:GetAttribute("Tier") == tier and existing:GetAttribute("Style") == style then
            if style == "Sword" then
                existing:SetAttribute("AuraLevel", level)
            end
            return
        end
        existing:Destroy()
    end

    -- Art problems must never break equipping: fall back to the placeholder.
    local ok, built
    if style == "Sword" then
        ok, built = pcall(SwordMesh.build, tier, level, character)
    else
        ok, built = pcall(GauntletMesh.build, tier, character)
    end
    if not ok then
        warn(`[GauntletService] The gauntlet art failed to build, using the placeholder: {built}`)
    end
    local mesh = if ok then built else nil
    if mesh ~= nil then
        mesh.Name = GAUNTLET_NAME
        mesh:SetAttribute("Tier", tier)
        mesh:SetAttribute("DisplayName", Gauntlets.get(tier).displayName)
        mesh:SetAttribute("ArtVersion", "Mesh")
        mesh:SetAttribute("Style", style)
        mesh.Parent = character
        return
    end

    local look = LOOKS[tier] or LOOKS[1]
    local model = Instance.new("Model")
    model.Name = GAUNTLET_NAME
    model:SetAttribute("Tier", tier)
    model:SetAttribute("DisplayName", Gauntlets.get(tier).displayName)
    model:SetAttribute("Style", "Gauntlet")

    weldedPart("Body", look.size, look.body, CFrame.new(0, -0.15, 0), hand, model)
    weldedPart("Gauge", Vector3.new(0.5, 0.5, 0.15), look.trim, CFrame.new(0, 0, -look.size.Z / 2 - 0.05), hand, model)
    local vial = weldedPart(
        "Vial",
        Vector3.new(0.35, look.size.Y * 0.8, 0.35),
        look.vial,
        CFrame.new(look.size.X / 2 + 0.1, 0, 0),
        hand,
        model
    )
    vial.Material = Enum.Material.Neon
    model.Parent = character
end

-- Re-equips the player's current tier. Call after their tier changes.
function GauntletService.refresh(player: Player)
    local data = PlayerDataService.getData(player)
    if data ~= nil then
        equip(player, data.GauntletTier, Progression.levelForXp(data.Xp))
    end
end

local function watch(player: Player)
    player.CharacterAdded:Connect(function(character: Model)
        -- R15 characters build their limbs a moment after spawning.
        character:WaitForChild("Humanoid")
        task.wait()
        GauntletService.refresh(player)
    end)
    if player.Character ~= nil then
        GauntletService.refresh(player)
    end
end

function GauntletService.start()
    PlayerDataService.onLoaded(function(player: Player)
        GauntletService.refresh(player)
    end)
    workspace:GetAttributeChangedSignal(STYLE_ATTRIBUTE):Connect(function()
        for _, player in Players:GetPlayers() do
            GauntletService.refresh(player)
        end
    end)
    Players.PlayerAdded:Connect(watch)
    for _, player in Players:GetPlayers() do
        watch(player)
    end
end

return GauntletService
