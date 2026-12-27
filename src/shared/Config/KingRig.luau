--!strict

--[[
    The Scrap King's bones (Config/KingFight): where each joint is while he sits up with both
    fists on the floor, in studs, for a body 10.5 studs tall. He faces -Z, the floor is y = 0 and
    his right is +X. His art has one mesh for each, with its origin on the joint; without it
    client KingBlocks stands in.

    His robe is a chain nobody poses: it drags over the floor behind him (client KingRobe), and
    the sleepers lie on it.
]]

export type Joint = { name: string, parent: string?, at: { number } }

local function joint(name: string, parent: string?, x: number, y: number, z: number): Joint
    return table.freeze({ name = name, parent = parent, at = table.freeze({ x, y, z }) })
end

local KingRig = {}

KingRig.Tall = 10.5
-- How far his back leans forward in the rig (degrees).
KingRig.Leans = 20

-- Parents first.
KingRig.Joints = table.freeze({
    joint("Base", nil, 0, 1.632, 0.552),
    joint("Waist", "Base", 0, 2.69, 0.23),
    joint("Neck", "Waist", 0, 6.278, -1.614),
    joint("Jaw", "Neck", 0, 7.174, -2.249),
    joint("RightUpperArm", "Waist", 2.346, 5.814, -1.005),
    joint("RightLowerArm", "RightUpperArm", 4.581, 3.695, -0.883),
    joint("RightFist", "RightLowerArm", 3.956, 1.889, -3.588),
    joint("LeftUpperArm", "Waist", -2.346, 5.814, -1.005),
    joint("LeftLowerArm", "LeftUpperArm", -4.581, 3.709, -0.733),
    joint("LeftFist", "LeftLowerArm", -3.956, 1.852, -3.404),
    joint("Robe1", "Base", 0, 1.31, 1.978),
    joint("Robe2", "Robe1", 0, 1.149, 4.048),
    joint("Robe3", "Robe2", 0, 0.942, 6.072),
    joint("Robe4", "Robe3", 0, 0.62, 8.004),
    joint("Sleeper1", "Robe1", -0.92, 2.267, 2.898),
    joint("Sleeper2", "Robe2", 0.92, 2.003, 4.968),
    joint("Sleeper3", "Robe3", -0.414, 1.698, 6.992),
}) :: { Joint }

-- The robe from the top down, and where it ends.
KingRig.Robe = table.freeze({ "Robe1", "Robe2", "Robe3", "Robe4" }) :: { string }
KingRig.RobeEnd = table.freeze({ 0, 0.3, 10 }) :: { number }
KingRig.Sleepers = table.freeze({ "Sleeper1", "Sleeper2", "Sleeper3" }) :: { string }

return table.freeze(KingRig)
