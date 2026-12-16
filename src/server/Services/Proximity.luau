--!strict

--[[
    Shared helpers for ProximityPrompt-driven actions.
]]

local Proximity = {}

-- Distance in studs from the player's character to the closest point of the part,
-- or math.huge if the character is missing.
function Proximity.distanceTo(player: Player, part: BasePart): number
    local character = player.Character
    if character == nil then
        return math.huge
    end
    local root = character:FindFirstChild("HumanoidRootPart")
    if root == nil or not root:IsA("BasePart") then
        return math.huge
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid == nil or humanoid.Health <= 0 then
        return math.huge
    end
    local closest = part:GetClosestPointOnSurface(root.Position)
    return (closest - root.Position).Magnitude
end

-- Creates a prompt on the part. The server checks distance itself as well,
-- because a prompt's own distance limit is only enforced by the client.
function Proximity.createPrompt(
    part: BasePart,
    actionText: string,
    objectText: string,
    holdSeconds: number,
    maxDistance: number
): ProximityPrompt
    local prompt = Instance.new("ProximityPrompt")
    prompt.ActionText = actionText
    prompt.ObjectText = objectText
    prompt.HoldDuration = holdSeconds
    prompt.MaxActivationDistance = maxDistance
    prompt.RequiresLineOfSight = false
    prompt.Parent = part
    return prompt
end

return Proximity
