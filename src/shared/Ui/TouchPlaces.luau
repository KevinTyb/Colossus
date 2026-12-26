--!strict

--[[
    Where the touch buttons sit: round Roblox's own jump button, close enough for one thumb.
    Places are measured from the middle of the jump button. Pure maths, so it can be tested.
]]

export type ButtonId = "Strike" | "Sprint" | "Lock" | "Swap" | "Scan"
-- The middle of a button from the middle of the jump button, and its width and height.
export type Place = { x: number, y: number, size: number }

local TouchPlaces = {}

-- The jump button's size on a phone, which the places below were drawn for.
TouchPlaces.PhoneJump = 70
-- On a tablet the jump button is much bigger. The others grow with it, but not as much.
TouchPlaces.MostGrowth = 1.45
-- The room between the others and the button for the thing you stand by.
TouchPlaces.Air = 10

local order: { ButtonId } = { "Strike", "Sprint", "Lock", "Swap", "Scan" }
TouchPlaces.order = table.freeze(order)

local phone: { [ButtonId]: Place } = {
    Strike = { x = -81, y = -1, size = 74 },
    Sprint = { x = -147, y = 27, size = 48 },
    Lock = { x = -74, y = -68, size = 50 },
    Swap = { x = -2, y = -100, size = 50 },
    Scan = { x = -152, y = -24, size = 50 },
}

-- Roblox's jump button on a screen this big: how wide it is, and its middle from the right and
-- bottom edges. The same rule as in Roblox's own TouchJump script.
function TouchPlaces.jumpOn(width: number, height: number): (number, number, number)
    if math.min(width, height) <= 500 then
        return 70, 60, 55
    end
    return 120, 110, 150
end

-- The place of a button beside a jump button this big.
function TouchPlaces.of(id: ButtonId, jumpSize: number): Place
    local grow = math.clamp(jumpSize / TouchPlaces.PhoneJump, 0.8, TouchPlaces.MostGrowth)
    local place = phone[id]
    return { x = place.x * grow, y = place.y * grow, size = place.size * grow }
end

--[[
    Where the button for the thing you stand by goes, so it covers none of the others: its
    middle from the left edge and its foot from the bottom edge. `half` is half its width.
    In the middle where there is room, a little to the left on a short phone, and above the
    others on a phone held upright.
]]
function TouchPlaces.promptOn(width: number, height: number, half: number): (number, number)
    local jumpSize, fromRight, fromBottom = TouchPlaces.jumpOn(width, height)
    local left, top = 0, 0
    for _, id: ButtonId in order do
        local place = TouchPlaces.of(id, jumpSize)
        left = math.max(left, fromRight - place.x + place.size / 2)
        top = math.max(top, fromBottom - place.y + place.size / 2)
    end
    if height > width then
        return width / 2, top + TouchPlaces.Air
    end
    return math.max(half, math.min(width / 2, width - left - TouchPlaces.Air - half)), 14
end

return table.freeze(TouchPlaces)
