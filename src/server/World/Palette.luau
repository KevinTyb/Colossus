--!strict

-- Greybox colours, taken from the art bible palette.

local function hex(value: string): Color3
    return Color3.fromHex(value)
end

local Palette = {
    LeafBright = hex("#8CCB5E"),
    LeafMid = hex("#4E9A47"),
    LeafDeep = hex("#2F6B45"),
    Moss = hex("#9AB84A"),
    FlowerPink = hex("#F4A3B8"),
    FlowerYellow = hex("#FFD36B"),
    StoneLight = hex("#D6CDB8"),
    StoneMid = hex("#A39886"),
    StoneShadow = hex("#605A55"),
    QuarryOchre = hex("#C98B4E"),
    -- Terrain tints matched to the temple's hand-painted stone (Kevin, 23 Dec: the
    -- same stone look everywhere), measured from TempleKit2's textures.
    TerrainRock = hex("#7C7565"),
    TerrainSlate = hex("#6F695A"),
    TerrainCobble = hex("#7D7765"),
    TerrainSandstone = hex("#866647"),
    QuarryDust = hex("#E2C690"),
    IronRust = hex("#8C4B32"),
    Soil = hex("#7A5A3E"),
    Timber = hex("#A0683C"),
    RoofRed = hex("#C9553F"),
    Plaster = hex("#F2E6CF"),
    River = hex("#4FC3D9"),
    Brass = hex("#D4A24C"),
    BrassShadow = hex("#8F6428"),
    Copper = hex("#C46A3C"),
    CoreTeal = hex("#3EF2D0"),
    TealDeep = hex("#12A89A"),
    TealPale = hex("#C2FFF3"),
    CorruptMagenta = hex("#E8345F"),
    CorruptDusk = hex("#3A1F3D"),
    CaveDark = hex("#10303A"),
    CaveMid = hex("#1E5560"),
    Ink = hex("#2B2A33"),
}

return table.freeze(Palette)
