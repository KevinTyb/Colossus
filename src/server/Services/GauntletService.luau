--!strict

--[[
    Puts a placeholder Engineering Gauntlet on each player's right hand, in the look of
    their tier. Everyone sees it, because a player's gauntlet tier is public.
    Tiers with final art (ServerStorage.Art.Gauntlet_Tn) use GauntletMesh; the rest,
    and non-R15 characters, keep the placeholder.

    Every player also carries the Restorer's Pick (PickMesh) for mining. Whichever of
    the sword and the pick isn't in the hand hangs on the back (ToolConfig, HeldTool).

    The sword has the look its owner chose in the Journal (Config/SwordLooks).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gauntlets = require(ReplicatedStorage.Shared.Config.Gauntlets)
local Levels = require(ReplicatedStorage.Shared.Config.Levels)
local PlayerFlags = require(ReplicatedStorage.Shared.Config.PlayerFlags)
local Progression = require(ReplicatedStorage.Shared.Progression.Progression)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local BladeColours = require(ReplicatedStorage.Shared.Config.BladeColours)
local SwordLooks = require(ReplicatedStorage.Shared.Config.SwordLooks)
local WeeklyGoods = require(ReplicatedStorage.Shared.Expeditions.WeeklyGoods)
local ToolConfig = require(ReplicatedStorage.Shared.Config.ToolConfig)

local GauntletMesh = require(script.Parent.GauntletMesh)
local Net = require(script.Parent.Net)
local PickMesh = require(script.Parent.PickMesh)
local SwordMesh = require(script.Parent.SwordMesh)
local PlayerDataService = require(script.Parent.PlayerDataService)

local GAUNTLET_NAME = "EngineeringGauntlet"
local PICK_NAME = "RestorersPick"

--[[
    Where the tool not in use hangs, in the UpperTorso's space (its back is +Z): the
    sword with its hilt over the right shoulder and the blade down across the back, the
    pick the other way with its head over the left shoulder.
]]
local function holsterAt(position: Vector3, direction: Vector3, up: Vector3?): CFrame
    -- The grip's -Z runs along the blade or handle; its +Y (the sword's edge, the pick's
    -- spike) faces `up`, away from the back unless given.
    return CFrame.lookAt(position, position + direction.Unit, up or Vector3.new(0, 0, 1))
end
local SWORD_HOLSTER: SwordMesh.Holster = {
    part = "UpperTorso",
    offset = holsterAt(Vector3.new(0.6, 0.8, 0.72), Vector3.new(-0.45, -1, 0)),
}
-- The same, lying flat against the back (SwordLooks: `flat`).
local FLAT_HOLSTER: SwordMesh.Holster = {
    part = "UpperTorso",
    offset = holsterAt(Vector3.new(0.6, 0.8, 0.78), Vector3.new(-0.45, -1, 0)),
    flat = true,
}
local PICK_HOLSTER: SwordMesh.Holster = {
    part = "UpperTorso",
    -- The head lies flat against the back over the left shoulder blade, its spike
    -- pointing out past the left shoulder (not out from the back, nor at the head).
    offset = holsterAt(Vector3.new(0.45, -1.5, 0.85), Vector3.new(-0.5, 1, 0), Vector3.new(-1, 0, 0)),
}

local function heldOf(character: Model): ToolConfig.HeldTool
    return ToolConfig.held(character:GetAttribute(ToolConfig.Attribute))
end
-- The weapon is the Restorer's Blade (SwordMesh): tier 1 is bare hands, and the
-- Groundskeeper's tier 2 is the first sword (Sword_T1). To compare with the old look,
-- set the Workspace attribute WeaponStyle to "Gauntlet" (in Studio, or live while
-- playtesting) and everyone wears the gauntlet again.
local STYLE_ATTRIBUTE = "WeaponStyle"

local function wantsSword(): boolean
    return workspace:GetAttribute(STYLE_ATTRIBUTE) ~= "Gauntlet"
end

-- The sword art tier for a weapon tier (tier 2 carries the first sword).
local function swordTier(tier: number): number
    return tier - 1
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

local function equip(
    player: Player,
    tier: number,
    level: number,
    fused: boolean,
    look: SwordLooks.Look,
    colour: BladeColours.Colour?
)
    -- What it looks like, in one word, to see whether it has to be made again.
    local lookName = if colour ~= nil then `{look.id}:{colour.id}` else look.id
    local character = player.Character
    if character == nil then
        return
    end
    local hand = handOf(character)
    if hand == nil then
        return
    end
    local style = if not wantsSword()
        then "Gauntlet"
        elseif tier <= 1 then "Fists"
        elseif SwordMesh.template(swordTier(tier)) ~= nil then "Sword"
        else "Gauntlet"
    -- The sword goes on the back while the pick is out (the gauntlet is worn, so stays).
    local holstered = style == "Sword" and heldOf(character) == "Pick"
    local existing = character:FindFirstChild(GAUNTLET_NAME)
    if existing ~= nil then
        local sameLook = existing:GetAttribute("Tier") == tier
            and existing:GetAttribute("WantedStyle") == style
            and (style ~= "Sword" or existing:GetAttribute("Holstered") == holstered)
            and (style ~= "Sword" or existing:GetAttribute("AuraFused") == fused)
            and (style ~= "Sword" or existing:GetAttribute("Look") == lookName)
        if sameLook then
            if style == "Sword" then
                existing:SetAttribute("AuraLevel", level)
            end
            return
        end
        existing:Destroy()
    end
    -- Bare hands: nothing to wear.
    if style == "Fists" then
        return
    end

    -- Art problems must never break equipping: fall back to the placeholder.
    local ok, built
    if style == "Sword" then
        ok, built = pcall(SwordMesh.build, swordTier(tier), level, character, {
            fused = fused,
            holster = if not holstered then nil elseif look.flat then FLAT_HOLSTER else SWORD_HOLSTER,
            look = look,
            colour = colour,
        })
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
        mesh:SetAttribute("WantedStyle", style)
        if style == "Sword" then
            mesh:SetAttribute("AuraFused", fused)
            mesh:SetAttribute("Look", lookName)
        end
        mesh.Parent = character
        return
    end

    local plain = LOOKS[tier] or LOOKS[1]
    local model = Instance.new("Model")
    model.Name = GAUNTLET_NAME
    model:SetAttribute("Tier", tier)
    model:SetAttribute("DisplayName", Gauntlets.get(tier).displayName)
    model:SetAttribute("Style", "Gauntlet")
    -- What was asked for, so a sword whose art failed isn't rebuilt every refresh.
    model:SetAttribute("WantedStyle", style)
    model:SetAttribute("AuraFused", fused)
    model:SetAttribute("Look", lookName)
    model:SetAttribute("Holstered", holstered)

    weldedPart("Body", plain.size, plain.body, CFrame.new(0, -0.15, 0), hand, model)
    weldedPart(
        "Gauge",
        Vector3.new(0.5, 0.5, 0.15),
        plain.trim,
        CFrame.new(0, 0, -plain.size.Z / 2 - 0.05),
        hand,
        model
    )
    local vial = weldedPart(
        "Vial",
        Vector3.new(0.35, plain.size.Y * 0.8, 0.35),
        plain.vial,
        CFrame.new(plain.size.X / 2 + 0.1, 0, 0),
        hand,
        model
    )
    vial.Material = Enum.Material.Neon
    model.Parent = character
end

-- The pick, in the hand while mining, else on the back.
local function equipPick(character: Model)
    local holstered = heldOf(character) ~= "Pick"
    local existing = character:FindFirstChild(PICK_NAME)
    if existing ~= nil then
        if existing:GetAttribute("Holstered") == holstered then
            return
        end
        existing:Destroy()
    end
    local ok, built = pcall(PickMesh.build, character, if holstered then PICK_HOLSTER else nil)
    if not ok then
        warn(`[GauntletService] The pick failed to build: {built}`)
        return
    end
    if built ~= nil then
        built.Name = PICK_NAME
        built.Parent = character
    end
end

-- Re-equips the player's current tier. Call after their tier changes.
function GauntletService.refresh(player: Player)
    local data = PlayerDataService.getData(player)
    if data ~= nil then
        local character = player.Character
        if character ~= nil then
            equipPick(character)
        end
        local level = Progression.levelForXp(data.Xp)
        local fused = data.Flags["SeenBladeAwakening" :: PlayerFlags.FlagId] == true
        if level >= Levels.MaxLevel and not fused and (data.Wearing.blade ~= nil or data.Wearing.colour ~= nil) then
            -- Their own blade is about to awaken, so that is the one in their hand, in its red.
            data.Wearing.blade, data.Wearing.colour = nil, nil
            PlayerDataService.replicate(player)
        end
        local look = SwordLooks.worn(data.Wearing.blade, data.Flags)
        equip(player, data.GauntletTier, level, fused, look, WeeklyGoods.worn(data.Goods, data.Wearing.colour))
    end
end

--[[
    Puts `tool` in the player's hand and the other on their back. Mining takes the pick
    out and striking draws the weapon by themselves; the SwapTool remote does it on request.
]]
function GauntletService.hold(player: Player, tool: ToolConfig.HeldTool)
    local character = player.Character
    if character == nil or heldOf(character) == tool then
        return
    end
    character:SetAttribute(ToolConfig.Attribute, tool)
    GauntletService.refresh(player)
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

local function onWearBlade(player: Player, id: unknown)
    local data = PlayerDataService.getData(player)
    if data == nil or not SwordLooks.isLookId(id) then
        return
    end
    local look: SwordLooks.LookId = id :: any
    if SwordLooks.isEarned(look, data.Flags) and data.Wearing.blade ~= look then
        data.Wearing.blade = look
        PlayerDataService.replicate(player)
        GauntletService.refresh(player)
    end
end

function GauntletService.start()
    Net.event(Remotes.WearBlade).OnServerEvent:Connect(onWearBlade)
    Net.event(Remotes.SwapTool).OnServerEvent:Connect(function(player: Player, tool: unknown)
        if ToolConfig.isHeldTool(tool) then
            GauntletService.hold(player, tool :: ToolConfig.HeldTool)
        end
    end)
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
    -- Keeps every sword's aura level (and the level-10 fusion) up to date for the other
    -- players who see it; a sword only changes shape when its tier does.
    task.spawn(function()
        while true do
            -- Often, so the blade awakening swaps the sword during its flash.
            task.wait(0.5)
            for _, player in Players:GetPlayers() do
                GauntletService.refresh(player)
            end
        end
    end)
end

return GauntletService
