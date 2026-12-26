--!strict

--[[
    How the HUD fits the screen: a scale for small screens, whether to use the compact
    layout (storage collapsed) and whether to stack the panels for portrait phones.
    Pure maths on the viewport size, so it can be tested.
]]

export type Layout = {
    scale: number,
    compact: boolean,
    portrait: boolean,
}

local HudLayout = {}

-- The screen size the HUD was designed at; other screens scale from it.
HudLayout.DesignWidth = 1280
HudLayout.DesignHeight = 720
HudLayout.MinScale = 0.6
-- Big screens draw it a little larger, so the letters stay easy to read.
HudLayout.MaxScale = 1.25
-- Below this width or height (in screen points) the storage starts collapsed.
HudLayout.CompactWidth = 1100
HudLayout.CompactHeight = 600

-- `width` and `height` are the viewport size in screen points.
function HudLayout.compute(width: number, height: number): Layout
    local portrait = height > width
    -- Portrait phones fit by width; landscape screens by whichever side is tighter.
    local fit = if portrait
        then width / HudLayout.DesignHeight
        else math.min(width / HudLayout.DesignWidth, height / HudLayout.DesignHeight)
    local scale = math.clamp(fit, HudLayout.MinScale, HudLayout.MaxScale)
    local compact = portrait or width < HudLayout.CompactWidth or height < HudLayout.CompactHeight
    return { scale = scale, compact = compact, portrait = portrait }
end

-- The width available to the HUD in its own (unscaled) units.
function HudLayout.unscaledWidth(width: number, layout: Layout): number
    return width / layout.scale
end

return HudLayout
