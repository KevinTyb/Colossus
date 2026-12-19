--!strict

--[[
    The look of the Restorer's Blade aura. The red is the starting colour; aura colours
    will be cosmetics later (M7), set per sword through its AuraColor attribute. The red
    is a warm ember, kept clear of the corruption magenta (#E8345F) in the art bible.

    The aura grows in stages, one every two levels: at level 1 it is barely there, a
    faint spiral round the bottom of the blade; each stage it is a little brighter and
    climbs further up the blade, and the haze round the blade only shows from stage 3.
    The sword's own design always shows through. At the top level, once the player has
    seen the blade awaken (flag SeenBladeAwakening), a dark spiral turns the other way through
    the red one: the fused aura.
]]

export type Stage = {
    -- How see-through the red spiral is.
    spiral: number,
    -- How much of the blade's length the spiral climbs, from the guard (0 to 1).
    reach: number,
    -- How see-through the haze round the blade is (1 = hidden).
    shell: number,
    -- Turns per second of the spiral round the blade.
    spin: number,
}

local stages: { Stage } = {
    -- Stage 0 is level 1, stage 5 the top level (10).
    { spiral = 0.9, reach = 0.3, shell = 1, spin = 0.3 },
    { spiral = 0.82, reach = 0.45, shell = 1, spin = 0.38 },
    { spiral = 0.74, reach = 0.6, shell = 1, spin = 0.46 },
    { spiral = 0.64, reach = 0.75, shell = 0.985, spin = 0.54 },
    { spiral = 0.54, reach = 0.9, shell = 0.975, spin = 0.62 },
    { spiral = 0.42, reach = 1, shell = 0.96, spin = 0.7 },
}
table.freeze(stages)

local SwordConfig = {}

-- Colours as hex (Color3.fromHex where used), so this module also loads in Lune tests.
SwordConfig.AuraColorHex = "#FF4A2E"
-- The dark half of the fused aura, and how see-through it is once fully fused.
SwordConfig.DarkColorHex = "#140A12"
SwordConfig.DarkTransparency = 0.3
-- Charging an attack spins the spiral up to this many times faster.
SwordConfig.ChargeSpinScale = 4
SwordConfig.stages = stages

-- The aura stage for a level: one more every two levels (level 1 = 0, level 10 = 5).
function SwordConfig.stageFor(level: number): number
    return math.clamp(math.floor(level / 2), 0, #stages - 1)
end

function SwordConfig.stage(level: number): Stage
    return stages[SwordConfig.stageFor(level) + 1]
end

-- Radians per second the spiral turns at a level, while charging `charge` (0 to 1).
function SwordConfig.spinSpeed(level: number, charge: number): number
    return SwordConfig.stage(level).spin * math.pi * 2 * (1 + (SwordConfig.ChargeSpinScale - 1) * charge)
end

return table.freeze(SwordConfig)
