--!strict

-- The links of the Warden's chains: the art from his reach in the Lion's ending, if this
-- place has it, or plain iron blocks. Used by WardenFx and WardenGreatChains.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyParts = require(script.Parent.SkyParts)

local IRON = Color3.fromHex("#1B181F")
-- How long one length is at the size it was made, if there is no art.
local PLAIN_LENGTH = 1.5

local WardenLinks = {}

-- A length of chain, and the turn that stands it up along +Y.
export type Link = { part: BasePart, turn: CFrame }

local function template(): BasePart?
    local art = ReplicatedStorage:FindFirstChild("Art")
    local reach = if art ~= nil then art:FindFirstChild("WardenReach") else nil
    local link = if reach ~= nil then reach:FindFirstChild("VV_GL_ChainSegment", true) else nil
    return if link ~= nil and link:IsA("BasePart") then link else nil
end

local function longest(part: BasePart): number
    return math.max(part.Size.X, part.Size.Y, part.Size.Z)
end

-- How long one length of chain is at the size it was made.
function WardenLinks.length(): number
    local link = template()
    return if link ~= nil then longest(link) else PLAIN_LENGTH
end

-- One length of chain, `length` studs long.
function WardenLinks.make(length: number, parent: Instance): Link
    local link = template()
    if link == nil then
        local size = Vector3.new(length * 0.6, length * 1.05, length * 0.27)
        local part = SkyParts.quiet("WardenChain", size, CFrame.identity, parent)
        part.Transparency = 0
        part.Material = Enum.Material.Metal
        part.Color = IRON
        return { part = part, turn = CFrame.identity }
    end
    local part = link:Clone()
    part.Size *= length / longest(link)
    part.PivotOffset = CFrame.identity
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Parent = parent
    return { part = part, turn = link.CFrame.Rotation }
end

return WardenLinks
