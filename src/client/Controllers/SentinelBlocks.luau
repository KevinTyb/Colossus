--!strict

--[[
    Stand-ins for the Two Sentinels while their art isn't in the place (JointBody uses them then):
    pale stone plates with copper rims over dark joints, and teal light. Each block belongs to
    a joint of Config/SentinelRig.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SentinelRig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SentinelRig"))

local JointBody = require(script.Parent.JointBody)

local STONE = Color3.fromHex("#A9B9AE")
local PALE = Color3.fromHex("#C6D2C8")
local DARK = Color3.fromHex("#39443F")
local COPPER = Color3.fromHex("#B5702F")
local TEAL = Color3.fromHex("#3EF2D0")

local NEON = Enum.Material.Neon

-- How wide each of them is made: its plates, and its limbs.
type Build = { plates: number, limbs: number }

local function by(x: number, y: number, z: number, a: number?, b: number?, c: number?): CFrame
    return CFrame.new(x, y, z) * CFrame.Angles(math.rad(a or 0), math.rad(b or 0), math.rad(c or 0))
end

local function make(joints: { SentinelRig.Joint }, build: Build): { JointBody.Block }
    local blocks: { JointBody.Block } = {}
    local at: { [string]: Vector3 } = {}
    for _, joint in joints do
        at[joint.name] = Vector3.new(joint.at[1], joint.at[2], joint.at[3])
    end
    local function block(joint: string, size: Vector3, where: CFrame, color: Color3, material: Enum.Material?)
        table.insert(blocks, {
            joint = joint,
            size = size,
            at = where,
            color = color,
            material = material or Enum.Material.Slate,
        })
    end
    -- A piece of a limb, from one joint towards the next.
    local function bone(joint: string, to: string, wide: number, color: Color3, rim: boolean)
        local way = at[to] - at[joint]
        local turn = CFrame.lookAt(Vector3.zero, way, Vector3.zAxis)
        local long = way.Magnitude
        block(joint, Vector3.new(wide, wide, long), turn * CFrame.new(0, 0, -long / 2), color)
        if rim then
            block(joint, Vector3.new(wide + 0.14, wide + 0.14, 0.18), turn * CFrame.new(0, 0, 0.2 - long), COPPER)
        end
    end
    local w, l = build.plates, build.limbs
    block("Hips", Vector3.new(1.9 * w, 0.8, 1.3 * w), by(0, 0.05, 0), DARK)
    block("Hips", Vector3.new(2.1 * w, 0.35, 1.5 * w), by(0, 0.35, 0), STONE)
    block("Chest", Vector3.new(1.8 * w, 1, 1.2 * w), by(0, 0.2, 0), DARK)
    block("Chest", Vector3.new(2.7 * w, 1.5, 1.6 * w), by(0, 1.2, 0), STONE)
    block("Chest", Vector3.new(2.3 * w, 1.1, 0.3), by(0, 1.3, -0.85 * w, 8), PALE)
    block("Chest", Vector3.new(1.9 * w, 0.14, 0.34), by(0, 0.75, -0.85 * w, 8), COPPER)
    block("Chest", Vector3.new(0.18, 0.95, 0.2), by(0, 1.3, -0.98 * w, 8), TEAL, NEON)
    block("Neck", Vector3.new(0.8, 0.5, 0.8), by(0, 0.1, 0), DARK)
    -- A hood round a dark face with light in it.
    block("Head", Vector3.new(1.7, 1.75, 1.2), by(0, 0.85, 0.25), STONE)
    block("Head", Vector3.new(1.5, 0.5, 1.7), by(0, 1.85, 0.05, 8), PALE)
    block("Head", Vector3.new(1.2, 1.4, 0.3), by(0, 0.8, -0.35), Color3.fromHex("#0E1614"))
    for _, side in { -1, 1 } do
        block("Head", Vector3.new(0.3, 1.7, 1), by(side * 0.75, 0.85, -0.2), STONE)
        block("Head", Vector3.new(0.42, 0.16, 0.1), by(side * 0.3, 1.05, -0.52, 0, 0, side * 14), TEAL, NEON)
    end
    block("Head", Vector3.new(0.15, 0.6, 0.1), by(0, 0.65, -0.52), TEAL, NEON)
    for _, side in { "R", "L" } do
        local out = if side == "R" then 1 else -1
        bone(`Arm{side}_Upper`, `Arm{side}_Fore`, 0.75 * l, DARK, false)
        block(`Arm{side}_Upper`, Vector3.new(1.5 * w, 0.6, 1.7 * w), by(out * 0.35, 0.3, 0, 0, 0, -out * 22), PALE)
        block(`Arm{side}_Upper`, Vector3.new(1.3 * w, 0.5, 1.6 * w), by(out * 0.6, -0.15, 0, 0, 0, -out * 30), STONE)
        block(
            `Arm{side}_Upper`,
            Vector3.new(1.34 * w, 0.14, 1.64 * w),
            by(out * 0.65, -0.42, 0, 0, 0, -out * 30),
            COPPER
        )
        bone(`Arm{side}_Fore`, `Arm{side}_Hand`, 0.95 * l, STONE, true)
        local way = (at[`Arm{side}_Hand`] - at[`Arm{side}_Fore`]).Unit
        block(`Arm{side}_Hand`, Vector3.new(0.75 * l, 0.8 * l, 0.8 * l), CFrame.new(way * 0.4), DARK)
        bone(`Leg{side}_Thigh`, `Leg{side}_Shin`, 0.95 * l, DARK, false)
        bone(`Leg{side}_Shin`, `Leg{side}_Foot`, 1.1 * l, STONE, true)
        block(`Leg{side}_Shin`, Vector3.new(0.9 * l, 0.9, 0.3), by(0, 0, -0.55 * l, 6), PALE)
        block(`Leg{side}_Foot`, Vector3.new(1.15 * l, 0.6, 1.7 * l), by(0, -0.3, -0.3), STONE)
    end
    local function plate(joint: string, size: Vector3, tilt: CFrame)
        block(joint, size, tilt * CFrame.new(0, -size.Y / 2, 0), PALE)
        block(joint, Vector3.new(size.X + 0.06, 0.16, size.Z + 0.06), tilt * CFrame.new(0, -size.Y, 0), COPPER)
    end
    plate("SkirtF", Vector3.new(1.2 * w, 2.1, 0.25), by(0, 0, 0, 4))
    plate("SkirtB", Vector3.new(1.7 * w, 2, 0.25), by(0, 0, 0, -4))
    plate("SkirtR", Vector3.new(0.25, 1.8, 1.3 * w), by(0, 0, 0, 0, 0, 5))
    plate("SkirtL", Vector3.new(0.25, 1.8, 1.3 * w), by(0, 0, 0, 0, 0, -5))
    return blocks
end

local GLAIVE = make(SentinelRig.Glaive, { plates = 1, limbs = 1 })
local SHIELD = make(SentinelRig.Shield, { plates = 1.32, limbs = 1.25 })

local function add(
    to: { JointBody.Block },
    joint: string,
    size: Vector3,
    at: CFrame,
    color: Color3,
    material: Enum.Material?
)
    table.insert(to, { joint = joint, size = size, at = at, color = color, material = material or Enum.Material.Slate })
end

local from, to = SentinelRig.Blade[1], SentinelRig.Blade[2]
add(GLAIVE, "Glaive", Vector3.new(0.32, from + 4.2, 0.32), by(0, (from - 4.2) / 2, 0), STONE)
add(GLAIVE, "Glaive", Vector3.new(0.4, 0.7, 0.4), by(0, -4.3, 0), COPPER)
add(GLAIVE, "Glaive", Vector3.new(0.44, 0.3, 0.44), by(0, from - 0.2, 0), COPPER)
add(GLAIVE, "Glaive", Vector3.new(0.18, 0.9, 0.4), by(0, from + 0.1, 0.55, 40), COPPER)
add(GLAIVE, "Glaive", Vector3.new(0.2, to - from - 0.9, 1.05), by(0, (from + to) / 2 - 0.35, -0.1), PALE)
add(GLAIVE, "Glaive", Vector3.new(0.16, 1.1, 0.75), by(0, to - 0.65, 0.05, -26), PALE)
add(GLAIVE, "Glaive", Vector3.new(0.24, 1.7, 0.14), by(0, (from + to) / 2 - 0.2, 0), TEAL, NEON)

local wide, tall = SentinelRig.Face[1], SentinelRig.Face[2]
add(SHIELD, "Shield", Vector3.new(wide, tall - 0.8, 0.35), by(0, 0, -0.25), STONE)
add(SHIELD, "Shield", Vector3.new(wide - 0.9, tall, 0.33), by(0, 0, -0.25), STONE)
add(SHIELD, "Shield", Vector3.new(wide + 0.08, 0.28, 0.5), by(0, 0.1, -0.28), COPPER)
for _, x in { -1, 1 } do
    for _, y in { -1, 1 } do
        add(
            SHIELD,
            "Shield",
            Vector3.new(wide * 0.36, tall * 0.36, 0.25),
            by(x * wide * 0.24, y * tall * 0.23, -0.5),
            PALE
        )
    end
end
add(SHIELD, "Shield", Vector3.new(0.18, tall * 0.34, 0.12), by(0, tall * 0.23, -0.5), TEAL, NEON)
add(SHIELD, "Shield", Vector3.new(0.18, tall * 0.34, 0.12), by(0, -tall * 0.23, -0.5), TEAL, NEON)

return table.freeze({ Glaive = GLAIVE, Shield = SHIELD })
