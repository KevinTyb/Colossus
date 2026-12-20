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
}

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
