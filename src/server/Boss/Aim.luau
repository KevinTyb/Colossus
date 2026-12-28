--!strict

--[[
    Whom a boss of the dungeon goes for when there is more than one of them down there (rules:
    Shared/Dungeon/Party). It keeps to one until that attack is over or they are down, and what it
    swings hits everybody it meets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Party = require(ReplicatedStorage.Shared.Dungeon.Party)

local Downed = require(script.Parent.Parent.Services.Downed)

export type Aim = { players: () -> { Player }, at: Player? }
export type Standing = { player: Player, root: BasePart }

local Aim = {}

local random = Random.new()

function Aim.new(players: () -> { Player }): Aim
    return { players = players, at = nil }
end

-- Everybody who is on their feet.
function Aim.all(aim: Aim): { Standing }
    local list: { Standing } = {}
    for _, player in aim.players() do
        local root = Downed.standingRoot(player)
        if root ~= nil then
            table.insert(list, { player = player, root = root })
        end
    end
    return list
end

-- It may go for another one now.
function Aim.change(aim: Aim)
    aim.at = nil
end

-- The one it goes for, from where it stands. nil: nobody is left on their feet.
function Aim.root(aim: Aim, from: Vector3): BasePart?
    local at = aim.at
    local root = if at ~= nil then Downed.standingRoot(at) else nil
    if root ~= nil then
        return root
    end
    local all = Aim.all(aim)
    local distances: { number } = {}
    for _, standing in all do
        table.insert(distances, (standing.root.Position - from).Magnitude)
    end
    local chosen = Party.pick(distances, random:NextNumber())
    if chosen == nil then
        return nil
    end
    aim.at = all[chosen].player
    return all[chosen].root
end

return Aim
