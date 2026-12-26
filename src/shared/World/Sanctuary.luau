--!strict

--[[
    The sanctuary (M4, docs 18-Echo.md): where it is, and the few places in it that everything
    else goes by. Pure: tested in Lune. What stands in it is World/SanctuaryPlan, and the wall
    that shifts is World/FeatherWall.

    Kevin's call (26 Dec 2026): the stairs of light lead to a whole new area with a design
    like heaven, nothing like anywhere in the valley. Songs play there, you play them back on
    a crystal, and then a wall starts shifting and reveals where Echo lies.

    It is built far away from the valley and from the Warden's field, high up, and players are
    taken there behind a black screen (server SanctuaryService).

    Its own frame: the crystal in the middle, on the floor. You arrive at +Z and walk towards
    -Z; the wall is behind the crystal, and Echo behind the wall.
]]

local Sanctuary = {}

-- The foot of the crystal (world).
Sanctuary.X = 0
Sanctuary.Y = 900
Sanctuary.Z = 6000
-- Within this many studs of it a player is in the sanctuary (its sky, light and music).
Sanctuary.Reach = 1200

-- The way in: where you open your eyes, and the gate behind you that leads back down. (Far
-- enough apart for the camera behind you to stay in front of the gate.)
Sanctuary.ArriveZ = 50
Sanctuary.GateZ = 66
-- The front of the wall, and Echo's perch behind it.
Sanctuary.WallZ = -40
Sanctuary.EchoZ = -53
-- The tip of the crystal's tallest blade, where Echo lands.
Sanctuary.CrystalHigh = 13
-- How far under the floor somebody has to be to have fallen off.
Sanctuary.FallY = -14

function Sanctuary.contains(x: number, y: number, z: number): boolean
    local dx, dy, dz = x - Sanctuary.X, y - Sanctuary.Y, z - Sanctuary.Z
    return dx * dx + dy * dy + dz * dz <= Sanctuary.Reach * Sanctuary.Reach
end

return table.freeze(Sanctuary)
