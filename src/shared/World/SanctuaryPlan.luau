--!strict

--[[
    What stands where in the sanctuary (M4, docs 18-Echo.md): the wings and the garden above the
    clouds, in one place, as Kevin asked (26 Dec 2026). Pure: tested in Lune. Measured from the
    model in Blender, so that what you bump into and what you see are the same.

    Its frame is World/Sanctuary's: the crystal at 0 on the floor, you come from +Z. The place is
    the same on both sides, so only the right half (+X) is here; `mirrored` gives the left one.
]]

local SanctuaryPlan = {}

-- A point on the floor.
export type Point = { x: number, z: number }

local function points(list: { { number } }): { Point }
    local made: { Point } = {}
    for _, at in list do
        table.insert(made, table.freeze({ x = at[1], z = at[2] }))
    end
    return table.freeze(made)
end

-- The edge of the floor, round from behind the wall to where you come in.
SanctuaryPlan.floor = points({
    { 0, -71.8 },
    { 13.9, -71.8 },
    { 26.4, -65.5 },
    { 37, -57.4 },
    { 48.1, -50.8 },
    { 58.5, -42.8 },
    { 64.9, -31.5 },
    { 68.3, -19.2 },
    { 71.5, -7.3 },
    { 72.8, 5 },
    { 70.3, 17.1 },
    { 67.6, 28.9 },
    { 66.4, 42.3 },
    { 62.1, 55.8 },
    { 51.8, 65.1 },
    { 38.8, 70.4 },
    { 26, 74.4 },
    { 12.9, 76.1 },
    { 0, 74.2 },
})

-- The front of the garden's kerb, from the wall forwards, and how deep and how high the kerb is.
SanctuaryPlan.bedFront = points({
    { 26, -49.2 },
    { 28.9, -40.1 },
    { 35.9, -33.8 },
    { 39.9, -25.4 },
    { 45.4, -18.5 },
    { 50.6, -11 },
    { 52.6, -2.2 },
    { 53.8, 6.8 },
    { 52.4, 15.8 },
    { 47.1, 23.5 },
    { 44.1, 31.8 },
    { 43.4, 38.4 },
    { 40.9, 45.1 },
    { 35.3, 49.1 },
    { 32.6, 57.9 },
})
SanctuaryPlan.Kerb = table.freeze({ deep = 1.35, high = 1.1 })

-- A point on the ground, and how high the ground is there.
export type Spot = { x: number, y: number, z: number }

local function spots(list: { { number } }): { Spot }
    local made: { Spot } = {}
    for _, at in list do
        table.insert(made, table.freeze({ x = at[1], y = at[2], z = at[3] }))
    end
    return table.freeze(made)
end

-- The garden's soil: four lines from the wall forwards, the first just behind the kerb and the
-- last along the feet of the wings, where it is heaped up. Their points lie opposite each
-- other, and it is flat between them.
SanctuaryPlan.soil = table.freeze({
    spots({
        { 26.8, 0.8, -50.9 },
        { 29.6, 0.8, -41.4 },
        { 34.8, 0.8, -37.2 },
        { 38.5, 0.8, -31.6 },
        { 41.3, 0.8, -25.8 },
        { 44.9, 0.8, -20.8 },
        { 49.2, 0.8, -16 },
        { 52.3, 0.8, -10.4 },
        { 53.7, 0.8, -4.1 },
        { 54.5, 0.8, 2.2 },
        { 55.2, 0.8, 8.7 },
        { 54.2, 0.8, 15 },
        { 50.8, 0.8, 20.8 },
        { 47.1, 0.8, 26 },
        { 45.3, 0.8, 32 },
        { 44.6, 0.8, 39.3 },
        { 41.9, 0.8, 46.1 },
        { 36.2, 0.8, 50.3 },
        { 33.4, 0.8, 59.1 },
    }),
    spots({
        { 26.9, 0.8, -51.1 },
        { 31.7, 1.1, -44.7 },
        { 37.4, 1.7, -40.3 },
        { 41.5, 1.8, -34.5 },
        { 44.6, 1.6, -28.2 },
        { 48.5, 1.5, -22.9 },
        { 52.9, 1.5, -17.6 },
        { 56.1, 1.6, -11.5 },
        { 57.6, 1.7, -4.8 },
        { 58.5, 1.8, 2 },
        { 59.2, 2.1, 8.9 },
        { 58.1, 2.3, 15.8 },
        { 54.6, 2.3, 21.9 },
        { 50.8, 2.1, 27.6 },
        { 48.9, 2, 34.1 },
        { 48.1, 1.9, 42 },
        { 45.1, 1.6, 49.2 },
        { 38.9, 1, 53.6 },
        { 33.5, 0.8, 59.3 },
    }),
    spots({
        { 27, 0.8, -51.3 },
        { 34, 1.2, -48.1 },
        { 40.7, 1.9, -44.2 },
        { 47.3, 2, -40 },
        { 52.7, 1.7, -34.3 },
        { 56.2, 1.6, -27.3 },
        { 58.4, 1.6, -19.9 },
        { 60.3, 1.7, -12.7 },
        { 62.2, 1.8, -5.6 },
        { 63.3, 2, 1.8 },
        { 62.8, 2.3, 9.2 },
        { 60.9, 2.5, 16.3 },
        { 59.2, 2.6, 23.3 },
        { 58.3, 2.4, 30.9 },
        { 57.5, 2.3, 39.2 },
        { 55.1, 2.2, 47.4 },
        { 49.9, 1.7, 54 },
        { 42.7, 1, 58.4 },
        { 33.7, 0.8, 59.6 },
    }),
    spots({
        { 27.1, 0.8, -51.6 },
        { 37.5, 2.1, -53.6 },
        { 44.9, 5.4, -49.5 },
        { 52.3, 3.9, -44.7 },
        { 58.3, 5.3, -38.5 },
        { 62.2, 6.3, -30.7 },
        { 64.6, 6.5, -22.5 },
        { 66.7, 4.7, -14.6 },
        { 68.8, 4.4, -6.7 },
        { 70, 7.2, 1.4 },
        { 69.4, 5.8, 9.6 },
        { 67.4, 5.3, 17.5 },
        { 65.4, 4.1, 25.3 },
        { 64.5, 7.1, 33.7 },
        { 63.6, 6.1, 42.9 },
        { 60.9, 4.7, 51.9 },
        { 55.2, 3.8, 59.2 },
        { 47.2, 2.2, 64 },
        { 33.9, 0.8, 59.9 },
    }),
})

-- The pool beside the walk: round its outside, down the side by the walk and back up the far
-- one. Between the last point and the first it runs over, in a channel to the edge.
SanctuaryPlan.pool = points({
    { 17.2, 45.8 },
    { 19.9, 34.9 },
    { 21.2, 23.7 },
    { 22.7, 9.9 },
    { 24.3, -2 },
    { 24.5, -12.9 },
    { 23.5, -22.5 },
    { 21.6, -32.3 },
    { 24.4, -33.7 },
    { 31.1, -26 },
    { 36.8, -15.7 },
    { 40.5, -2.9 },
    { 40.9, 12.3 },
    { 36.7, 27.8 },
    { 29.4, 39.5 },
    { 21.8, 48.2 },
})
SanctuaryPlan.PoolKerb = table.freeze({ deep = 1.4, high = 0.64 })
SanctuaryPlan.WaterHigh = 0.34
-- The channel from the pool to the edge of the floor: its two sides, the one by the walk first.
-- The pool's kerb goes on along both. It is widest at its end.
SanctuaryPlan.channel = table.freeze({
    sides = table.freeze({
        points({ { 18.4, 46.4 }, { 20.8, 67.3 } }),
        points({ { 20.6, 47.6 }, { 24.6, 66.7 } }),
    }),
    wide = 3.9,
})
-- At its end the floor is cut away for it: from this z on, between these two x. Its stone bed
-- goes down there along this line, its kerbs with it, and the water runs over the last of it.
SanctuaryPlan.notch = table.freeze({
    from = 66.4,
    near = 19.8,
    far = 27.6,
    bed = spots({
        { 22.6, 0, 66.4 },
        { 22.7, -0.04, 67 },
        { 23.2, -0.31, 69.6 },
        { 23.5, -0.55, 71.9 },
        { 23.9, -1.49, 73.9 },
        { 24, -1.96, 74.9 },
        { 24.2, -3.4, 75.9 },
    }),
})
-- Where it falls: which way it leaves the edge and how steeply, how wide it is there and at the
-- foot, how deep it falls into the clouds and how far out it has come by then. It bends down over
-- `bend` studs, and hangs straight for the last `hang` of them.
SanctuaryPlan.fall = table.freeze({
    x = 24.1,
    y = -1.55,
    z = 75.3,
    toX = 0.16,
    toZ = 0.99,
    steep = 0.7,
    wide = 3.9,
    foot = 10.4,
    down = 68,
    out = 6.2,
    bend = 4,
    hang = 60,
})

-- The steps under the crystal: half as wide, half as deep, and how high.
export type Step = { x: number, z: number, high: number }
local dais: { Step } = {
    { x = 13.3, z = 8.3, high = 0.16 },
    { x = 9.6, z = 2.3, high = 0.61 },
    { x = 8.6, z = 1.45, high = 1.31 },
    { x = 6.9, z = 0.6, high = 1.81 },
}
SanctuaryPlan.dais = table.freeze(dais)

-- The paved way to the crystal and on to the wall, and the slab where you come in.
SanctuaryPlan.way = table.freeze({ half = 7.5, high = 0.22, from = 62, to = -33 })
SanctuaryPlan.arrival = table.freeze({ half = 8, high = 0.45, from = 69, to = 61 })

-- The wall's pier.
SanctuaryPlan.pier = table.freeze({ from = 19.8, to = 27.5, back = -46.4, front = -39.4, high = 27.6 })
-- The room behind the wall: from the back of the doorway to its own back.
SanctuaryPlan.room = table.freeze({ half = 7.5, front = -46.4, back = -57.4, high = 15 })

-- The foot of each great stone feather, from the wall forwards: from one end of it to the
-- other, and how thick it is.
export type Foot = { a: Point, b: Point, thick: number }
local function foot(ax: number, az: number, bx: number, bz: number, thick: number): Foot
    return table.freeze({ a = table.freeze({ x = ax, z = az }), b = table.freeze({ x = bx, z = bz }), thick = thick })
end
local wings: { Foot } = {
    foot(25.5, -64, 40.4, -57.2, 4.6),
    foot(42.1, -54.2, 51.2, -46.5, 4),
    foot(54.3, -45.6, 59.9, -38.8, 3.3),
    foot(61.4, -34.1, 65.3, -27.1, 3.3),
    foot(65.4, -21.9, 67.9, -14.5, 3.3),
    foot(69.2, -10, 70.4, -2.4, 3.3),
    foot(70.9, 2.3, 70.7, 10.1, 3.3),
    foot(68.8, 14.4, 67.3, 22.1, 3.3),
    foot(67.2, 26.6, 64.3, 34.3, 3.3),
    foot(67, 40.6, 62.4, 48.2, 3.6),
    foot(62.3, 53.6, 55.7, 61, 3.6),
    foot(52.2, 62.1, 43, 69.3, 3.9),
    foot(38.2, 68.9, 30.7, 72.8, 4.1),
}
SanctuaryPlan.wings = table.freeze(wings)

-- Behind the gaps between them stand short feathers, which lean out. A slab that lies inside the
-- stone of each, below its bend and then above it: the way to its right, and up along it.
export type Slab = { at: { number }, size: { number }, right: { number }, up: { number } }
local function slab(at: { number }, size: { number }, right: { number }, up: { number }): Slab
    return table.freeze({ at = at, size = size, right = right, up = up })
end
local behind: { Slab } = {
    slab({ 29.62, 0.05, -64.95 }, { 14.49, 8.57, 0.87 }, { 0.9214, 0.3887 }, { 0.1532, 0.9185, -0.3646 }),
    slab({ 41.03, 0.28, -56.7 }, { 14.03, 9.17, 0.8 }, { 0.8352, 0.5499 }, { 0.211, 0.923, -0.3218 }),
    slab({ 52.59, 0.11, -49.82 }, { 14.43, 8.72, 0.87 }, { 0.7223, 0.6916 }, { 0.2695, 0.9206, -0.2825 }),
    slab({ 62.59, 1.75, -40.31 }, { 14.83, 11.9, 0.83 }, { 0.587, 0.8096 }, { 0.2551, 0.9489, -0.1857 }),
    slab({ 67.78, 2.38, -27.71 }, { 14.48, 12.91, 0.85 }, { 0.4342, 0.9008 }, { 0.2602, 0.9573, -0.1259 }),
    slab({ 71.22, 2.36, -14.82 }, { 14.88, 12.97, 0.83 }, { 0.269, 0.9631 }, { 0.2706, 0.9597, -0.0759 }),
    slab({ 74.21, 2.29, -2.2 }, { 14.74, 12.69, 0.86 }, { 0.0962, 0.9954 }, { 0.2839, 0.9585, -0.0275 }),
    slab({ 73.67, 2.36, 10.92 }, { 14.88, 12.97, 0.83 }, { -0.0792, 0.9969 }, { 0.2801, 0.9597, 0.0224 }),
    slab({ 70.32, 2.32, 23.37 }, { 14.69, 12.41, 0.87 }, { -0.2525, 0.9676 }, { 0.2713, 0.9599, 0.0711 }),
    slab({ 68.48, 1.96, 36.56 }, { 14.56, 12.11, 0.86 }, { -0.4187, 0.9081 }, { 0.2709, 0.9544, 0.1254 }),
    slab({ 66.08, 1.41, 51.21 }, { 14.49, 11.29, 0.87 }, { -0.5729, 0.8196 }, { 0.2777, 0.9407, 0.1949 }),
    slab({ 57.97, 0.56, 62.9 }, { 14.18, 9.55, 0.84 }, { -0.7101, 0.7041 }, { 0.2725, 0.9217, 0.2759 }),
    slab({ 44.52, 0.03, 69.97 }, { 14.49, 8.6, 0.87 }, { -0.8254, 0.5645 }, { 0.2293, 0.9133, 0.3365 }),
    slab({ 30.59, 8.89, -67.65 }, { 13.96, 14.3, 0.62 }, { 0.9214, 0.3887 }, { 0.1002, 0.9657, -0.2396 }),
    slab({ 42.4, 9.7, -59.4 }, { 12.8, 12.53, 0.85 }, { 0.8352, 0.5499 }, { 0.1302, 0.9712, -0.1997 }),
    slab({ 54.72, 10.08, -52.15 }, { 13.16, 13.18, 0.78 }, { 0.7223, 0.6916 }, { 0.1614, 0.9721, -0.1701 }),
    slab({ 65.08, 14.78, -42.2 }, { 12.86, 16.77, 0.82 }, { 0.587, 0.8096 }, { 0.1383, 0.9852, -0.1012 }),
    slab({ 70.58, 16.64, -28.98 }, { 13.31, 18.13, 0.76 }, { 0.4342, 0.9008 }, { 0.139, 0.988, -0.0676 }),
    slab({ 74.08, 16.42, -15.69 }, { 13.32, 18.31, 0.76 }, { 0.269, 0.9631 }, { 0.1468, 0.9883, -0.0414 }),
    slab({ 77.22, 16.48, -2.48 }, { 13.38, 18.8, 0.74 }, { 0.0962, 0.9954 }, { 0.1527, 0.9882, -0.0149 }),
    slab({ 76.69, 16.68, 11.08 }, { 13.06, 18.47, 0.78 }, { -0.0792, 0.9969 }, { 0.1495, 0.9887, 0.012 }),
    slab({ 73.21, 16.62, 24.11 }, { 13, 18.01, 0.81 }, { -0.2525, 0.9676 }, { 0.1427, 0.989, 0.0376 }),
    slab({ 71.25, 15.71, 37.91 }, { 13.15, 17.91, 0.77 }, { -0.4187, 0.9081 }, { 0.1455, 0.987, 0.0677 }),
    slab({ 68.85, 14.12, 53 }, { 12.55, 15.88, 0.84 }, { -0.5729, 0.8196 }, { 0.1493, 0.9832, 0.1053 }),
    slab({ 60.04, 10.98, 65.43 }, { 12.87, 13.94, 0.8 }, { -0.7101, 0.7041 }, { 0.1603, 0.9735, 0.1631 }),
    slab({ 46.25, 9.42, 72.59 }, { 13.28, 12.73, 0.76 }, { -0.8254, 0.5645 }, { 0.1422, 0.9673, 0.2098 }),
}
SanctuaryPlan.behind = table.freeze(behind)

-- What keeps you on it, where nothing you can see does: from the pier along the back of the
-- soil, across the feet of the last two feathers, and on to the middle of the front.
local edge: { Point } = { { x = 27.5, z = -43 } }
local back = SanctuaryPlan.soil[#SanctuaryPlan.soil]
for i = 1, #back - 1 do
    table.insert(edge, { x = back[i].x, z = back[i].z })
end
local last = wings[#wings]
for _, at in { last.a, last.b, { x = 26, z = 73.4 }, { x = 12.9, z = 75.1 }, { x = 0, z = 73.4 } } do
    table.insert(edge, at)
end
SanctuaryPlan.edge = table.freeze(edge)

-- The trees and the lamps: these stand on both sides already.
export type Tree = { x: number, z: number, size: number, color: string }
local function tree(x: number, z: number, size: number, color: string): Tree
    return table.freeze({ x = x, z = z, size = size, color = color })
end
SanctuaryPlan.trees = table.freeze({
    tree(-34.6, -46.9, 1, "Blush"),
    tree(58.6, 14, 1.25, "Blush"),
    tree(46.1, 54.8, 1, "Blush"),
    tree(-57.6, -20, 1.25, "Blush"),
    tree(-54.3, 40.6, 1.25, "Blush"),
    tree(45.6, -39.4, 1.25, "Blush"),
    tree(54.1, -21.9, 0.72, "Honey"),
    tree(-59.7, 3, 0.72, "Honey"),
    tree(61.5, -5.6, 1, "Pearl"),
    tree(57.9, 36.2, 0.72, "Pearl"),
    tree(-49.2, -35.2, 0.72, "Pearl"),
    tree(-58.6, 22.4, 1, "Pearl"),
    tree(-42.9, 58.4, 0.72, "Pearl"),
    tree(32.8, -48.1, 0.72, "Pearl"),
} :: { Tree })

export type Lamp = { x: number, z: number, size: number }
local lamps: { Lamp } = {}
for _, side in { -1, 1 } do
    table.insert(lamps, { x = side * 26, z = -30.5, size = 1.5 })
    table.insert(lamps, { x = side * 11.6, z = 24, size = 1 })
    table.insert(lamps, { x = side * 11.6, z = 48, size = 1 })
end
SanctuaryPlan.lamps = table.freeze(lamps)
-- How high a lamp's light is, and how wide its foot, for a size of 1.
SanctuaryPlan.LampHigh, SanctuaryPlan.LampFoot = 2.8, 1.7

-- The same line on the left.
function SanctuaryPlan.mirrored(list: { Point }): { Point }
    local made: { Point } = {}
    for _, at in list do
        table.insert(made, { x = -at.x, z = at.z })
    end
    return made
end

-- How far the floor reaches to the side at this z (0 beyond its ends).
function SanctuaryPlan.reach(z: number): number
    local far = 0
    for i = 1, #SanctuaryPlan.floor - 1 do
        local a, b = SanctuaryPlan.floor[i], SanctuaryPlan.floor[i + 1]
        if a.z ~= b.z and (z - a.z) * (z - b.z) <= 0 then
            far = math.max(far, a.x + (b.x - a.x) * (z - a.z) / (b.z - a.z))
        end
    end
    return far
end

return table.freeze(SanctuaryPlan)
