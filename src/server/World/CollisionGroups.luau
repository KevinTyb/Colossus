--!strict

--[[
    Collision groups for the parts players and enemies must treat differently.

    - Enemies: every part of an enemy.
    - ShaftRubble: the rubble in the Caverns shaft. It stays solid for players who
      haven't cleared it, but each player clears it only on their own screen, so
      enemies (moved by the server) must never stand on it.
    - EnemyBarrier: invisible walls only enemies bump into, keeping them out of the
      shaft opening.
]]

local PhysicsService = game:GetService("PhysicsService")

local CollisionGroups = {
    Enemies = "Enemies",
    ShaftRubble = "ShaftRubble",
    EnemyBarrier = "EnemyBarrier",
}

local function register(name: string)
    if not PhysicsService:IsCollisionGroupRegistered(name) then
        PhysicsService:RegisterCollisionGroup(name)
    end
end

function CollisionGroups.setUp()
    register(CollisionGroups.Enemies)
    register(CollisionGroups.ShaftRubble)
    register(CollisionGroups.EnemyBarrier)
    PhysicsService:CollisionGroupSetCollidable(CollisionGroups.ShaftRubble, CollisionGroups.Enemies, false)
    PhysicsService:CollisionGroupSetCollidable(CollisionGroups.EnemyBarrier, "Default", false)
    PhysicsService:CollisionGroupSetCollidable(CollisionGroups.EnemyBarrier, CollisionGroups.ShaftRubble, false)
    PhysicsService:CollisionGroupSetCollidable(CollisionGroups.EnemyBarrier, CollisionGroups.Enemies, true)
end

-- Puts every part of `instance` (and itself, if it is a part) in `group`.
function CollisionGroups.assign(instance: Instance, group: string)
    if instance:IsA("BasePart") then
        instance.CollisionGroup = group
    end
    for _, descendant in instance:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.CollisionGroup = group
        end
    end
end

return table.freeze(CollisionGroups)
