--!strict

--[[
    The wall that shifts, in the sanctuary (M4, docs 18-Echo.md): 21 long feathers of stone
    hanging in three rows, like a folded wing, and the round lock that holds them. Pure: tested
    in Lune.

    Kevin's call (26 Dec 2026): when a song is played back right, a wall starts shifting and
    reveals where Echo lies. Each of the three songs moves a part of it:
    1. the lock turns, and the top row tips outwards;
    2. the middle row parts, its middle feather rising out of the way;
    3. the long feathers at the bottom rise and draw apart, and there is the doorway.

    Measured from the wall in Blender. Its own frame: the middle of the wall's foot, facing you
    (+Z). A feather hangs from its joint, and turns about it.
]]

local FeatherWall = {}

export type Kind = "Top" | "Mid" | "MidC" | "Long" | "Lock"

-- How wide a feather is, and how far it reaches above and below its joint.
export type Size = { wide: number, up: number, down: number }

local function size(wide: number, up: number, down: number): Size
    return table.freeze({ wide = wide, up = up, down = down })
end

local LOCK_ACROSS = 3.5
FeatherWall.sizes = table.freeze({
    Top = size(7.3, 1.2, 7),
    Mid = size(6.2, 2.6, 8.6),
    MidC = size(5.4, 2.6, 8.8),
    Long = size(5.8, 1.6, 16.2),
    Lock = size(LOCK_ACROSS, LOCK_ACROSS / 2, LOCK_ACROSS / 2),
})
FeatherWall.Thick = 0.7

export type Piece = {
    name: string,
    kind: Kind,
    -- Its joint, from the middle of the wall's foot.
    x: number,
    y: number,
    z: number,
    -- What its song does to it: how far it slides, and how far it turns (degrees, anticlockwise
    -- as you look at the wall).
    slideX: number,
    slideY: number,
    roll: number,
    song: number,
    -- When it sets off, and how long it takes, as shares of the time its song's part takes.
    from: number,
    long: number,
}

-- How long each song's part of it takes (seconds).
FeatherWall.seconds = table.freeze({ 2.5, 3, 5 })

local pieces: { Piece } = {}

-- The feather to the right of the middle, and the same one on the left.
local function pair(
    kind: Kind,
    index: number,
    at: { number },
    slide: { number },
    roll: number,
    song: number,
    from: number,
    long: number
)
    for _, side in { -1, 1 } do
        local piece: Piece = {
            name = `{kind}{if side < 0 then "L" else "R"}_{index}`,
            kind = kind,
            x = side * at[1],
            y = at[2],
            z = at[3],
            slideX = side * slide[1],
            slideY = slide[2],
            roll = side * roll,
            song = song,
            from = from,
            long = long,
        }
        table.insert(pieces, table.freeze(piece))
    end
end

local function single(name: string, kind: Kind, at: { number }, up: number, roll: number, song: number, long: number)
    local piece: Piece = {
        name = name,
        kind = kind,
        x = at[1],
        y = at[2],
        z = at[3],
        slideX = 0,
        slideY = up,
        roll = roll,
        song = song,
        from = 0,
        long = long,
    }
    table.insert(pieces, table.freeze(piece))
end

single("Lock", "Lock", { 0, 23.4, 4.7 }, 0, -60, 1, 0.35)
pair("Top", 1, { 3.45, 24.4, 2.65 }, { 0.5, 0.5 }, 10, 1, 0.3, 0.5)
pair("Top", 2, { 9.9, 24.4, 3.4 }, { 0.5, 0.3 }, 7, 1, 0.4, 0.5)
pair("Top", 3, { 16.3, 24.4, 2.65 }, { 0.5, 0.15 }, 4, 1, 0.5, 0.5)
single("Mid_C", "MidC", { 0, 20, 1.85 }, 3.6, 0, 2, 0.75)
pair("Mid", 1, { 5.3, 20, 1.1 }, { 1.8, 1 }, 16, 2, 0.1, 0.6)
pair("Mid", 2, { 11, 20, 1.85 }, { 1, 0.5 }, 9, 2, 0.22, 0.6)
pair("Mid", 3, { 16.7, 20, 1.1 }, { 0.4, 0.2 }, 5, 2, 0.34, 0.6)
pair("Long", 1, { 2.77, 14.2, 0 }, { 5.95, 1.1 }, 5, 3, 0, 0.75)
pair("Long", 2, { 7.55, 14.2, -0.75 }, { 4.05, 1.3 }, 8, 3, 0.07, 0.75)
pair("Long", 3, { 12.35, 14.2, -1.5 }, { 2.15, 1.5 }, 9, 3, 0.14, 0.75)
pair("Long", 4, { 17.03, 14.2, -2.25 }, { 0, 0.8 }, 0, 3, 0.21, 0.75)
FeatherWall.pieces = table.freeze(pieces)

-- The doorway behind the long feathers: how wide it is, how high at its sides and in the
-- middle, and how deep the stone round it goes (z, from its front to its back).
FeatherWall.Door = table.freeze({ wide = 10.8, sides = 11.2, point = 14.2, front = -3.4, back = -6.4 })
-- Half as wide as all the feathers together.
FeatherWall.Half = 19.8
-- You can walk through it once this much of the third song's part is over.
FeatherWall.OpenAt = 0.85

export type Pose = {
    x: number,
    y: number,
    z: number,
    -- Radians.
    roll: number,
    -- How far it has gone (0 to 1).
    gone: number,
}

-- Where a piece is, once its song's part has come this far (0 to 1).
function FeatherWall.pose(piece: Piece, played: number): Pose
    local x = math.clamp((played - piece.from) / piece.long, 0, 1)
    local gone = x * x * (3 - 2 * x)
    return {
        x = piece.x + piece.slideX * gone,
        y = piece.y + piece.slideY * gone,
        z = piece.z,
        roll = math.rad(piece.roll) * gone,
        gone = gone,
    }
end

return table.freeze(FeatherWall)
