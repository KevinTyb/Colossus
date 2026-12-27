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

-- A place on the screen in the HUD's own (unscaled) units: the middle of its top edge, and its width.
export type BarPlace = { x: number, y: number, width: number }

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

-- Room for a boss's bar with its name over it.
HudLayout.BossBarHeight = 48
local BOSS_BAR_WIDEST = 700
-- On a small screen: right of the player's own health, and under the strip along the top.
local BESIDE_HEALTH, UNDER_STRIP = 396, 102
-- On a phone held upright: under what to do next.
local UNDER_NEXT_STEP = 336

--[[
    Where a boss's bar goes. Low in the middle where there is room; a small screen has the
    buttons for both thumbs down there, so it goes to the top.
]]
function HudLayout.bossBar(width: number, height: number): BarPlace
    local layout = HudLayout.compute(width, height)
    local wide, high = width / layout.scale, height / layout.scale
    if layout.portrait then
        return { x = wide / 2, y = UNDER_NEXT_STEP, width = math.min(wide - 60, BOSS_BAR_WIDEST) }
    elseif layout.compact then
        local room = wide - 40 - BESIDE_HEALTH
        return { x = BESIDE_HEALTH + room / 2, y = UNDER_STRIP, width = math.min(room, BOSS_BAR_WIDEST) }
    end
    return { x = wide / 2, y = high - 22 - HudLayout.BossBarHeight, width = BOSS_BAR_WIDEST }
end

-- Where a line about a run stands (the dungeon's room and clock): at the top, and under the
-- boss's bar where that is there.
function HudLayout.runLine(width: number, height: number): { x: number, y: number }
    local bar = HudLayout.bossBar(width, height)
    local high = height / HudLayout.compute(width, height).scale
    return { x = bar.x, y = if bar.y > high / 2 then 16 else bar.y + HudLayout.BossBarHeight + 6 }
end

--[[
    How wide a card of writing is, for its longest line of so many letters: wide enough for a
    short line to stay whole, and never wider than the screen or than is easy to read.
]]
function HudLayout.cardWidth(width: number, height: number, longest: number): number
    local wide = width / HudLayout.compute(width, height).scale
    local widest = math.min(820, wide - 32)
    return math.clamp(longest * 8.4 + 100, math.min(540, widest), widest)
end

-- How big the letters across the whole screen are ("THE CORRUPTED WARDEN IS NO MORE"), so that
-- this many fit on one line.
function HudLayout.bannerLetters(width: number, height: number, count: number): number
    local wide = width / HudLayout.compute(width, height).scale
    -- A capital of the title letters is this wide for its size, with the spaces counted in.
    return math.floor(math.min(50, (wide - 40) / (math.max(count, 1) * 0.57)))
end

return HudLayout
