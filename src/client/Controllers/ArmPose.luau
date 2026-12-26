--!strict

--[[
    Adds a pose to a character's arm on top of whatever the Animator plays (standing, walking).
    Call it in Stepped: the Animator has written the joints by then, and physics has not read
    them yet. R15 only; other rigs have no such joints.
]]

local ArmPose = {}

-- A character joint: a Motor6D or an AnimationConstraint, both of which have Transform.
export type Joint = any

-- What this last added to each joint, so it comes off again when the Animator didn't rewrite
-- that joint this frame (otherwise the pose would pile up).
local applied: { [Joint]: { set: CFrame, extra: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

function ArmPose.add(joint: Joint?, extra: CFrame)
    if joint == nil then
        return
    end
    local current: CFrame = joint.Transform
    local last = applied[joint]
    if last ~= nil and current:FuzzyEq(last.set, 1e-4) then
        current *= last.extra:Inverse()
    end
    local set = current * extra
    joint.Transform = set
    applied[joint] = { set = set, extra = extra }
end

-- The joint called `name` in the limb called `part`.
function ArmPose.joint(character: Model, part: string, name: string): Joint?
    local limb = character:FindFirstChild(part)
    local found = if limb ~= nil then limb:FindFirstChild(name) else nil
    if found ~= nil and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
        return found
    end
    return nil
end

return ArmPose
