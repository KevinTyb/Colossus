--!strict

--[[
    The Warden's arena (M4, docs 15-Warden.md): where it is, and the storm over it. Pure:
    tested in Lune.

    Kevin's call (25 Dec 2026): the arena is at the TOP of the temple, up the spiral
    stair and through the Vault door, an open plane from the ground to the sky, and
    vast. There is no room behind that door: the Vault holds a night, the one the hand
    closed over the valley. So the field is built far away from the valley, high up, and
    going through the door takes the player there (WardenService).

    The storm grows with the fight. It is a run of flashes, one at a time:
    - "Sky": sheet lightning inside the clouds, far overhead, with no bolt to the ground.
      In phase 1 these are all there is: none at first, then faint and rare, then
      stronger and closer together as his health falls.
    - "Strike" (phase 2): a bolt behind one side of what stands round the field, which
      shows it. The first four show ruins and what look like towers; the fifth shows all
      of it at once: they are fingers, and the field is the palm of the hand. From then
      on the strikes and the sky take turns, faster as he weakens.

    The server runs the storm (WardenService) and tells every screen about each flash a
    moment ahead, so all players see the same one at the same time.

    The arena's own frame: the middle of the field on the ground, the Vault door at +Z,
    the fingers at -Z, the thumb at +X.
]]

local WardenArena = {}

-- The middle of the field (world), far from the valley and high above it.
WardenArena.X = 0
WardenArena.Y = 600
WardenArena.Z = -6000

-- Half the floor space a fight has, each way: unseen walls stand at its edges.
WardenArena.HalfSize = 200
-- Within this many studs of the middle a player is in the arena's night (its sky,
-- light and music). Nothing else is anywhere near.
WardenArena.Reach = 1500

-- The Vault door stands out in the open field, with ground on every side of it. Where
-- the player steps out of it, and where the Warden comes down.
WardenArena.DoorZ = 107
WardenArena.EntryZ = 100
WardenArena.WardenZ = -4

-- Which side of the field a strike lights up.
WardenArena.Sides = table.freeze({ All = 0, Hand = 1, Thumb = 2, Door = 3, Giant = 4 })

function WardenArena.contains(x: number, y: number, z: number): boolean
    local dx, dy, dz = x - WardenArena.X, y - WardenArena.Y, z - WardenArena.Z
    return dx * dx + dy * dy + dz * dz <= WardenArena.Reach * WardenArena.Reach
end

-- A flash climbs this fast, then dies away over this long.
WardenArena.FlashRise = 0.07
WardenArena.FlashFade = 1.7
-- Never a strobe: no two flashes ever start closer together than this.
WardenArena.GapLeast = 2.4
-- Phase 1 stays wholly dark until he has lost this much of his health.
WardenArena.StirsAt = 0.9

export type FlashKind = "Sky" | "Strike"

export type Flash = {
    -- Which flash of this phase it is, from 1.
    index: number,
    kind: FlashKind,
    -- Strikes: the side they show (WardenArena.Sides).
    side: number,
    -- How bright: 1 is the strongest.
    power: number,
    -- Which way it is from the middle of the field, 0 to 1 round the compass.
    heading: number,
    -- Seconds until the next one.
    gap: number,
}

-- A steady pseudo-random number from 0 to 1 for a whole number.
local function roll(n: number): number
    local x = math.sin(n * 12.9898 + 4.1414) * 43758.5453
    return x - math.floor(x)
end

local function lerp(a: number, b: number, k: number): number
    return a + (b - a) * k
end

-- The order of phase 2's first strikes: the kneeling giant, the drowned colonnade by
-- the thumb, the statues behind the door, the "towers", then everything.
local OPENING = { 4, 2, 3, 1, 0 }

-- How many strikes it takes until everything has been shown once.
WardenArena.Opening = #OPENING

--[[
    The `index`th flash of a phase, with this fraction of his health in it left (1 to 0),
    or nil while the sky is still.
]]
function WardenArena.flashFor(phase: number, health: number, index: number): Flash?
    -- How far this phase has gone, 0 to 1.
    local gone = 1 - math.clamp(health, 0, 1)
    local heading = roll(index * 7 + phase)
    if phase < 2 then
        if health > WardenArena.StirsAt then
            return nil
        end
        return {
            index = index,
            kind = "Sky" :: FlashKind,
            side = 0,
            power = lerp(0.2, 0.55, gone),
            heading = heading,
            gap = lerp(17, 6, gone) * lerp(0.8, 1.2, roll(index + 100)),
        }
    end
    local opening = OPENING[index]
    if opening ~= nil then
        -- An even pace, so the picture builds.
        return {
            index = index,
            kind = "Strike" :: FlashKind,
            side = opening,
            power = if opening == 0 then 1 else 0.85,
            heading = heading,
            gap = 4.6,
        }
    end
    -- Strikes and the sky in turn, closing in as he weakens; every fifth strike shows
    -- everything again.
    local gap = lerp(lerp(3.6, 6, roll(index + 100)), WardenArena.GapLeast, gone * 0.85)
    local after = index - #OPENING
    if after % 2 == 1 then
        return {
            index = index,
            kind = "Sky" :: FlashKind,
            side = 0,
            power = lerp(0.4, 0.75, gone),
            heading = heading,
            gap = gap,
        }
    end
    local strike = after // 2
    local side = if strike % 5 == 0 then 0 else (strike * 3) % 4 + 1
    return {
        index = index,
        kind = "Strike" :: FlashKind,
        side = side,
        power = if side == 0 then 1 else lerp(0.75, 1, gone),
        heading = heading,
        gap = gap,
    }
end

-- How hard the tornado round the field blows, 0 to 1: it picks up as phase 1 goes on,
-- leaps up with phase 2, and is at its worst as he falls.
function WardenArena.fury(phase: number, health: number): number
    local gone = 1 - math.clamp(health, 0, 1)
    return if phase < 2 then 0.35 * gone else lerp(0.65, 1, gone)
end

-- How bright a flash is `since` seconds after it starts: 0 to 1, one climb and one long
-- fade.
function WardenArena.brightness(since: number): number
    if since < 0 or since >= WardenArena.FlashRise + WardenArena.FlashFade then
        return 0
    end
    if since < WardenArena.FlashRise then
        return since / WardenArena.FlashRise
    end
    local left = 1 - (since - WardenArena.FlashRise) / WardenArena.FlashFade
    return left * left
end

-- True if this flash shows a piece that stands on `pieceSide` and is only ever shown
-- from strike `fromStrike` on.
function WardenArena.shows(flash: Flash, pieceSide: number, fromStrike: number): boolean
    if flash.kind ~= "Strike" or flash.index < fromStrike then
        return false
    end
    return flash.side == WardenArena.Sides.All or flash.side == pieceSide
end

return table.freeze(WardenArena)
