--!strict

--[[
    The Temple of the Restorers (M4), a ruin assembled from ServerStorage.Art.TempleKit2.
    It replaces the Sealed Archive at the same place.

    The layout is Blender's placement list (studs, Roblox axes, relative to the
    stylobate's ground centre, front -Z). Every piece rests on a floor or the ground.
    Front to back (Kevin's remodel, 23 Dec 2026):
    - a ruined forecourt with a broken gateway where the Archive trail ends;
    - the bronze doors (open outwards at level 7, per player) into a vestibule;
    - left and right, torch-lit corridors about 80 studs long to the node chamber
      (+X) and the study (-X, sealed until the three nodes are powered);
    - the great hall, with the chained lions and the open descent to the Gate Lion's
      Undercroft (World/UndercroftBuild);
    - at its back, the spiral stair (sealed until level 8) up to the chamber of the
      Warden's Vault door, which needs the Gate Lion beaten (ArchiveService).

    Steps are only looked at: players walk on invisible ramp pieces laid on the step
    nosings, so they are never flung on a stair. Pieces players walk on or inside need
    CollisionFidelity PreciseConvexDecomposition on the template in ServerStorage (the
    playtest doc has a command-bar line for it).
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local DiscoveryProps = require(script.Parent.DiscoveryProps)
local DungeonBuild = require(script.Parent.DungeonBuild)
local EchoWritings = require(script.Parent.EchoWritings)
local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local UndercroftBuild = require(script.Parent.UndercroftBuild)

local KIT = "TempleKit2"
local PREFIX = "VV_Temple_"

type Placement = { name: string, piece: string, at: Vector3, yaw: number, glow: boolean }

local function e(name: string, piece: string, x: number, y: number, z: number, yaw: number, glow: boolean): Placement
    return { name = name, piece = PREFIX .. piece, at = Vector3.new(x, y, z), yaw = yaw, glow = glow }
end

-- Each line: the copy's name, the kit piece, its origin and turn (degrees); `glow`
-- places the piece's _Glow twin at the same spot. The bronze doors are listed shut.
local LAYOUT: { Placement } = {
    e("Stylobate", "Stylobate", 0, 0, 0, 0, false),
    e("Column_01", "ColumnMossy", 33, 4.5, -71, 45, false),
    e("Column_02", "Column", 33, 4.5, 71, 90, false),
    e("Column_03", "Column", 19.8, 4.5, -71, 135, false),
    e("Column_04", "Column", 19.8, 4.5, 71, 180, false),
    e("Column_05", "Column", 6.6, 4.5, 71, 225, false),
    e("Column_06", "Column", -6.6, 4.5, 71, 270, false),
    e("Column_07", "ColumnMossy", -19.8, 4.5, -71, 315, false),
    e("Column_08", "Column", -19.8, 4.5, 71, 0, false),
    e("Column_09", "Column", -33, 4.5, -71, 45, false),
    e("Column_10", "Column", -33, 4.5, 71, 90, false),
    e("Column_11", "ColumnMossy", 33, 4.5, -59.167, 135, false),
    e("Column_12", "Column", 33, 4.5, -47.333, 180, false),
    e("Column_13", "ColumnBrokenA", 33, 4.5, -35.5, 0, false),
    e("Column_14", "Column", 33, 4.5, -23.667, 270, false),
    e("Column_15", "Column", 33, 4.5, -11.833, 315, false),
    e("Column_16", "ColumnMossy", 33, 4.5, 0, 0, false),
    e("Column_17", "Column", 33, 4.5, 11.833, 45, false),
    e("Column_18", "Column", 33, 4.5, 23.667, 90, false),
    e("Column_19", "ColumnBrokenA", 33, 4.5, 35.5, 120, false),
    e("Column_20", "Column", 33, 4.5, 47.333, 180, false),
    e("Column_21", "Column", 33, 4.5, 59.167, 225, false),
    e("Column_22", "Column", -33, 4.5, -59.167, 270, false),
    e("Column_23", "Column", -33, 4.5, -47.333, 315, false),
    e("Column_24", "Column", -33, 4.5, -35.5, 0, false),
    e("Column_25", "ColumnMossy", -33, 4.5, -23.667, 45, false),
    e("Column_26", "Column", -33, 4.5, -11.833, 90, false),
    e("Column_27", "Column", -33, 4.5, 0, 135, false),
    e("Column_28", "Column", -33, 4.5, 11.833, 180, false),
    e("Column_29", "ColumnBrokenB", -33, 4.5, 23.667, 60, false),
    e("Column_30", "Column", -33, 4.5, 35.5, 270, false),
    e("Column_31", "ColumnMossy", -33, 4.5, 47.333, 315, false),
    e("Column_32", "Column", -33, 4.5, 59.167, 0, false),
    e("Drum_1B", "DrumB", 45, 0, -31, 298, false),
    e("Drum_1A", "DrumA", 43.5, 0, -41, 340, false),
    e("EntablatureFallen_1", "EntablatureFallen", 53, 0, -36.5, 335, false),
    e("RoofFallen_Eave1", "RoofFallen", 30.4, 4.5, -29, 100, false),
    e("Drum_2B", "DrumB", -45, 0, 28.167, 62, false),
    e("Drum_2A", "DrumA", -43.5, 0, 18.167, 20, false),
    e("EntablatureFallen_2", "EntablatureFallen", -53, 0, 22.667, 25, false),
    e("RoofFallen_Eave2", "RoofFallen", -30.4, 4.5, 30.167, 200, false),
    e("Drum_3B", "DrumB", 45, 0, 40, 298, false),
    e("Drum_3A", "DrumA", 43.5, 0, 30, 340, false),
    e("EntablatureFallen_3", "EntablatureFallen", 53, 0, 34.5, 335, false),
    e("RoofFallen_Eave3", "RoofFallen", 30.4, 4.5, 42, 300, false),
    e("Entablature_E01", "EntablatureEnd", 33, 34.5, -67.583, 180, true),
    e("Entablature_E02", "EntablatureA", 33, 34.5, -53.25, 180, true),
    e("Entablature_E05", "EntablatureB", 33, 34.5, -17.75, 180, false),
    e("Entablature_E06", "EntablatureA", 33, 34.5, -5.917, 180, true),
    e("Entablature_E07", "EntablatureB", 33, 34.5, 5.917, 180, false),
    e("Entablature_E08", "EntablatureA", 33, 34.5, 17.75, 180, true),
    e("Entablature_E11", "EntablatureB", 33, 34.5, 53.25, 180, false),
    e("Entablature_E12", "EntablatureEnd", 33, 34.5, 67.583, 180, true),
    e("Entablature_W01", "EntablatureEnd", -33, 34.5, -67.583, 0, true),
    e("Entablature_W02", "EntablatureA", -33, 34.5, -53.25, 0, true),
    e("Entablature_W03", "EntablatureB", -33, 34.5, -41.417, 0, false),
    e("Entablature_W04", "EntablatureA", -33, 34.5, -29.583, 0, true),
    e("Entablature_W05", "EntablatureB", -33, 34.5, -17.75, 0, false),
    e("Entablature_W06", "EntablatureA", -33, 34.5, -5.917, 0, true),
    e("Entablature_W07", "EntablatureB", -33, 34.5, 5.917, 0, false),
    e("Entablature_W10", "EntablatureA", -33, 34.5, 41.417, 0, true),
    e("Entablature_W11", "EntablatureB", -33, 34.5, 53.25, 0, false),
    e("Entablature_W12", "EntablatureEnd", -33, 34.5, 67.583, 0, true),
    e("Entablature_Front", "EntablatureFront", 0, 34.5, -71, 270, true),
    e("Entablature_Back", "EntablatureBack", 0, 34.5, 71, 90, true),
    e("Pediment_Front", "PedimentFront", 0, 41.5, -71, 0, true),
    e("Pediment_Back", "PedimentBack", 0, 41.5, 71, 180, false),
    e("PedimentFallen", "PedimentFallen", 31, 0, -88.5, 14, false),
    e("Roof", "Roof", 0, 41.5, 0, 0, false),
    e("RoofFallen_HallW", "RoofFallenSmall", -12.7, 4.5, 8.2, 0, false),
    e("RoofFallen_PorchW", "RoofFallen", -15.6, 4.5, -66.4, 40, false),
    e("RoofFallen_PorchE", "RoofFallen", 23.5, 4.5, -67, 120, false),
    e("CellaWalls", "CellaWalls", 0, 0, 0, 0, true),
    e("WingWall", "WingWall", 0, 0, 0, 0, false),
    e("HallBackWall", "HallBackWall", 0, 0, 0, 0, true),
    e("InnerWall_W", "InnerWallW", 0, 0, 0, 0, true),
    e("Corridor_W", "CorridorW", 0, 0, 0, 0, false),
    e("InnerWall_E", "InnerWallE", 0, 0, 0, 0, true),
    e("Corridor_E", "CorridorE", 0, 0, 0, 0, false),
    e("HallFloor", "HallFloor", 0, 4.5, 0, 0, false),
    e("BronzeDoor_L", "BronzeDoorL", 3.5, 4.5, -61.6, 0, true),
    e("BronzeDoor_R", "BronzeDoorR", -3.5, 4.5, -61.6, 0, true),
    e("Torch_01", "WallTorch", -24, 4.5, -48, 270, true),
    e("Torch_02", "WallTorch", -16.5, 4.5, -36, 90, true),
    e("Torch_03", "WallTorch", -24, 4.5, -24, 270, true),
    e("Torch_04", "WallTorch", -16.5, 4.5, -12, 90, true),
    e("Torch_05", "WallTorch", -24, 4.5, 0, 270, true),
    e("Torch_06", "WallTorch", -16.5, 4.5, 12, 90, true),
    e("Torch_07", "WallTorch", -16.5, 4.5, 24, 90, true),
    e("Torch_08", "WallTorch", 24, 4.5, -48, 90, true),
    e("Torch_09", "WallTorch", 16.5, 4.5, -36, 270, true),
    e("Torch_10", "WallTorch", 24, 4.5, -24, 90, true),
    e("Torch_11", "WallTorch", 16.5, 4.5, -12, 270, true),
    e("Torch_12", "WallTorch", 24, 4.5, 0, 90, true),
    e("Torch_13", "WallTorch", 16.5, 4.5, 12, 270, true),
    e("Torch_14", "WallTorch", 16.5, 4.5, 24, 270, true),
    e("Torch_15", "WallTorch", -15.5, 4.5, -38, 270, true),
    e("Torch_16", "WallTorch", 15.5, 4.5, -38, 90, true),
    e("Torch_17", "WallTorch", -15.5, 4.5, -19, 270, true),
    e("Torch_18", "WallTorch", 15.5, 4.5, -19, 90, true),
    e("Torch_19", "WallTorch", -15.5, 4.5, -9.5, 270, true),
    e("Torch_20", "WallTorch", 15.5, 4.5, -9.5, 90, true),
    e("Torch_21", "WallTorch", -15.5, 4.5, 1.4, 270, true),
    e("Torch_22", "WallTorch", 15.5, 4.5, 1.4, 90, true),
    e("Torch_23", "WallTorch", 11.5, 4.5, -45, 0, true),
    e("Torch_24", "WallTorch", -11.5, 4.5, -45, 0, true),
    e("Torch_25", "WallTorch", 10.5, 4.5, -60, 180, true),
    e("Torch_26", "WallTorch", -10.5, 4.5, -60, 180, true),
    e("StudyWalls", "StudyWalls", 0, 0, 0, 0, false),
    e("NodeChamberWalls", "NodeChamberWalls", 0, 0, 0, 0, false),
    e("Study_Pedestal", "Pedestal", -13, 4.5, 44.5, 0, false),
    e("Study_Lectern", "Lectern", -11.6, 4.5, 37, 60, false),
    e("Study_Shelf_1", "Shelf", -21, 4.5, 48.75, 0, false),
    e("Study_Shelf_2", "Shelf", -8.75, 4.5, 45.3, 90, false),
    e("Study_Shelf_3", "Shelf", -23.2, 4.5, 43, 270, false),
    e("NodePlinth_1", "NodePlinth", 11.5, 4.5, 36, 0, true),
    e("NodePlinth_2", "NodePlinth", 11.5, 4.5, 45, 0, true),
    e("NodePlinth_3", "NodePlinth", 20, 4.5, 45.5, 0, true),
    e("Torch_27", "WallTorch", -16, 4.5, 49.5, 0, true),
    e("Torch_28", "WallTorch", 16, 4.5, 49.5, 0, true),
    e("HallLion_A", "LionA", -10.7, 4.5, -34, 270, false),
    e("HallLionChains_A", "LionChains", -10.7, 4.5, -34, 270, false),
    e("HallLion_B", "LionB", 10.7, 4.5, -34, 90, false),
    e("HallLionChains_B", "LionChains", 10.7, 4.5, -34, 90, false),
    e("HallLionHead", "LionHead", 12.2, 4.5, 8.1, 340, false),
    e("Steps_1", "Steps_1", 0, 0, 0, 0, false),
    e("Ramp_1", "Ramp_1", 0, 0, 0, 0, false),
    e("Steps_2", "Steps_2", 0, 0, 0, 0, false),
    e("Ramp_2", "Ramp_2", 0, 0, 0, 0, false),
    e("Steps_3", "Steps_3", 0, 0, 0, 0, false),
    e("Ramp_3", "Ramp_3", 0, 0, 0, 0, false),
    e("Steps_4", "Steps_4", 0, 0, 0, 0, false),
    e("Ramp_4", "Ramp_4", 0, 0, 0, 0, false),
    e("Landings", "Landings", 0, 0, 0, 0, false),
    e("DescentWalls", "DescentWalls", 0, 0, 0, 0, true),
    e("DescentKerb", "DescentKerb", 0, 0, 0, 0, false),
    e("Torch_29", "WallTorch", 7, -9, 3, 90, true),
    e("Torch_30", "WallTorch", -28, -21.833, -3.75, 180, true),
    e("Torch_31", "WallTorch", -62.5, -34.667, -4, 270, true),
    e("Torch_32", "WallTorch", -18, -47.5, -17.5, 180, true),
    e("Torch_33", "WallTorch", -2, -47.5, -17.5, 180, true),
    e("SpiralSteps", "SpiralSteps", 0, 0, 21.7, 0, false),
    e("SpiralShaft", "SpiralShaft", 0, 0, 21.7, 0, true),
    e("ChamberFloor", "ChamberFloor", 0, 0, 0, 0, false),
    e("ChamberWalls", "ChamberWalls", 0, 0, 0, 0, true),
    e("VaultDoor", "VaultDoor", 0, 28.5, 59.15, 0, true),
    e("VaultChains", "VaultChains", 0, 28.5, 59.15, 0, true),
    e("VaultRemains", "VaultRemains", 0, 28.5, 56.4, 0, false),
    e("Torch_34", "WallTorch", -20, 28.5, 40.6, 270, true),
    e("Torch_35", "WallTorch", 20, 28.5, 40.6, 90, true),
    e("Torch_36", "WallTorch", 9, 28.5, 32, 180, true),
    e("Torch_37", "WallTorch", -9, 28.5, 32, 180, true),
    e("Torch_38", "WallTorch", -8.5, 9.174, 21.7, 270, true),
    e("Torch_39", "WallTorch", 0, 13.348, 30.2, 0, true),
    e("Torch_40", "WallTorch", 8.5, 17.522, 21.7, 90, true),
    e("Torch_41", "WallTorch", 0, 21.696, 13.2, 180, true),
    e("Torch_42", "WallTorch", -8.5, 25.87, 21.7, 270, true),
    e("Vine_01", "VineWall", 26, 4.5, -52, 270, false),
    e("Vine_02", "VineWall", -26, 4.5, 30, 90, false),
    e("Vine_03", "VineWall", 26, 4.5, 25, 270, false),
    e("Vine_04", "VineWall", -26, 4.5, -40, 90, false),
    e("Vine_05", "VineWall", 19, 4.5, -62, 0, false),
    e("Vine_06", "VineWallShort", -17, 4.5, -62, 0, false),
    e("Vine_07", "VineWall", -15.5, 4.5, 4.4, 270, false),
    e("Vine_08", "VineWall", 15.5, 4.5, -28, 90, false),
    e("Vine_09", "VineWall", -18, 4.5, 62, 180, false),
    e("Vine_10", "VineWallShort", 12, 4.5, 62, 180, false),
    e("ForecourtPaving", "ForecourtPaving", 0, 0, 0, 0, false),
    e("Gateway", "Gateway", 0, 0, -140, 0, true),
    e("ForecourtLion_B", "LionB", 19.5, 0, -101, 0, false),
    e("ForecourtLion_A", "LionA", -19.5, 0, -101, 0, false),
    e("ForecourtLionHead", "LionHead", 15.6, 0, -108.4, 35, false),
    e("ForecourtDrum_1", "DrumB", 21, 0, -120, 70, false),
    e("ForecourtDrum_2", "DrumA", -21.5, 0, -116, 25, false),
    e("ForecourtDrum_3", "DrumA", -18.6, 0, -127, 110, false),
    e("ForecourtDrum_4", "DrumA", 18.5, 0, -131, 340, false),
    e("ForecourtDrum_5", "DrumB", -22, 0, -90, 80, false),
    e("ForecourtStump_1", "ColumnBrokenB", 20, -0.3, -112, 30, false),
    e("ForecourtStump_2", "ColumnBrokenB", -20, -0.3, -109.5, 200, false),
    e("Grass_01", "GrassTuft", 10.054, 0, -133.486, 341.09, false),
    e("Grass_02", "GrassTuft", -7.594, 0, -96.33, 320.76, false),
    e("Grass_03", "GrassTuft", -9.785, 0, -100.748, 234.61, false),
    e("Grass_04", "GrassTuft", 13.429, 0, -119.253, 47.22, false),
    e("Grass_05", "GrassTuft", -9.191, 0, -109.449, 127.91, false),
    e("Grass_06", "GrassTuft", -6.963, 0, -111.036, 170.69, false),
    e("Grass_07", "GrassTuft", 5.383, 0, -91.326, 53.6, false),
    e("Grass_08", "GrassTuft", 15.409, 0, -120.646, 138.33, false),
    e("Grass_09", "GrassTuft", 1.012, 0, -116.813, 280.75, false),
    e("Grass_10", "GrassTuft", -9.06, 0, -97.683, 281.08, false),
    e("Grass_11", "GrassTuft", -5.939, 0, -91.867, 2.61, false),
    e("Grass_12", "GrassTuft", 4.891, 0, -107.664, 157.39, false),
    e("Grass_13", "GrassTuft", -12.94, 0, -105.088, 3.45, false),
    e("Grass_14", "GrassTuft", -4.588, 0, -104.335, 353.33, false),
    e("Grass_15", "GrassTuft", 14.602, 0, -119.228, 211.26, false),
    e("Grass_16", "GrassTuft", -13.103, 0, -128.8, 357.58, false),
    e("Grass_17", "GrassTuft", -13.539, 0, -102.105, 250.02, false),
    e("Grass_18", "GrassTuft", -3.543, 0, -137.763, 48.03, false),
    e("Grass_19", "GrassTuft", -2.598, 0, -120.452, 91, false),
    e("Grass_20", "GrassTuft", 5.584, 0, -87.489, 191.38, false),
    e("Grass_21", "GrassTuft", -11.226, 0, -129.043, 123.69, false),
    e("Grass_22", "GrassTuft", -6.555, 0, -121.053, 266.48, false),
    e("Grass_23", "GrassTuft", -14.109, 0, -128.892, 209.6, false),
    e("Grass_24", "GrassTuft", 11.648, 0, -104.03, 292.71, false),
    e("Grass_25", "GrassTuft", -14.64, 0, -96.391, 287.23, false),
    e("Grass_26", "GrassTuft", -10.142, 0, -104.675, 113.95, false),
}

-- The spiral stair's invisible ramp: 23 sectors of 22.5 degrees, rising 24 studs.
local SPIRAL_CENTRE = Vector3.new(0, 4.5, 21.7)
local SPIRAL_SECTORS = 23
local SPIRAL_RISE = 24
for i = 1, SPIRAL_SECTORS do
    local step = i - 1
    table.insert(
        LAYOUT,
        e(
            string.format("SpiralRamp_%02d", i),
            "SpiralRampSector",
            SPIRAL_CENTRE.X,
            SPIRAL_CENTRE.Y + step * SPIRAL_RISE / SPIRAL_SECTORS,
            SPIRAL_CENTRE.Z,
            (270 + step * 22.5) % 360,
            false
        )
    )
end

local FLAME = Color3.fromHex("#FF9A3C")
local WARM = Color3.fromHex("#FFC27A")
local PAPER = Color3.fromHex("#E9DDC0")

-- Which node each plinth is (Shared/World/Archive).
local NODE_IDS: { [string]: string } = { NodePlinth_1 = "West", NodePlinth_2 = "North", NodePlinth_3 = "East" }

-- Only looked at: no collision, no raycast hits.
local NO_COLLIDE: { [string]: boolean } = {
    VV_Temple_Steps_1 = true,
    VV_Temple_Steps_2 = true,
    VV_Temple_Steps_3 = true,
    VV_Temple_Steps_4 = true,
    VV_Temple_SpiralSteps = true,
    VV_Temple_VineWall = true,
    VV_Temple_VineWallShort = true,
    VV_Temple_GrassTuft = true,
    VV_Temple_WallTorch = true,
    VV_Temple_LionChains = true,
    VV_Temple_VaultRemains = true,
}

-- Invisible ramps over the stairs: these are what players walk on.
local RAMPS: { [string]: boolean } = {
    VV_Temple_Ramp_1 = true,
    VV_Temple_Ramp_2 = true,
    VV_Temple_Ramp_3 = true,
    VV_Temple_Ramp_4 = true,
    VV_Temple_SpiralRampSector = true,
}

-- Glows that belong to the Warden's dark: magenta, flickering.
local CORRUPT_GLOWS: { [string]: boolean } = {
    VV_Temple_DescentWalls = true,
    VV_Temple_SpiralShaft = true,
    VV_Temple_ChamberWalls = true,
    VV_Temple_VaultDoor = true,
    VV_Temple_VaultChains = true,
}

-- Where a wall torch's flame burns, from the torch's origin.
local TORCH_FLAME = Vector3.new(0, 9.5, -1.1)

local TempleBuild = {}

TempleBuild.KitName = KIT
-- Where the Archive trail ends: just outside the forecourt's broken gateway (-Z).
TempleBuild.StairFootZ = -146
-- The descent cuts through the valley floor's ground layer (Y -4..0) here, temple
-- frame; it stays well inside the stylobate (X ±39), so no hole shows round it.
TempleBuild.GroundClear = table.freeze({ minX = -21, maxX = 8.5, minZ = -25.5, maxZ = 10.5 })
-- Everything below the ground layer that the descent and the Undercroft fill.
TempleBuild.UndergroundClear = table.freeze({ minX = -64, maxX = 60, minZ = -19, maxZ = 126, minY = -60, maxY = -4 })

function TempleBuild.available(): boolean
    return Kit.has(KIT, "VV_Temple_Stylobate") and Kit.has(KIT, "VV_Temple_CellaWalls")
end

local function addLight(part: BasePart, color: Color3, range: number, brightness: number, enabled: boolean?): PointLight
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = range
    lamp.Brightness = brightness
    lamp.Shadows = false
    lamp.Enabled = enabled ~= false
    lamp.Parent = part
    return lamp
end

-- A light at a spot given in the placement's own frame (e.g. a torch's flame).
local function lightAt(
    part: BasePart,
    ground: CFrame,
    offset: Vector3,
    color: Color3,
    range: number,
    brightness: number
)
    local attachment = Instance.new("Attachment")
    attachment.Name = "Flame"
    attachment.Parent = part
    attachment.WorldCFrame = ground * CFrame.new(offset)
    local lamp = Instance.new("PointLight")
    lamp.Color = color
    lamp.Range = range
    lamp.Brightness = brightness
    lamp.Shadows = false
    lamp.Parent = attachment
end

local function quiet(part: BasePart)
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
end

-- The look and job of a glow twin, by the piece it belongs to.
local function dressGlow(glow: BasePart, entry: Placement, ground: CFrame)
    quiet(glow)
    glow.CastShadow = false
    glow.Material = Enum.Material.Neon
    local piece = entry.piece
    if CORRUPT_GLOWS[piece] then
        glow.Color = Palette.CorruptMagenta
        CollectionService:AddTag(glow, "CorruptGlow")
        if piece == "VV_Temple_VaultDoor" then
            addLight(glow, Palette.CorruptMagenta, 30, 1.6)
        elseif piece == "VV_Temple_DescentWalls" then
            addLight(glow, Palette.CorruptMagenta, 40, 0.8)
        end
    elseif piece == "VV_Temple_WallTorch" then
        glow.Color = FLAME
        lightAt(glow, ground, TORCH_FLAME, FLAME, 20, 1.3)
    elseif piece == "VV_Temple_NodePlinth" then
        -- A dead socket until this player feeds it a conduit (ArchiveController).
        glow.Color = Palette.CaveMid
        glow.Material = Enum.Material.Glass
        glow.CanQuery = true
        glow:SetAttribute("NodeId", NODE_IDS[entry.name])
        addLight(glow, Palette.CoreTeal, 16, 1.6, false)
        CollectionService:AddTag(glow, "ArchiveNode")
    else
        -- The Restorers' old light, faint in the ruin.
        glow.Color = Palette.TealDeep
        if piece == "VV_Temple_HallBackWall" then
            addLight(glow, WARM, 50, 0.5)
        end
    end
end

-- Per-player doors: the client opens them by level (TempleController).
local function tagDoor(part: BasePart, entry: Placement, origin: CFrame)
    if entry.piece == "VV_Temple_BronzeDoorL" or entry.piece == "VV_Temple_BronzeDoorR" then
        local left = entry.piece == "VV_Temple_BronzeDoorL"
        -- Each leaf turns on its outer edge and swings outwards onto the porch (-Z), so
        -- the open leaves never cover the doorways inside (Kevin, 23 Dec).
        part:SetAttribute("Hinge", (origin * CFrame.new(if left then 7 else -7, 0, -61.6)).Position)
        part:SetAttribute("Swing", if left then -1 else 1)
        CollectionService:AddTag(part, "TempleDoor")
    end
end

local function place(entry: Placement, origin: CFrame, folder: Instance)
    local ground = origin * CFrame.new(entry.at) * CFrame.Angles(0, math.rad(entry.yaw), 0)
    local part = Kit.place(KIT, entry.piece, entry.name, ground, nil, folder)
    if part ~= nil then
        if NO_COLLIDE[entry.piece] then
            quiet(part)
        elseif RAMPS[entry.piece] then
            part.Transparency = 1
            part.CastShadow = false
            part.CanCollide = true
        end
        tagDoor(part, entry, origin)
    end
    if entry.glow then
        local glow = Kit.place(KIT, entry.piece .. "_Glow", entry.name .. "_Glow", ground, nil, folder)
        if glow ~= nil then
            dressGlow(glow, entry, ground)
            tagDoor(glow, entry, origin)
        end
    end
end

-- The study's door (sinks once the three nodes are powered), and what the study keeps.
local function buildStudy(origin: CFrame, folder: Instance)
    -- The doorway: 6 wide by 10 tall, in the wall at Z 30 to 31.5.
    local door = Build.part(
        "VV_Temple_StudyDoor",
        Vector3.new(6.2, 10, 1.2),
        origin * CFrame.new(-20.25, 4.5 + 5, 30.75),
        Palette.StoneShadow,
        folder,
        { material = Enum.Material.Slate }
    )
    CollectionService:AddTag(door, "ArchiveStudyDoor")
    for i, height in { 3.2, 2.2, 3.2 } do
        local line = Build.part(
            "VV_Temple_StudyDoor_Script",
            Vector3.new(0.3, height, 0.1),
            door.CFrame * CFrame.new(-1.6 + i * 0.8, 0, -0.65),
            Palette.TealDeep,
            folder,
            { material = Enum.Material.Neon, canCollide = false, castShadow = false }
        )
        CollectionService:AddTag(line, "ArchiveStudyDoor")
    end

    -- The Control Blueprint on the lectern's sloping board (25 degrees, front edge low).
    local board = origin
        * CFrame.new(-11.6, 8.241, 37)
        * CFrame.Angles(0, math.rad(60), 0)
        * CFrame.Angles(math.rad(-25), 0, 0)
    local blueprint = Build.part(
        "VV_Temple_ControlBlueprint",
        Vector3.new(2.2, 0.12, 1.6),
        board * CFrame.new(0, 0.08, 0),
        Palette.TealPale,
        folder,
        { material = Enum.Material.Neon, castShadow = false }
    )
    addLight(blueprint, Palette.CoreTeal, 8, 0.8)
    -- The Ancient Access Key standing on the pedestal (top Y 7.9).
    local key = Build.part(
        "VV_Temple_AccessKey",
        Vector3.new(0.5, 1.8, 0.3),
        origin * CFrame.new(-13, 7.9 + 0.92, 44.5) * CFrame.Angles(0, 0, math.rad(12)),
        Palette.Brass,
        folder,
        { material = Enum.Material.Metal }
    )
    addLight(key, WARM, 6, 0.6)
    for part, item in { [blueprint] = "ControlBlueprint", [key] = "AncientAccessKey" } do
        part:SetAttribute("QuestItemId", item)
        part:SetAttribute("NeedsArchiveStudy", true)
        CollectionService:AddTag(part, "QuestItemPickup")
    end
    DiscoveryProps.place(
        "ArchiveMemoryCrystal",
        origin * CFrame.new(-16.5, 4.5, 47.5) * CFrame.Angles(0, 0.5, 0),
        folder
    )
    for i = 1, 3 do
        Build.part(
            "VV_Temple_Study_Paper",
            Vector3.new(1.4, 0.05, 1.8),
            origin * CFrame.new(-15 - i * 1.1, 4.53, 39 + i * 0.7) * CFrame.Angles(0, math.rad(i * 41), 0),
            PAPER,
            folder,
            { canCollide = false }
        )
    end
end

-- The chained door of the spiral stair (level 8), and the Vault door's prompt.
local function buildVaultApproach(origin: CFrame, folder: Instance)
    -- The stair's doorway in the hall's back wall: X -3.5..3.5, Z 11..13, 13 tall.
    local door = Build.part(
        "VV_Temple_SpiralDoor",
        Vector3.new(7.2, 13, 1),
        origin * CFrame.new(0, 4.5 + 6.5, 11.6),
        Palette.BrassShadow,
        folder,
        { material = Enum.Material.Metal }
    )
    door:SetAttribute("Drop", 14)
    CollectionService:AddTag(door, "TempleVaultDoor")
    -- Two chains crossed over it, with a magenta seal where they meet.
    for _, angle in { 38, -38 } do
        local chain = Build.part(
            "VV_Temple_SpiralDoor_Chain",
            Vector3.new(0.5, 14.5, 0.5),
            door.CFrame * CFrame.new(0, 0, -0.75) * CFrame.Angles(0, 0, math.rad(angle)),
            Palette.StoneShadow,
            folder,
            { material = Enum.Material.Metal, canCollide = false }
        )
        CollectionService:AddTag(chain, "TempleVaultChains")
    end
    local seal = Build.part(
        "VV_Temple_SpiralDoor_Seal",
        Vector3.new(1.6, 1.6, 0.4),
        door.CFrame * CFrame.new(0, 0, -1.05) * CFrame.Angles(0, 0, math.rad(45)),
        Palette.CorruptMagenta,
        folder,
        { material = Enum.Material.Neon, canCollide = false, castShadow = false }
    )
    CollectionService:AddTag(seal, "CorruptGlow")
    CollectionService:AddTag(seal, "TempleVaultChains")
    addLight(seal, Palette.CorruptMagenta, 12, 1)

    -- The prompt to go through the Vault door stands at player height in front of it.
    local anchor = Build.part(
        "VV_Temple_VaultPrompt",
        Vector3.new(4, 4, 1),
        origin * CFrame.new(0, 28.5 + 3, 54.5),
        Palette.StoneShadow,
        folder,
        { canCollide = false, castShadow = false }
    )
    anchor.Transparency = 1
    anchor.CanQuery = false
    CollectionService:AddTag(anchor, "WardenVaultDoor")
    -- The Civilisation Mural on the chamber's west wall.
    DiscoveryProps.place(
        "CivilisationMural",
        origin * CFrame.new(-19.4, 28.5, 50) * CFrame.Angles(0, math.rad(90), 0),
        folder
    )
    -- Read as you face the door.
    EchoWritings.place("Temple", origin * CFrame.new(8, 28.5, 47) * CFrame.Angles(0, math.pi, 0), folder)
end

--[[
    Builds the temple into `parent`, its stylobate's ground centre at `origin` (front
    along -Z, towards the Basin). Returns its folder.
]]
function TempleBuild.build(origin: CFrame, parent: Instance): Folder
    local folder = Build.folder("TempleOfTheRestorers", parent)
    for _, entry in LAYOUT do
        place(entry, origin, folder)
    end
    buildStudy(origin, folder)
    buildVaultApproach(origin, folder)
    if UndercroftBuild.available() then
        UndercroftBuild.build(origin, folder)
        DungeonBuild.door(origin * UndercroftBuild.DoorDown, folder)
    end
    return folder
end

return TempleBuild
