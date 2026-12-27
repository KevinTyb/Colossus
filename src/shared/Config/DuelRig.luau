--!strict

--[[
    The swordswoman's bones (Config/DuelFight): where each joint is while she stands straight
    with her arms hanging, in studs, for a body nine studs tall. She faces -Z, her feet are on
    y = 0 and her right is +X. Her art has one mesh for each, with its origin on the joint;
    without it client DuelistBlocks stands in.

    Her hair, the tails of her coat and its two skirts in front are chains: nobody poses them,
    they hang from her and swing after her (client DuelistCloth).
]]

export type Joint = { name: string, parent: string?, at: { number } }
-- A chain hangs from `on`, its joints from the top down, and ends at `tip`.
export type Chain = { on: string, joints: { string }, tip: { number } }

local function joint(name: string, parent: string?, x: number, y: number, z: number): Joint
    return table.freeze({ name = name, parent = parent, at = table.freeze({ x, y, z }) })
end

local DuelRig = {}

DuelRig.Tall = 9

-- Parents first.
DuelRig.Joints = table.freeze({
    joint("Hips", nil, 0, 4.7, 0),
    joint("Chest", "Hips", 0, 5.3, 0),
    joint("Neck", "Chest", 0, 7.35, 0.05),
    joint("Head", "Neck", 0, 7.75, 0),
    joint("ArmR_Upper", "Chest", 0.95, 7, 0),
    joint("ArmR_Fore", "ArmR_Upper", 0.95, 5.5, 0),
    joint("ArmR_Hand", "ArmR_Fore", 0.95, 4.1, 0),
    -- The middle of its grip, in her fist. It points ahead, its edge down.
    joint("Sword", "ArmR_Hand", 0.95, 3.72, 0),
    joint("ArmL_Upper", "Chest", -0.95, 7, 0),
    joint("ArmL_Fore", "ArmL_Upper", -0.95, 5.5, 0),
    joint("ArmL_Hand", "ArmL_Fore", -0.95, 4.1, 0),
    joint("LegR_Thigh", "Hips", 0.42, 4.55, 0),
    joint("LegR_Shin", "LegR_Thigh", 0.42, 2.5, 0),
    joint("LegR_Foot", "LegR_Shin", 0.42, 0.4, 0),
    joint("LegL_Thigh", "Hips", -0.42, 4.55, 0),
    joint("LegL_Shin", "LegL_Thigh", -0.42, 2.5, 0),
    joint("LegL_Foot", "LegL_Shin", -0.42, 0.4, 0),
    joint("CoatR_1", "Hips", 0.62, 4.9, 0.42),
    joint("CoatR_2", "CoatR_1", 0.72, 3.7, 0.52),
    joint("CoatR_3", "CoatR_2", 0.8, 2.5, 0.6),
    joint("CoatM_1", "Hips", 0, 4.9, 0.55),
    joint("CoatM_2", "CoatM_1", 0, 3.7, 0.7),
    joint("CoatM_3", "CoatM_2", 0, 2.5, 0.8),
    joint("CoatL_1", "Hips", -0.62, 4.9, 0.42),
    joint("CoatL_2", "CoatL_1", -0.72, 3.7, 0.52),
    joint("CoatL_3", "CoatL_2", -0.8, 2.5, 0.6),
    joint("CoatFR_1", "Hips", 0.5, 4.75, -0.46),
    joint("CoatFR_2", "CoatFR_1", 0.56, 3.5, -0.54),
    joint("CoatFL_1", "Hips", -0.5, 4.75, -0.46),
    joint("CoatFL_2", "CoatFL_1", -0.56, 3.5, -0.54),
    joint("Hair_1", "Head", 0, 8.08, 0.5),
    joint("Hair_2", "Hair_1", 0, 6.97, 0.78),
    joint("Hair_3", "Hair_2", 0, 5.83, 0.9),
    joint("Hair_4", "Hair_3", 0, 4.68, 0.95),
}) :: { Joint }

DuelRig.Chains = table.freeze({
    table.freeze({ on = "Hips", joints = { "CoatR_1", "CoatR_2", "CoatR_3" }, tip = { 0.86, 1.3, 0.66 } }),
    table.freeze({ on = "Hips", joints = { "CoatM_1", "CoatM_2", "CoatM_3" }, tip = { 0, 1.2, 0.88 } }),
    table.freeze({ on = "Hips", joints = { "CoatL_1", "CoatL_2", "CoatL_3" }, tip = { -0.86, 1.3, 0.66 } }),
    table.freeze({ on = "Hips", joints = { "CoatFR_1", "CoatFR_2" }, tip = { 0.6, 2.2, -0.58 } }),
    table.freeze({ on = "Hips", joints = { "CoatFL_1", "CoatFL_2" }, tip = { -0.6, 2.2, -0.58 } }),
    table.freeze({ on = "Head", joints = { "Hair_1", "Hair_2", "Hair_3", "Hair_4" }, tip = { 0, 3.55, 0.98 } }),
}) :: { Chain }

-- Along the sword from the middle of its grip: where the blade begins, and its point.
DuelRig.BladeFrom, DuelRig.BladeTo = 0.9, 8.6

return table.freeze(DuelRig)
