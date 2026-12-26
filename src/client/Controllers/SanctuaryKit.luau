--!strict

--[[
    The art of what this screen moves in the sanctuary: ReplicatedStorage.Art.SanctuaryKit, with
    the feathers of the wall (SanctuaryWall), the crystal (SanctuaryCrystal) and the stairs of
    light (StairsOfLight). Each of those asks for its own pieces, and makes blocks without them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatherWall = require(Shared:WaitForChild("World"):WaitForChild("FeatherWall"))

local ArtKit = require(script.Parent.ArtKit)

local RIGHT, LEFT = "LongR_4", "LongL_4"

local SanctuaryKit = {}

SanctuaryKit.WallPrefix = "Wall_"
SanctuaryKit.Glow = "_Glow"

function SanctuaryKit.read(wanted: { string }): ArtKit.Kit?
    local apart = 0
    for _, piece in FeatherWall.pieces do
        if piece.name == RIGHT then
            apart = 2 * piece.x
        end
    end
    return ArtKit.read("SanctuaryKit", "VV_SN_", wanted, {
        right = SanctuaryKit.WallPrefix .. RIGHT,
        left = SanctuaryKit.WallPrefix .. LEFT,
        apart = apart,
    })
end

-- A piece that is light itself.
function SanctuaryKit.glowing(part: BasePart, color: Color3)
    part.Material = Enum.Material.Neon
    part.Color = color
    part.CastShadow = false
end

return SanctuaryKit
