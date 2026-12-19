--!strict

--[[
    The look of the Restorer's Blade. The aura colour is the starting one; aura colours
    will be cosmetics later (M7), set per sword through its AuraColor attribute.

    The red is a warm ember, kept clear of the corruption magenta (#E8345F) the art
    bible reserves for corrupted things.
]]

local SwordConfig = {
    AuraColor = Color3.fromHex("#FF4A2E"),
    -- How see-through the spiral and the faint shell round the blade are, at level 1 and
    -- at the top level. The spiral is the aura you see; the shell is a light haze.
    SpiralTransparency = { low = 0.5, high = 0.22 },
    ShellTransparency = { low = 0.97, high = 0.9 },
    -- Turns per second of the spiral round the blade, at level 1 and the top level.
    -- It always turns; charging an attack spins it up to ChargeSpinScale times faster.
    SpinLow = 0.35,
    SpinHigh = 0.8,
    ChargeSpinScale = 4,
}

-- How strong the aura is at a level, 0 at level 1 to 1 at `maxLevel`.
function SwordConfig.strength(level: number, maxLevel: number): number
    return math.clamp((level - 1) / math.max(maxLevel - 1, 1), 0, 1)
end

function SwordConfig.spiralTransparency(strength: number): number
    local t = SwordConfig.SpiralTransparency
    return t.low + (t.high - t.low) * strength
end

function SwordConfig.shellTransparency(strength: number): number
    local t = SwordConfig.ShellTransparency
    return t.low + (t.high - t.low) * strength
end

-- Radians per second the spiral turns.
function SwordConfig.spinSpeed(strength: number, charge: number): number
    local turns = SwordConfig.SpinLow + (SwordConfig.SpinHigh - SwordConfig.SpinLow) * strength
    return turns * math.pi * 2 * (1 + (SwordConfig.ChargeSpinScale - 1) * charge)
end

return table.freeze(SwordConfig)
