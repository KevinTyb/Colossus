--!strict

--[[
    The pictures Echo's message is told in (M4, docs 18-Echo.md): lines of light in the air over
    the crystal. Pure: tested in Lune.

    Kevin's call (26 Dec 2026): the owl only makes owl noises. So what it has kept all this time
    is shown and not spoken.

    A picture is a list of lines, and some of them move while it is shown: the hand closes, the
    other one goes away with the light. x is to the right and y up, each about -1.6 to 1.6 and
    -1 to 1. However far along a picture is, it has the same lines in the same order.
]]

export type PictureId = "Keeper" | "Hands" | "Left" | "Right" | "Desert" | "Owl"

export type Stroke = {
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    -- The light itself, and what is lit by it: drawn in gold.
    gold: boolean,
}

local LightPictures = {}

type Page = { Stroke }

local function line(page: Page, x1: number, y1: number, x2: number, y2: number, gold: boolean?)
    local stroke: Stroke = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, gold = gold == true }
    table.insert(page, stroke)
end

-- Lines from each point to the next: { x, y, x, y, ... }.
local function through(page: Page, points: { number }, gold: boolean?)
    for i = 1, #points - 3, 2 do
        line(page, points[i], points[i + 1], points[i + 2], points[i + 3], gold)
    end
end

local function smooth(x: number): number
    local k = math.clamp(x, 0, 1)
    return k * k * (3 - 2 * k)
end

--[[
    A hand standing on its wrist, palm up, like the one the Warden's field lies in: five long
    fingers that close over the middle of it. `curl` is 0 for open and 1 for closed. `thumb` is
    the side its thumb is on.
]]
local FINGERS = {
    -- From where on the palm, how far it leans out when open, how much further in each of its
    -- bones goes when it is closed (degrees), and how long it is.
    { x = -0.3, y = 0.02, lean = 58, bends = 46, long = 0.72 },
    { x = -0.24, y = 0.2, lean = 28, bends = 33, long = 0.86 },
    { x = -0.05, y = 0.26, lean = 7, bends = 13, long = 0.88 },
    { x = 0.13, y = 0.23, lean = -13, bends = 22, long = 0.84 },
    { x = 0.27, y = 0.13, lean = -36, bends = 39, long = 0.72 },
}
local BONES = { 0.44, 0.32, 0.24 }

local function hand(page: Page, x: number, y: number, size: number, thumb: number, curl: number)
    local flip = -thumb
    local function at(px: number, py: number): (number, number)
        return x + px * size * -flip, y + py * size
    end
    local function stretch(points: { number })
        local moved: { number } = {}
        for i = 1, #points, 2 do
            local px, py = at(points[i], points[i + 1])
            table.insert(moved, px)
            table.insert(moved, py)
        end
        through(page, moved)
    end
    -- The wrist and the palm, open at the bottom.
    stretch({ -0.13, -0.6, -0.15, -0.36, -0.3, 0.02, -0.24, 0.2, -0.05, 0.26, 0.13, 0.23, 0.27, 0.13 })
    stretch({ 0.27, 0.13, 0.2, -0.32, 0.17, -0.6 })
    for _, finger in FINGERS do
        local px, py = finger.x, finger.y
        -- It closes towards the middle, each bone further than the one before.
        local inward = if finger.lean > 0 then -1 else 1
        local angle = finger.lean + inward * -6 * (1 - curl)
        for i, share in BONES do
            angle += inward * curl * finger.bends * (if i == 1 then 0.35 else 1.15)
            -- (Seen from the front, a finger that closes looks shorter.)
            local long = finger.long * share * (1 - 0.2 * curl)
            local way = math.rad(90 + angle)
            local nx, ny = px + math.cos(way) * long, py + math.sin(way) * long
            local ax, ay = at(px, py)
            local bx, by = at(nx, ny)
            line(page, ax, ay, bx, by)
            px, py = nx, ny
        end
    end
end

-- The light: a small cut stone with rays round it.
local function light(page: Page, x: number, y: number, size: number)
    through(page, { x, y + size, x + size * 0.62, y, x, y - size, x - size * 0.62, y, x, y + size }, true)
    for _, way in { 0, 60, 120, 180, 240, 300 } do
        local dx, dy = math.cos(math.rad(way + 30)), math.sin(math.rad(way + 30))
        line(page, x + dx * size * 1.5, y + dy * size * 1.5, x + dx * size * 2.1, y + dy * size * 2.1, true)
    end
end

-- Dunes: long low slopes, each with a sharp side.
local function dunes(page: Page, y: number)
    through(page, { -1.6, y, -1.05, y + 0.16, -0.86, y + 0.02, -0.2, y + 0.24, 0.02, y + 0.05 })
    through(page, { 0.02, y + 0.05, 0.66, y + 0.2, 0.84, y + 0.02, 1.6, y + 0.12 })
    through(page, { -1.3, y - 0.2, -0.5, y - 0.06, -0.3, y - 0.18, 0.7, y - 0.04, 1.3, y - 0.2 })
end

local function star(page: Page, x: number, y: number, size: number)
    line(page, x - size, y, x + size, y)
    line(page, x, y - size, x, y + size)
end

local draw: { [PictureId]: (page: Page, share: number) -> () } = {
    -- Somebody in a robe, with a small owl on their hand.
    Keeper = function(page: Page, share: number)
        local lift = 0.06 * smooth(share)
        line(page, -1.2, -0.8, 1.2, -0.8)
        -- The robe and the hood.
        through(page, { -0.5, -0.8, -0.34, -0.1, -0.2, 0.18, -0.24, 0.42, -0.06, 0.62, 0.1, 0.44, 0.08, 0.18 })
        through(page, { 0.08, 0.18, 0.2, -0.1, 0.3, -0.8 })
        line(page, -0.12, 0.4, 0.02, 0.4)
        -- The arm, held out.
        through(page, { 0.1, 0.12, 0.36, -0.02 + lift, 0.66, 0.1 + lift })
        through(page, { 0.16, -0.1, 0.4, -0.16 + lift, 0.66, 0.1 + lift })
        -- The owl.
        local x, y = 0.68, 0.12 + lift
        through(page, {
            x - 0.1,
            y,
            x - 0.15,
            y + 0.2,
            x - 0.15,
            y + 0.42,
            x,
            y + 0.34,
            x + 0.15,
            y + 0.42,
            x + 0.15,
            y + 0.2,
            x + 0.1,
            y,
            x - 0.1,
            y,
        })
        line(page, x - 0.08, y + 0.25, x - 0.04, y + 0.25, true)
        line(page, x + 0.04, y + 0.25, x + 0.08, y + 0.25, true)
    end,
    -- Both of them, open, and the light between them.
    Hands = function(page: Page, share: number)
        local rise = 0.12 * smooth(share)
        hand(page, -0.78, -0.3 + rise, 0.95, 1, 0.12)
        hand(page, 0.78, -0.3 + rise, 0.95, -1, 0.12)
        light(page, 0, 0.42 + rise, 0.13)
    end,
    -- The left one closes, with the valley in its palm.
    Left = function(page: Page, share: number)
        hand(page, 0, -0.42, 1.25, 1, smooth((share - 0.25) / 0.55))
        through(page, { -0.3, -0.12, -0.17, 0.1, -0.08, -0.02, 0.06, 0.2, 0.17, 0.02, 0.24, 0.08, 0.32, -0.08 }, true)
    end,
    -- The other goes away over the sand, with the light.
    Right = function(page: Page, share: number)
        local k = smooth(share)
        local x, y, size = -0.7 + 1.35 * k, 0.02 + 0.08 * k, 0.95 - 0.35 * k
        hand(page, x, y, size, -1, 0.42)
        light(page, x, y + 0.62 * size, 0.13 * size)
        dunes(page, -0.72)
    end,
    -- Only the sand and the night, and far off, small, the hand.
    Desert = function(page: Page, share: number)
        dunes(page, -0.6)
        hand(page, 1.02 + 0.08 * share, -0.26, 0.3, -1, 0.42)
        light(page, 1.02 + 0.08 * share, -0.07, 0.045)
        star(page, -1.2, 0.62, 0.05)
        star(page, -0.62, 0.3, 0.035)
        star(page, -0.1, 0.74, 0.06)
        star(page, 0.44, 0.44, 0.035)
        star(page, 0.9, 0.8, 0.045)
        star(page, 1.4, 0.36, 0.05)
    end,
    -- An owl, opening its wings.
    Owl = function(page: Page, share: number)
        local open = smooth(share / 0.45)
        through(page, {
            -0.16,
            -0.5,
            -0.27,
            -0.2,
            -0.25,
            0.16,
            -0.3,
            0.56,
            -0.13,
            0.42,
            0.13,
            0.42,
            0.24,
            0.5,
            0.25,
            0.16,
            0.27,
            -0.2,
            0.16,
            -0.5,
            -0.16,
            -0.5,
        })
        line(page, -0.05, 0.16, 0, 0.06)
        line(page, 0.05, 0.16, 0, 0.06)
        -- Its eyes: one is cracked.
        through(page, { -0.19, 0.24, -0.12, 0.31, -0.05, 0.24, -0.12, 0.17, -0.19, 0.24 }, true)
        through(page, { 0.05, 0.24, 0.12, 0.31, 0.19, 0.24, 0.12, 0.17, 0.05, 0.24 }, true)
        line(page, 0.09, 0.33, 0.16, 0.15)
        for _, side in { -1, 1 } do
            for i = 1, 5 do
                local way = math.rad(-82 + (22 + 24 * i) * open)
                local long = 0.62 + 0.62 * open * math.sin(math.rad(30 + 24 * i))
                line(
                    page,
                    side * (0.26 + 0.05 * i * open),
                    0.12 + 0.02 * i,
                    side * (0.26 + 0.05 * i * open + math.cos(way) * long),
                    0.12 + 0.02 * i + math.sin(way) * long
                )
            end
        end
    end,
}

local ids: { PictureId } = { "Keeper", "Hands", "Left", "Right", "Desert", "Owl" }
LightPictures.ids = table.freeze(ids)

-- The lines of a picture, once this share of its time has gone (0 to 1).
function LightPictures.draw(id: PictureId, share: number): { Stroke }
    local page: Page = {}
    draw[id](page, math.clamp(share, 0, 1))
    return page
end

return table.freeze(LightPictures)
