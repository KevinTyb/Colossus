--!strict

--[[
    Greybox props for the hidden discoveries, and the two small set pieces they need
    outside the named locations: the abandoned camp on the forest shortcut and the
    broken observatory on the northern ridge (its climb is in LookoutClimb).

    Each discovery's main part is tagged "Discovery" with a "DiscoveryId" attribute;
    DiscoveryService gives it an Examine prompt. Props are small and easy to miss on
    purpose: the scanner is how players find them. When the place has the discovery art
    (ServerStorage.Art.DiscoveryKit) each one uses its kit pieces instead, all placed on
    the same pivot; teal "_Glow" pieces turn into Neon.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local DiscoveryProps = {}

local GOLD = Color3.fromHex("#E8C27A")
local PAPER = Color3.fromHex("#E9DDC0")

local function tag(part: BasePart, discoveryId: string)
    part:SetAttribute("DiscoveryId", discoveryId)
    CollectionService:AddTag(part, "Discovery")
end

local function glow(part: BasePart, color: Color3, range: number, brightness: number)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Range = range
    light.Brightness = brightness
    light.Shadows = false
    light.Parent = part
end

-- Builds the discovery `id` standing on `ground` (a CFrame on the ground; its turn turns the prop).
local builders: { [string]: (ground: CFrame, parent: Instance) -> () } = {}

builders.RestorersJournal = function(ground, parent)
    Build.part(
        "VV_Discovery_Journal_Stone",
        Vector3.new(3, 1.6, 2.4),
        ground * CFrame.new(0, 0.8, 0),
        Palette.StoneMid,
        parent,
        {
            material = Enum.Material.Slate,
        }
    )
    local book = Build.part(
        "VV_Discovery_RestorersJournal",
        Vector3.new(1.4, 0.35, 1.8),
        ground * CFrame.new(0, 1.78, 0) * CFrame.Angles(0, 0.4, math.rad(4)),
        Palette.Timber,
        parent,
        { material = Enum.Material.Fabric }
    )
    Build.part(
        "VV_Discovery_Journal_Pages",
        Vector3.new(1.25, 0.1, 1.65),
        book.CFrame * CFrame.new(0, 0.2, 0),
        PAPER,
        parent,
        { canCollide = false }
    )
    tag(book, "RestorersJournal")
end

builders.MiningInsignia = function(ground, parent)
    Build.part(
        "VV_Discovery_Insignia_Block",
        Vector3.new(2.6, 2.2, 2.6),
        ground * CFrame.new(0, 1.1, 0),
        Palette.StoneShadow,
        parent,
        {
            material = Enum.Material.Slate,
        }
    )
    local badge = Build.part(
        "VV_Discovery_MiningInsignia",
        Vector3.new(0.3, 1.6, 1.6),
        ground * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
        GOLD,
        parent,
        { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal }
    )
    glow(badge, GOLD, 6, 0.6)
    tag(badge, "MiningInsignia")
end

builders.FossilisedFragment = function(ground, parent)
    -- A block of rock pushed into the cliff, with a stone gear set in its face (+Z).
    Build.part(
        "VV_Discovery_Fossil_Matrix",
        Vector3.new(9, 8, 5),
        ground * CFrame.new(0, 4, -2.5),
        Palette.StoneShadow,
        parent,
        {
            material = Enum.Material.Slate,
        }
    )
    local gear = Build.part(
        "VV_Discovery_FossilisedFragment",
        Vector3.new(1.4, 5.5, 5.5),
        ground * CFrame.new(0, 4, 0.5) * CFrame.Angles(0, math.rad(90), 0),
        Palette.StoneMid,
        parent,
        { shape = Enum.PartType.Cylinder, material = Enum.Material.Limestone }
    )
    for i = 0, 7 do
        local angle = i * math.pi / 4
        Build.part(
            "VV_Discovery_Fossil_Tooth",
            Vector3.new(1, 1.2, 1.2),
            ground * CFrame.new(math.cos(angle) * 3, 4 + math.sin(angle) * 3, 0.5) * CFrame.Angles(0, 0, angle),
            Palette.StoneMid,
            parent,
            { material = Enum.Material.Limestone }
        )
    end
    tag(gear, "FossilisedFragment")
end

builders.LuminousHeart = function(ground, parent)
    local heart = Build.part(
        "VV_Discovery_LuminousHeart",
        Vector3.new(3, 6, 3),
        ground * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, math.rad(45), math.rad(8)),
        Palette.CoreTeal,
        parent,
        { material = Enum.Material.Neon, castShadow = false }
    )
    glow(heart, Palette.CoreTeal, 30, 3)
    -- Every crystal in the Caverns pulses in time with this one (AmbientController).
    CollectionService:AddTag(heart, "HeartPulse")
    for i = 1, 5 do
        local angle = i * math.pi * 2 / 5
        local shard = Build.part(
            "VV_Discovery_Heart_Shard",
            Vector3.new(0.8, 2.4, 0.8),
            ground
                * CFrame.new(math.cos(angle) * 2.6, 1.2, math.sin(angle) * 2.6)
                * CFrame.Angles(0, angle, math.rad(25)),
            Palette.CoreTeal,
            parent,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        CollectionService:AddTag(shard, "HeartPulse")
    end
    tag(heart, "LuminousHeart")
end

builders.OriginalDirective = function(ground, parent)
    local tablet = Build.part(
        "VV_Discovery_OriginalDirective",
        Vector3.new(6, 8, 1.2),
        ground * CFrame.new(0, 3.6, 0) * CFrame.Angles(math.rad(-12), 0, math.rad(5)),
        Palette.StoneMid,
        parent,
        { material = Enum.Material.Slate }
    )
    for i = 0, 2 do
        Build.part(
            "VV_Discovery_Directive_Line",
            Vector3.new(4 - i * 0.8, 0.3, 0.1),
            tablet.CFrame * CFrame.new(0, 2 - i * 1.2, 0.62),
            Palette.CoreTeal,
            parent,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
    end
    tag(tablet, "OriginalDirective")
end

builders.AbandonedCamp = function(ground, parent)
    -- A torn A-frame tent, a cold fire ring, a crate and the coreless gauntlet.
    for _, side in { -1, 1 } do
        Build.part(
            "VV_Discovery_Camp_TentSheet",
            Vector3.new(0.2, 5, 7),
            ground * CFrame.new(side * 1.6, 2.2, -4) * CFrame.Angles(0, 0, math.rad(side * -32)),
            Color3.fromHex("#B9A27A"),
            parent,
            { material = Enum.Material.Fabric }
        )
    end
    for i = 0, 5 do
        local angle = i * math.pi / 3
        Build.part(
            "VV_Discovery_Camp_FireStone",
            Vector3.new(0.9, 0.6, 0.9),
            ground * CFrame.new(math.cos(angle) * 1.6, 0.3, 3 + math.sin(angle) * 1.6),
            Palette.StoneShadow,
            parent,
            { material = Enum.Material.Slate }
        )
    end
    Build.part(
        "VV_Discovery_Camp_CharredLog",
        Vector3.new(2.4, 0.5, 0.5),
        ground * CFrame.new(0, 0.3, 3) * CFrame.Angles(0, 0.6, 0),
        Palette.Ink,
        parent,
        { material = Enum.Material.Wood }
    )
    Build.part(
        "VV_Discovery_Camp_Crate",
        Vector3.new(2.4, 2.2, 2.4),
        ground * CFrame.new(4, 1.1, -1),
        Palette.Timber,
        parent,
        {
            material = Enum.Material.WoodPlanks,
        }
    )
    local gauntlet = Build.part(
        "VV_Discovery_AbandonedCamp",
        Vector3.new(1.2, 1, 2),
        ground * CFrame.new(4, 2.7, -1) * CFrame.Angles(0, 0.5, 0),
        GOLD,
        parent,
        { material = Enum.Material.Metal }
    )
    tag(gauntlet, "AbandonedCamp")
end

builders.BrokenObservatory = function(ground, parent)
    -- Broken pillars in a ring, a fallen dome rib and the toppled telescope.
    for i = 0, 5 do
        local angle = i * math.pi / 3
        local height = 3 + (i % 3) * 2.5
        Build.part(
            "VV_Discovery_Observatory_Pillar",
            Vector3.new(1.6, height, 1.6),
            ground * CFrame.new(math.cos(angle) * 9, height / 2, math.sin(angle) * 9),
            Palette.StoneMid,
            parent,
            { material = Enum.Material.Marble }
        )
    end
    Build.part(
        "VV_Discovery_Observatory_DomeRib",
        Vector3.new(14, 1, 1),
        ground * CFrame.new(-3, 0.5, 5) * CFrame.Angles(0, 0.5, math.rad(10)),
        Palette.BrassShadow,
        parent,
        { material = Enum.Material.Metal }
    )
    local telescope = Build.part(
        "VV_Discovery_BrokenObservatory",
        Vector3.new(10, 1.8, 1.8),
        ground * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, math.rad(90), math.rad(-14)),
        GOLD,
        parent,
        { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal }
    )
    tag(telescope, "BrokenObservatory")
end

builders.FirstRestorersEmblem = function(ground, parent)
    Build.part(
        "VV_Discovery_Emblem_Plinth",
        Vector3.new(3, 3, 3),
        ground * CFrame.new(0, 1.5, 0),
        Palette.StoneMid,
        parent,
        {
            material = Enum.Material.Slate,
        }
    )
    local emblem = Build.part(
        "VV_Discovery_FirstRestorersEmblem",
        Vector3.new(0.3, 2.2, 2.2),
        ground * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
        GOLD,
        parent,
        { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal }
    )
    glow(emblem, GOLD, 8, 0.8)
    tag(emblem, "FirstRestorersEmblem")
end

-- Places discovery `id` on `ground`. Returns false if there is no prop for it.
local DISCOVERY_KIT = "DiscoveryKit"

-- A memory crystal on a brass cradle in the Archive's inner study (M4).
builders.ArchiveMemoryCrystal = function(ground, parent)
    Build.part(
        "VV_Discovery_Memory_Cradle",
        Vector3.new(2.4, 2.6, 2.4),
        ground * CFrame.new(0, 1.3, 0),
        Palette.BrassShadow,
        parent,
        {
            material = Enum.Material.Metal,
        }
    )
    local crystal = Build.part(
        "VV_Discovery_ArchiveMemoryCrystal",
        Vector3.new(1.4, 3, 1.4),
        ground * CFrame.new(0, 4.1, 0) * CFrame.Angles(0, math.rad(45), math.rad(6)),
        Palette.TealPale,
        parent,
        { material = Enum.Material.Neon, castShadow = false }
    )
    glow(crystal, Palette.CoreTeal, 10, 1)
    CollectionService:AddTag(crystal, "HeartPulse")
    tag(crystal, "ArchiveMemoryCrystal")
end

-- A mural on the descent to the Vault: a city of giants, all awake (M4).
builders.CivilisationMural = function(ground, parent)
    local slab = Build.part(
        "VV_Discovery_CivilisationMural",
        Vector3.new(12, 7, 0.8),
        ground * CFrame.new(0, 4.5, 0),
        Palette.StoneLight,
        parent,
        { material = Enum.Material.Slate }
    )
    -- Giants in relief, each with a lit core.
    for i, height in { 4.6, 5.6, 3.4, 5, 4 } do
        local x = -5 + (i - 1) * 2.5
        local figure = Build.part(
            "VV_Discovery_Mural_Giant",
            Vector3.new(1.4, height, 0.3),
            slab.CFrame * CFrame.new(x, -3.3 + height / 2 + 0.2, 0.5),
            Palette.StoneShadow,
            parent,
            { material = Enum.Material.Slate, canCollide = false }
        )
        Build.part(
            "VV_Discovery_Mural_Core",
            Vector3.new(0.5, 0.5, 0.1),
            figure.CFrame * CFrame.new(0, height * 0.15, 0.2),
            Palette.CoreTeal,
            parent,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
    end
    tag(slab, "CivilisationMural")
end

-- The kit pieces for each discovery: which suffixes to place (after VV_Discovery_<id>),
-- which one gets the Examine prompt, and which one glows.
-- `nudge` moves the glow piece that far out in front of the face it sits on, so the two
-- never share a surface (which flickers).
type KitSpec = {
    pieces: { string },
    examine: string,
    glow: string?,
    light: number?,
    pulse: boolean?,
    nudge: number?,
}
local KIT_SPECS: { [string]: KitSpec } = {
    RestorersJournal = { pieces = { "" }, examine = "" },
    MiningInsignia = { pieces = { "" }, examine = "" },
    FossilisedFragment = { pieces = { "" }, examine = "" },
    LuminousHeart = { pieces = { "", "_Glow" }, examine = "_Glow", glow = "_Glow", light = 24, pulse = true },
    OriginalDirective = { pieces = { "", "_Glow" }, examine = "", glow = "_Glow", light = 8, nudge = 0.08 },
    AbandonedCamp = { pieces = { "_Tent", "_FireRing", "_Crate" }, examine = "_Crate" },
    BrokenObservatory = { pieces = { "_Mount", "_Telescope" }, examine = "_Telescope" },
    FirstRestorersEmblem = { pieces = { "", "_Glow" }, examine = "", glow = "_Glow", light = 8, nudge = 0.06 },
}

-- Places the kit version of a discovery. False (placing nothing) without the art.
local function placeFromKit(id: string, ground: CFrame, parent: Instance): boolean
    local spec = KIT_SPECS[id]
    local base = `VV_Discovery_{id}`
    if spec == nil or not Kit.has(DISCOVERY_KIT, base .. spec.pieces[1]) then
        return false
    end
    for _, suffix in spec.pieces do
        local part = Kit.place(DISCOVERY_KIT, base .. suffix, base .. suffix, ground, nil, parent)
        if part == nil then
            continue
        end
        if suffix == spec.glow then
            part.Material = Enum.Material.Neon
            part.Color = Palette.CoreTeal
            part.CastShadow = false
            if spec.nudge ~= nil then
                -- Kit fronts face the ground frame's +Z (its LookVector points the other way).
                part.CFrame = part.CFrame - ground.LookVector * spec.nudge
            end
            if spec.light ~= nil then
                glow(part, Palette.CoreTeal, spec.light, if spec.pulse then 2 else 0.8)
            end
            if spec.pulse then
                CollectionService:AddTag(part, "HeartPulse")
            end
        end
        if suffix == spec.examine then
            tag(part, id)
        end
    end
    return true
end

function DiscoveryProps.place(id: string, ground: CFrame, parent: Instance): boolean
    local builder = builders[id]
    if builder == nil then
        return false
    end
    local folder = Build.model(`VV_Discovery_{id}`, parent)
    if not placeFromKit(id, ground, folder) then
        builder(ground, folder)
    end
    return true
end

return DiscoveryProps
