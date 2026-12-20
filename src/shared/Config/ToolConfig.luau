--!strict

--[[
    The two things a Restorer carries: the weapon (the Restorer's Blade, or bare fists
    before the Groundskeeper grants it) and the Restorer's Pick for mining. One is in the
    hand; the other hangs on the back. The character's "HeldTool" attribute says which.

    Mining with a Mine prompt takes the pick out by itself, and striking draws the
    weapon, so nobody has to swap by hand (keys 1 and 2, or the Swap button, also do it).
]]

export type HeldTool = "Weapon" | "Pick"

-- One mining swing, layered on the walk/idle: degrees for the right shoulder (forward,
-- up is positive), elbow and waist (lean forward is positive), at times in seconds.
export type SwingKey = { t: number, arm: number, elbow: number, lean: number }

local ToolConfig = {
    Attribute = "HeldTool",
    Default = "Weapon" :: HeldTool,
    -- Character attribute set while the server sees a Mine prompt held: where the node is.
    MiningAttribute = "MiningAt",
    -- Wind up overhead, bring the pick down hard, a short recoil, back to ready.
    Swing = table.freeze({
        table.freeze({ t = 0, arm = 25, elbow = 20, lean = 0 }) :: SwingKey,
        table.freeze({ t = 0.26, arm = 165, elbow = 55, lean = -8 }) :: SwingKey,
        table.freeze({ t = 0.38, arm = 40, elbow = 5, lean = 14 }) :: SwingKey,
        table.freeze({ t = 0.46, arm = 52, elbow = 12, lean = 11 }) :: SwingKey,
        table.freeze({ t = 0.68, arm = 25, elbow = 20, lean = 0 }) :: SwingKey,
    }),
    -- When in the swing the pick strikes the rock (sparks, chips, sound).
    SwingImpactAt = 0.38,
    -- Reaching behind the back on a swap: up and over the right shoulder for the sword's
    -- hilt, or back and down to the right hip for the pick's handle. Degrees for the
    -- right shoulder (forward/up, then out to the side) and the elbow.
    ReachShoulder = table.freeze({ arm = 168, out = 18, elbow = 115 }),
    ReachHip = table.freeze({ arm = -50, out = 14, elbow = 45 }),
    -- Out to the tool, a moment's grip, then back.
    ReachOutSeconds = 0.15,
    ReachHoldSeconds = 0.08,
    ReachBackSeconds = 0.2,
}

-- The reach's length.
function ToolConfig.reachSeconds(): number
    return ToolConfig.ReachOutSeconds + ToolConfig.ReachHoldSeconds + ToolConfig.ReachBackSeconds
end

--[[
    The reach at `t` seconds: the shoulder (arm, out) and elbow angles of the full reach,
    and how far into it the arm is (0 at rest to 1 at the tool), eased.
]]
function ToolConfig.sampleReach(t: number, toShoulder: boolean): (number, number, number, number)
    local target = if toShoulder then ToolConfig.ReachShoulder else ToolConfig.ReachHip
    local weight
    if t <= 0 then
        weight = 0
    elseif t < ToolConfig.ReachOutSeconds then
        weight = t / ToolConfig.ReachOutSeconds
    elseif t < ToolConfig.ReachOutSeconds + ToolConfig.ReachHoldSeconds then
        weight = 1
    else
        local back = (t - ToolConfig.ReachOutSeconds - ToolConfig.ReachHoldSeconds) / ToolConfig.ReachBackSeconds
        weight = 1 - math.min(back, 1)
    end
    weight = weight * weight * (3 - 2 * weight)
    return target.arm, target.out, target.elbow, weight
end

function ToolConfig.isHeldTool(value: unknown): boolean
    return value == "Weapon" or value == "Pick"
end

function ToolConfig.held(value: unknown): HeldTool
    return if value == "Pick" then "Pick" else "Weapon"
end

-- The swing's length.
function ToolConfig.swingSeconds(): number
    return ToolConfig.Swing[#ToolConfig.Swing].t
end

-- The pose at `t` seconds into a swing (eased between keys); rest after the end.
function ToolConfig.sampleSwing(t: number): (number, number, number)
    local keys = ToolConfig.Swing
    if t <= 0 then
        local first = keys[1]
        return first.arm, first.elbow, first.lean
    end
    for i = 2, #keys do
        local a, b = keys[i - 1], keys[i]
        if t <= b.t then
            local alpha = (t - a.t) / (b.t - a.t)
            -- Smoothstep: no jolts at the keys.
            alpha = alpha * alpha * (3 - 2 * alpha)
            return a.arm + (b.arm - a.arm) * alpha,
                a.elbow + (b.elbow - a.elbow) * alpha,
                a.lean + (b.lean - a.lean) * alpha
        end
    end
    local last = keys[#keys]
    return last.arm, last.elbow, last.lean
end

return table.freeze(ToolConfig)
