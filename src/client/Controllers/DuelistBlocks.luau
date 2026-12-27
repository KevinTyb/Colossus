--!strict

--[[
    A stand-in for the swordswoman while her art isn't in the place (DuelistBody uses it then): a
    slight figure of pale stone blocks nine studs tall, one half of her left rough, in a long dark
    coat. Each block belongs to a joint of Config/DuelRig.
]]

local SMOOTH = Color3.fromHex("#CFC6B4")
local ROUGH = Color3.fromHex("#8F8676")
local COAT = Color3.fromHex("#3E4A52")
local LINING = Color3.fromHex("#A08E6C")
local HAIR = Color3.fromHex("#E6DDC8")
local GOLD = Color3.fromHex("#D9B056")
local STEEL = Color3.fromHex("#C9D2D6")
local LEATHER = Color3.fromHex("#5A4636")

export type Block = { joint: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material }

local BLOCKS: { Block } = {}

local function block(joint: string, size: { number }, at: CFrame, color: Color3, material: Enum.Material?)
    table.insert(BLOCKS, {
        joint = joint,
        size = Vector3.new(size[1], size[2], size[3]),
        at = at,
        color = color,
        material = material or Enum.Material.Limestone,
    })
end

local function by(x: number, y: number, z: number, a: number?, b: number?, c: number?): CFrame
    return CFrame.new(x, y, z) * CFrame.Angles(math.rad(a or 0), math.rad(b or 0), math.rad(c or 0))
end

block("Hips", { 1.25, 0.8, 0.8 }, by(0, 0.1, 0), COAT)
block("Hips", { 1.35, 0.22, 0.9 }, by(0, 0.5, 0), GOLD)
block("Chest", { 1.05, 1, 0.75 }, by(0, 0.45, 0), COAT)
block("Chest", { 1.5, 1.05, 0.95 }, by(0, 1.3, 0), COAT)
-- It closes over her chest, down to the belt.
block("Chest", { 0.62, 1.6, 0.16 }, by(0.34, 1, -0.47, 0, 0, 4), COAT)
block("Chest", { 0.62, 1.6, 0.16 }, by(-0.34, 1, -0.44, 0, 0, -4), COAT)
block("Chest", { 0.1, 1.5, 0.06 }, by(0.04, 1, -0.56), GOLD)
block("Chest", { 0.75, 0.42, 0.85 }, by(0.82, 1.82, 0, 0, 0, -12), SMOOTH)
-- Her left shoulder never got further than this.
block("Chest", { 0.95, 0.75, 1.05 }, by(-0.88, 1.85, 0, 8, 12, 18), ROUGH)
-- A high collar.
block("Chest", { 1, 0.5, 0.16 }, by(0, 2.1, 0.42, 14), COAT)
block("Neck", { 0.42, 0.5, 0.42 }, by(0, 0.18, 0), SMOOTH)
block("Head", { 0.78, 1.02, 0.85 }, by(0.03, 0.55, -0.05), SMOOTH)
-- The half of her face that is still in the stone.
block("Head", { 0.36, 0.9, 0.75 }, by(-0.3, 0.6, -0.1, 0, 8, 4), ROUGH)
block("Head", { 0.86, 0.42, 0.98 }, by(0, 0.98, 0.08, 8), HAIR)
block("Head", { 0.86, 0.95, 0.4 }, by(0, 0.55, 0.42), HAIR)
-- Loose strands beside each other, thinner towards the end.
for i = 1, 4 do
    local thin = 1.12 - i * 0.14
    block(`Hair_{i}`, { 0.24 * thin, 1.26, 0.26 * thin }, by(0.02, -0.55, 0.04), HAIR)
    block(`Hair_{i}`, { 0.17 * thin, 1.22, 0.18 * thin }, by(0.27, -0.52, 0, 2, 0, -5), HAIR)
    block(`Hair_{i}`, { 0.16 * thin, 1.2, 0.17 * thin }, by(-0.25, -0.54, 0.02, -2, 0, 6), HAIR)
end
for _, side in { "R", "L" } do
    local color = if side == "R" then SMOOTH else ROUGH
    local thick = if side == "R" then 1 else 1.18
    block(`Arm{side}_Upper`, { 0.5 * thick, 1.5, 0.52 * thick }, by(0, -0.7, 0), if side == "R" then COAT else ROUGH)
    block(`Arm{side}_Fore`, { 0.46 * thick, 1.4, 0.48 * thick }, by(0, -0.68, 0), color)
    block(`Arm{side}_Hand`, { 0.3 * thick, 0.55, 0.42 * thick }, by(0, -0.32, 0), color)
    block(`Leg{side}_Thigh`, { 0.66, 2.1, 0.72 }, by(0, -1, 0), if side == "R" then COAT else ROUGH)
    block(`Leg{side}_Shin`, { 0.52 * thick, 2.1, 0.58 * thick }, by(0, -1.02, 0), color)
    block(`Leg{side}_Foot`, { 0.5, 0.36, 1.1 }, by(0, -0.2, -0.25), color)
end
for _, name in { "CoatR", "CoatM", "CoatL" } do
    local wide = if name == "CoatM" then 0.8 else 0.62
    for i = 1, 3 do
        block(`{name}_{i}`, { wide + i * 0.08, 1.28, 0.12 }, by(0, -0.6, 0), COAT)
        block(`{name}_{i}`, { wide + i * 0.08 - 0.1, 1.26, 0.06 }, by(0, -0.6, -0.07), LINING)
    end
end
-- Its two skirts in front, over her thighs.
for _, name in { "CoatFR", "CoatFL" } do
    for i = 1, 2 do
        block(`{name}_{i}`, { 0.62 + i * 0.05, 1.36, 0.12 }, by(0, -0.62, 0), COAT)
        block(`{name}_{i}`, { 0.52 + i * 0.05, 1.34, 0.06 }, by(0, -0.62, 0.07), LINING)
    end
end
block("Sword", { 0.16, 0.2, 1.7 }, by(0, 0, 0.05), LEATHER, Enum.Material.Wood)
block("Sword", { 0.14, 0.7, 0.16 }, by(0, 0, -0.85), GOLD, Enum.Material.Metal)
block("Sword", { 0.1, 0.42, 4 }, by(0, 0, -2.9), STEEL, Enum.Material.Metal)
block("Sword", { 0.08, 0.36, 3.8 }, by(0, 0.16, -6.75, 4), STEEL, Enum.Material.Metal)

return table.freeze({ Blocks = BLOCKS })
