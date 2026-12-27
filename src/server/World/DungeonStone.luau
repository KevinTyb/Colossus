--!strict

--[[
    The stone in the Camp: the ten best runs of the week on it (client DungeonStoneController,
    server DungeonBoards), and a quick way down for whoever has been in the dungeon before. It
    has the shape of the door in the Lion's hall. Plain parts until its art is made.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)

local STONE, SLAB = Color3.fromHex("#8E8471"), Color3.fromHex("#2B2826")
local MOLTEN = Color3.fromHex("#FF9A45")

local DungeonStone = {}

-- `frame` stands on the ground and looks at whoever reads it.
function DungeonStone.build(frame: CFrame, parent: Instance)
    local folder = Build.folder("DungeonStone", parent)
    local function stone(name: string, size: Vector3, at: CFrame)
        Build.part(name, size, frame * at, STONE, folder, { material = Enum.Material.Slate })
    end
    stone("StoneStep", Vector3.new(15, 0.7, 6), CFrame.new(0, 0.2, 0))
    for _, side in { -1, 1 } do
        stone("StonePost", Vector3.new(2.4, 13, 2.4), CFrame.new(side * 5.7, 6.5, 0))
    end
    stone("StoneLintel", Vector3.new(15.6, 2.4, 3), CFrame.new(0, 14.1, 0))
    local slab = Build.part(
        "StoneSlab",
        Vector3.new(9, 12.4, 1.2),
        frame * CFrame.new(0, 6.7, 0),
        SLAB,
        folder,
        { material = Enum.Material.Slate }
    )
    CollectionService:AddTag(slab, "DungeonStone")
    -- The glow of the metal far below, as at the door.
    local glow = Build.part(
        "StoneGlow",
        Vector3.new(9, 0.3, 0.2),
        frame * CFrame.new(0, 0.7, -0.7),
        MOLTEN,
        folder,
        { material = Enum.Material.Neon, canCollide = false, castShadow = false }
    )
    local light = Instance.new("PointLight")
    light.Color = MOLTEN
    light.Range = 14
    light.Brightness = 1
    light.Shadows = false
    light.Parent = glow
    local mark = Build.part(
        "DungeonStoneMark",
        Vector3.one,
        frame * CFrame.new(0, 4, -2),
        MOLTEN,
        folder,
        { transparency = 1, canCollide = false, castShadow = false }
    )
    mark.CanQuery = false
    -- Where you stand when you come back up, and that it is only for those who know the way.
    mark:SetAttribute("Outside", frame * CFrame.new(0, 3, -10) * CFrame.Angles(0, math.pi, 0))
    mark:SetAttribute("KnowsTheWay", true)
    CollectionService:AddTag(mark, "DungeonDoor")
end

return DungeonStone
