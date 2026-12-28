--!strict

--[[
    Whoever is felled in the dungeon while a friend still stands (rules: Shared/Dungeon/Party)
    doesn't leave the run: they lie where they fell, nothing can hurt them any more, and a friend
    can help them up. DungeonService says who falls like that; each screen shows it by the tag
    (client DungeonFriends).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Party = require(ReplicatedStorage.Shared.Dungeon.Party)

local Travel = require(script.Parent.Travel)

-- The middle of somebody who lies is so high over the floor, and of somebody who stands.
local LIES, STANDS = 0.9, 3.2

local Downed = {}

function Downed.is(player: Player): boolean
    local character = player.Character
    return character ~= nil and character:GetAttribute(Party.Down) == true
end

-- The root part of a player who is alive and on their feet.
function Downed.standingRoot(player: Player): BasePart?
    return if Downed.is(player) then nil else Travel.livingRoot(player)
end

local function parts(player: Player): (Model?, Humanoid?, BasePart?)
    local character = player.Character
    local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
    return character, humanoid, Travel.livingRoot(player)
end

-- `ground` is the height of the floor they lie on.
function Downed.put(player: Player, ground: number)
    local character, humanoid, root = parts(player)
    if character == nil or humanoid == nil or root == nil then
        return
    end
    humanoid.Health = 1
    character:SetAttribute(Party.Down, true)
    root.AssemblyLinearVelocity = Vector3.zero
    root.Anchored = true
    local look = root.CFrame.LookVector
    local at = Vector3.new(root.Position.X, ground + LIES, root.Position.Z)
    character:PivotTo(CFrame.lookAt(at, at + Vector3.new(look.X, 0, look.Z)) * CFrame.Angles(math.pi / 2, 0, 0))
    -- (Last: every screen puts its sign where they lie now.)
    CollectionService:AddTag(character, Party.Down)
end

-- Back on their feet, with this share of their health.
function Downed.raise(player: Player, share: number)
    local character, humanoid, root = parts(player)
    if character == nil or humanoid == nil or root == nil or not Downed.is(player) then
        return
    end
    CollectionService:RemoveTag(character, Party.Down)
    character:SetAttribute(Party.Down, nil)
    -- (They lie on their back: which way they looked is the way their feet point.)
    local feet = -root.CFrame.UpVector
    local flat = Vector3.new(feet.X, 0, feet.Z)
    local look = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
    local at = root.Position + Vector3.yAxis * (STANDS - LIES)
    character:PivotTo(CFrame.lookAt(at, at + look))
    root.Anchored = false
    humanoid.Health = humanoid.MaxHealth * share
    character:SetAttribute("GuardUntil", os.clock() + Party.UpSeconds)
end

return Downed
