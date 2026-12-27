--!strict

--[[
    A stand-in for the Scrap King while his art isn't in the place (JointBody uses it then): rusted
    plates, dark iron fists and a furnace in his chest, 10.5 studs tall. Each block belongs to a
    joint of Config/KingRig.
]]

local JointBody = require(script.Parent.JointBody)

local RUST = Color3.fromHex("#8A4A2A")
local RUST_PALE = Color3.fromHex("#A8623A")
local STEEL = Color3.fromHex("#8C8177")
local IRON = Color3.fromHex("#3A3C42")
local EMBER = Color3.fromHex("#FF8A2C")

local BLOCKS: { JointBody.Block } = {}

local function block(joint: string, size: { number }, at: CFrame, color: Color3, material: Enum.Material?)
    table.insert(BLOCKS, {
        joint = joint,
        size = Vector3.new(size[1], size[2], size[3]),
        at = at,
        color = color,
        material = material or Enum.Material.CorrodedMetal,
    })
end

local function by(x: number, y: number, z: number, a: number?, b: number?, c: number?): CFrame
    return CFrame.new(x, y, z) * CFrame.Angles(math.rad(a or 0), math.rad(b or 0), math.rad(c or 0))
end

-- From one joint to the next, for a piece of an arm: its -Z goes there.
local function along(x: number, y: number, z: number): CFrame
    return CFrame.lookAt(Vector3.zero, Vector3.new(x, y, z))
end

block("Base", { 3.4, 2, 2.6 }, by(0, -0.4, 0), STEEL)
block("Base", { 3.8, 1.1, 0.5 }, by(0, -0.9, -1.3, -8), RUST)
block("Base", { 3.7, 0.5, 2.8 }, by(0, 0.5, 0), IRON)
block("Waist", { 3, 2, 2.2 }, by(0, 0.9, -0.3, -20), STEEL)
block("Waist", { 4.2, 2.2, 2.6 }, by(0, 2.6, -0.9, -20), RUST)
block("Waist", { 2, 1.9, 0.3 }, by(0, 1.5, -1.6, -20), IRON)
for i = -1, 1 do
    block("Waist", { 0.32, 1.5, 0.3 }, by(i * 0.52, 1.5, -1.7, -20), EMBER, Enum.Material.Neon)
end
block("Waist", { 3.2, 1.2, 1.2 }, by(0, 3.3, 0.3, -30), STEEL)
block("Neck", { 1.1, 1.2, 1.1 }, by(0, 0.3, 0), IRON)
block("Neck", { 1.7, 1.7, 1.7 }, by(0, 1.4, -0.1), STEEL)
block("Neck", { 1.9, 0.45, 1.9 }, by(0, 2.3, -0.1), RUST_PALE)
for _, side in { -1, 1 } do
    block("Neck", { 0.5, 0.2, 0.2 }, by(side * 0.4, 1.35, -0.92, 0, 0, side * 6), EMBER, Enum.Material.Neon)
end
for i = -2, 2 do
    block("Neck", { 0.28, 1.4 - math.abs(i) * 0.15, 0.2 }, by(i * 0.42, 3.1, -0.85, 6, 0, -i * 7), IRON)
    block("Neck", { 0.26, 1.2, 0.2 }, by(i * 0.42, 3, 0.65, -6, 0, -i * 7), IRON)
end
block("Jaw", { 1.2, 1.1, 0.35 }, by(0, -0.35, -0.25, 6), RUST)
for _, name in { "Right", "Left" } do
    local side = if name == "Right" then 1 else -1
    local elbow, wrist = along(side * 2.235, -2.1, 0.15), along(-side * 0.625, -1.83, -2.69)
    block(`{name}UpperArm`, { 1.5, 1.5, 3.1 }, elbow * by(0, 0, -1.5), STEEL)
    block(`{name}UpperArm`, { 2.3, 0.8, 2.2 }, by(side * 0.3, 0.7, 0, 0, 0, -side * 24), RUST)
    block(`{name}UpperArm`, { 2, 0.7, 2.4 }, by(side * 0.9, 0.2, 0, 0, 0, -side * 34), RUST_PALE)
    block(`{name}LowerArm`, { 1.5, 1.6, 3.2 }, wrist * by(0, 0, -1.6), RUST)
    block(`{name}LowerArm`, { 1.9, 1.9, 0.5 }, wrist * by(0, 0, -2.6), IRON)
    block(`{name}Fist`, { 2.1, 1.7, 2.3 }, by(0, -0.75, -0.4), IRON)
    block(`{name}Fist`, { 1.7, 0.9, 0.4 }, by(0, -0.95, -1.6), RUST)
end
for i = 1, 4 do
    local wide = 4.4 - i * 0.5
    block(`Robe{i}`, { wide, 0.9, 2.3 }, by(0, -0.1, 1, 5), if i % 2 == 0 then STEEL else RUST)
    block(`Robe{i}`, { wide * 0.7, 0.35, 1.8 }, by(0.3, 0.5, 0.8, 9, 6), RUST_PALE)
    block(`Robe{i}`, { wide + 0.5, 0.25, 1.5 }, by(0, -0.35, 1.5, 4), IRON)
end
for i = 1, 3 do
    block(`Sleeper{i}`, { 1.7, 0.9, 1.5 }, by(0, 0, 0, 0, i * 20), STEEL)
    block(`Sleeper{i}`, { 0.7, 0.25, 0.2 }, by(0, 0.15, -0.8, 0, i * 20), EMBER, Enum.Material.Neon)
end

return table.freeze(BLOCKS)
