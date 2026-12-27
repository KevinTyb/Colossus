--!strict

--[[
    The bones of the Two Sentinels (Config/PairFight): where each joint is while they stand, in
    studs, for bodies about 11 and 9.7 studs tall. They face -Z, the floor is y = 0 and their right
    is +X. Their art has one mesh for each joint, with its origin on it; without that client
    SentinelBlocks stands in.

    The one with the glaive holds it upright in its right hand, the other one has its shield on
    its left arm: both hang on the hand that holds them.
]]

export type Joint = { name: string, parent: string?, at: { number } }

local function joint(name: string, parent: string?, x: number, y: number, z: number): Joint
    return table.freeze({ name = name, parent = parent, at = table.freeze({ x, y, z }) })
end

local SentinelRig = {}

-- Parents first.
SentinelRig.Glaive = table.freeze({
    joint("Hips", nil, 0, 4.403, 0),
    joint("Chest", "Hips", 0, 4.846, 0),
    joint("Neck", "Chest", 0, 7.584, -0.262),
    joint("Head", "Neck", 0, 7.871, -0.435),
    joint("ArmR_Upper", "Chest", 1.94, 7.286, -0.128),
    joint("ArmR_Fore", "ArmR_Upper", 2.927, 5.743, 0.452),
    joint("ArmR_Hand", "ArmR_Fore", 2.506, 5.355, -1.33),
    joint("ArmL_Upper", "Chest", -1.94, 7.286, -0.128),
    joint("ArmL_Fore", "ArmL_Upper", -2.489, 5.46, 0.109),
    joint("ArmL_Hand", "ArmL_Fore", -2.512, 3.792, -0.739),
    joint("LegR_Thigh", "Hips", 0.6, 4.206, 0),
    joint("LegR_Shin", "LegR_Thigh", 0.758, 2.412, -0.281),
    joint("LegR_Foot", "LegR_Shin", 0.837, 0.542, 0.148),
    joint("LegL_Thigh", "Hips", -0.6, 4.206, 0),
    joint("LegL_Shin", "LegL_Thigh", -0.754, 2.449, -0.458),
    joint("LegL_Foot", "LegL_Shin", -0.837, 0.542, -0.246),
    joint("SkirtF", "Hips", 0, 4.551, -0.926),
    joint("SkirtB", "Hips", 0, 4.551, 0.926),
    joint("SkirtR", "Hips", 1.158, 4.551, 0),
    joint("SkirtL", "Hips", -1.158, 4.551, 0),
    joint("Glaive", "ArmR_Hand", 2.413, 5.27, -1.724),
}) :: { Joint }

SentinelRig.Shield = table.freeze({
    joint("Hips", nil, 0, 3.7, 0),
    joint("Chest", "Hips", 0, 4.15, 0),
    joint("Neck", "Chest", 0, 6.867, -0.406),
    joint("Head", "Neck", 0, 7.149, -0.597),
    joint("ArmR_Upper", "Chest", 2.796, 6.577, -0.255),
    joint("ArmR_Fore", "ArmR_Upper", 3.727, 5.074, 0.292),
    joint("ArmR_Hand", "ArmR_Fore", 3.75, 3.75, -1),
    joint("ArmL_Upper", "Chest", -2.796, 6.577, -0.255),
    joint("ArmL_Fore", "ArmL_Upper", -3.341, 4.809, -0.263),
    joint("ArmL_Hand", "ArmL_Fore", -2.859, 4.15, -1.923),
    joint("LegR_Thigh", "Hips", 1.131, 3.5, 0),
    joint("LegR_Shin", "LegR_Thigh", 1.296, 1.992, -0.317),
    joint("LegR_Foot", "LegR_Shin", 1.35, 0.55, 0.25),
    joint("LegL_Thigh", "Hips", -1.131, 3.5, 0),
    joint("LegL_Shin", "LegL_Thigh", -1.285, 2.089, -0.623),
    joint("LegL_Foot", "LegL_Shin", -1.35, 0.55, -0.45),
    joint("SkirtF", "Hips", 0, 3.85, -1.363),
    joint("SkirtB", "Hips", 0, 3.85, 1.363),
    joint("SkirtR", "Hips", 2.184, 3.85, 0),
    joint("SkirtL", "Hips", -2.184, 3.85, 0),
    joint("Shield", "ArmL_Hand", -2.75, 4, -2.3),
}) :: { Joint }

-- The glaive's blade begins and ends so far along it from the hand; the shield is so wide and
-- tall, with the hand in its middle.
SentinelRig.Blade = table.freeze({ 4.7, 8.45 }) :: { number }
SentinelRig.Face = table.freeze({ 3.2, 5.5 }) :: { number }

return table.freeze(SentinelRig)
