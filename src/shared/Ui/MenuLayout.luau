--!strict

--[[
    How a big menu fits the screen: the frame of light, the tabs on top of it, the list on the
    left and the page on the right. On a phone the menu fills the screen and its letters grow;
    on a phone held upright the page goes under the list.

    Everything is in the menu's own units, before its UIScale. Pure maths, so it can be tested.
]]

local HudLayout = require("./HudLayout")

export type Box = { x: number, y: number, width: number, height: number }
export type MenuLayout = {
    scale: number,
    -- True when the letters are the bigger ones for small screens.
    small: boolean,
    -- The frame with its smoke, and the line of light inside it.
    frame: Box,
    line: Box,
    -- How big the corners of the frame are drawn (1 = as on a computer).
    corner: number,
    -- The first tab. The rest follow to the right with `gap` between them.
    tab: Box,
    tabGap: number,
    -- The size of the words on the tabs: smaller where a tab is narrow.
    tabLetters: number,
    -- The middle of the close button, and its size.
    closeX: number,
    closeY: number,
    closeSize: number,
    list: Box,
    page: Box,
    -- What the size of every letter is multiplied by.
    letters: number,
}

-- How wide "Discoveries" is for each point of its size.
local WIDEST_TAB = 4.35

local MenuLayout = {}

MenuLayout.Width = 1000
MenuLayout.Height = 600
-- How far inside the frame the line runs, and the room between the line and the words.
MenuLayout.Line = 26
MenuLayout.Room = 26

--[[
    `width` and `height` are the screen's in points. `barHeight` is the strip of Roblox's own
    buttons at the top and `barStart` where it is free again, to the right of those buttons.
]]
function MenuLayout.compute(
    width: number,
    height: number,
    tabs: number,
    barStart: number,
    barHeight: number
): MenuLayout
    local hud = HudLayout.compute(width, height)
    local scale = hud.scale
    local W, H = width / scale, height / scale
    local small = hud.compact
    local tabHeight = if small then 60 else 50
    local corner = if small then 1.35 else 1
    local inset = MenuLayout.Line * corner

    local frame: Box
    if hud.portrait then
        local top = barHeight / scale + tabHeight - inset + 6
        local frameHeight = math.min(H - top - 20, 1080)
        frame = { x = 12, y = top, width = W - 24, height = frameHeight }
    elseif small then
        local frameWidth = math.min(W - 40, 1190)
        local frameHeight = math.min(H - 52, 660)
        frame = {
            x = (W - frameWidth) / 2,
            y = math.max(44, (H - frameHeight) / 2),
            width = frameWidth,
            height = frameHeight,
        }
    else
        frame = {
            x = (W - MenuLayout.Width) / 2,
            y = (H - MenuLayout.Height) / 2 + 16,
            width = MenuLayout.Width,
            height = MenuLayout.Height,
        }
    end
    local line: Box = {
        x = frame.x + inset,
        y = frame.y + inset,
        width = frame.width - inset * 2,
        height = frame.height - inset * 2,
    }

    local closeSize = if small then 66 else 44
    local tabGap = if small then 8 else 8
    -- The tabs stand on the line. On a phone in its usual place they share the strip at the
    -- top with Roblox's own buttons, so they begin after those.
    local tabX = line.x + 30
    if small and not hud.portrait then
        tabX = math.max(tabX, barStart / scale + 8)
    end
    local free = line.x + line.width - closeSize / 2 - 10 - tabX
    local tabWidth = math.min(if small then 156 else 158, (free - tabGap * (tabs - 1)) / math.max(tabs, 1))
    local tab: Box = { x = tabX, y = line.y - tabHeight + 3, width = tabWidth, height = tabHeight }

    local room = if small then 18 else MenuLayout.Room
    local top = line.y + (if small then 18 else 24)
    local bottom = line.y + line.height - (if small then 14 else 22)
    local list: Box, page: Box
    if hud.portrait then
        local half = (bottom - top - 24) * 0.46
        list = { x = line.x + room, y = top, width = line.width - room * 2, height = half }
        page = {
            x = line.x + room,
            y = top + half + 24,
            width = line.width - room * 2,
            height = bottom - top - half - 24,
        }
    else
        local gap = if small then 44 else 54
        local listWidth = (line.width - room * 2 - gap) * 0.49
        list = { x = line.x + room, y = top, width = listWidth, height = bottom - top }
        page = {
            x = line.x + room + listWidth + gap,
            y = top,
            width = line.width - room * 2 - gap - listWidth,
            height = bottom - top,
        }
    end

    return {
        scale = scale,
        small = small,
        frame = frame,
        line = line,
        corner = corner,
        tab = tab,
        tabGap = tabGap,
        tabLetters = if small then math.clamp(math.floor((tabWidth - 14) / WIDEST_TAB), 14, 26) else 20,
        closeX = line.x + line.width,
        closeY = line.y,
        closeSize = closeSize,
        list = list,
        page = page,
        letters = if small then 1.35 else 1,
    }
end

return table.freeze(MenuLayout)
