--!strict

--[[
    The bowl the Restorers left at the Guardian's feet, right under his Core: two stone hands
    held out together (kit "GuardianBowl", Kevin's pick of 26 Dec 2026). Once he is awake a
    light falls into it every day, with a gift (Shared/Restoration/GuardianGift; what a player
    sees of that is drawn by client GuardianGiftController).

    The part tagged "GuardianBowl" is its stone. Its light is a part named "Glow" in it, and its
    "Hollow" attribute is the point where things lie in it.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

local KIT = "GuardianBowl"
local BOWL, GLOW = "VV_GuardianBowl", "VV_GuardianBowl_Glow"
-- How high over the ground things lie in it (studs).
local HOLLOW = 2.2
-- How wide the hands are in the art, which says whether the importer has scaled them.
local WIDE = 4.69

local GuardianBowl = {}

-- Until the kit is there: eight stone sides on a short pillar.
local function plain(ground: CFrame, parent: Instance): BasePart
    local stone = { material = Enum.Material.Slate }
    local pillar = Build.part(
        BOWL,
        Vector3.new(1.7, 2, 1.7),
        ground * CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(45), 0),
        Palette.StoneMid,
        parent,
        stone
    )
    Build.part("Foot", Vector3.new(2.8, 0.5, 2.8), ground * CFrame.new(0, 0.25, 0), Palette.StoneShadow, pillar, stone)
    Build.part("Floor", Vector3.new(2.6, 0.3, 2.6), ground * CFrame.new(0, 2.05, 0), Palette.StoneMid, pillar, stone)
    for i = 0, 7 do
        local side = ground * CFrame.Angles(0, math.rad(i * 45), 0)
        Build.part(
            "Side",
            Vector3.new(1.45, 1, 0.4),
            side * CFrame.new(0, 2.6, 1.6) * CFrame.Angles(math.rad(18), 0, 0),
            if i % 3 == 0 then Palette.StoneShadow else Palette.StoneMid,
            pillar,
            stone
        )
    end
    local glow =
        Build.part("Glow", Vector3.new(2.2, 0.1, 2.2), ground * CFrame.new(0, 2.26, 0), Palette.CaveMid, pillar)
    glow.CanCollide = false
    return pillar
end

-- `ground` is the middle of its foot; it looks along `ground`'s +Z, as the Guardian does.
function GuardianBowl.build(ground: CFrame, parent: Instance)
    local size, middle = Kit.size(KIT, BOWL), Kit.middle(KIT, BOWL)
    local place, scale = ground, Vector3.one
    if size ~= nil and middle ~= nil then
        scale *= WIDE / size.X
        -- The fingers stand behind the palms, so its middle lies towards -Z, unless the importer
        -- has turned the kit half round.
        if middle.Z > 0 then
            place *= CFrame.Angles(0, math.pi, 0)
        end
    end
    local bowl = Kit.place(KIT, BOWL, BOWL, place, scale, parent)
    if bowl == nil then
        bowl = plain(ground, parent)
    else
        local glow = Kit.place(KIT, GLOW, "Glow", place, scale, bowl)
        if glow ~= nil then
            glow.Color = Palette.CaveMid
            glow.Material = Enum.Material.SmoothPlastic
            glow.CanCollide = false
            glow.CastShadow = false
        end
    end
    local stone: BasePart = bowl :: BasePart
    stone:SetAttribute("Hollow", (ground * CFrame.new(0, HOLLOW, 0)).Position)
    stone:SetAttribute("ScanTitle", "The Guardian's Bowl")
    stone:SetAttribute("ScanDetail", "Left at his feet by the Restorers. He fills it once a day, when he is awake.")
    CollectionService:AddTag(stone, "ScanLandmark")
    CollectionService:AddTag(stone, "GuardianBowl")
end

return GuardianBowl
