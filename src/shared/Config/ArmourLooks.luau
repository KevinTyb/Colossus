--!strict

--[[
    What the dungeon's armour is called and looks like (rules and chances: Dungeon/Armour).

    A set is one design in five steps: every rarity wears all that the one below it has, and adds
    something of its own (`from`). The blocks below stand in for the art, which isn't made yet
    (Dungeon/ArmourBody builds them).

    Blocks are measured on the limbs of a plain Roblox figure (`Limbs`), from the middle of each:
    x to its right, y up, z to its back. Whatever is on an arm or a leg is written for the right
    one and mirrored for the left. Pure: tested in Lune.
]]

local Armour = require("../Dungeon/Armour")

export type LimbId =
    "Head"
    | "UpperTorso"
    | "LowerTorso"
    | "UpperArm"
    | "LowerArm"
    | "Hand"
    | "UpperLeg"
    | "LowerLeg"
    | "Foot"
export type Numbers = { number }
-- `rest`: where its middle is when the figure stands straight, from the ground under it.
export type Limb = { size: Numbers, rest: Numbers, isPair: boolean }
export type Paint = "Metal" | "Dark" | "Trim" | "Light"
export type Block = {
    limb: LimbId,
    at: Numbers,
    size: Numbers,
    -- Degrees round x, y and z.
    turn: Numbers?,
    paint: Paint,
    -- The rarity that adds it (1: all of them).
    from: number?,
    -- The same once more on the other side of a limb that is in the middle.
    pair: boolean?,
}
export type Coat = { color: string, material: string }
export type Look = {
    name: string,
    -- Its pieces, and a line about each.
    pieces: { [Armour.SlotId]: { name: string, line: string } },
    metal: Coat,
    dark: Coat,
    light: string,
    -- Whether your own hair shows under the helmet.
    keepsHair: boolean?,
}

local ArmourLooks = {}

local limbs: { [LimbId]: Limb } = {
    Head = { size = { 1.2, 1.2, 1.2 }, rest = { 0, 4.6, 0 }, isPair = false },
    UpperTorso = { size = { 2, 1.6, 1 }, rest = { 0, 3.2, 0 }, isPair = false },
    LowerTorso = { size = { 2, 0.4, 1 }, rest = { 0, 2.2, 0 }, isPair = false },
    UpperArm = { size = { 1, 1.17, 1 }, rest = { 1.5, 3.37, 0 }, isPair = true },
    LowerArm = { size = { 1, 1.05, 1 }, rest = { 1.5, 2.78, 0 }, isPair = true },
    Hand = { size = { 1, 0.3, 1 }, rest = { 1.5, 2.15, 0 }, isPair = true },
    UpperLeg = { size = { 1, 1.22, 1 }, rest = { 0.5, 1.58, 0 }, isPair = true },
    LowerLeg = { size = { 1, 1.19, 1 }, rest = { 0.5, 0.8, 0 }, isPair = true },
    Foot = { size = { 1, 0.3, 1 }, rest = { 0.5, 0.15, 0 }, isPair = true },
}
ArmourLooks.Limbs = table.freeze(limbs)

-- Which limbs a piece covers. No limb belongs to two.
local covers: { [Armour.SlotId]: { LimbId } } = {
    Helmet = { "Head" },
    Chest = { "UpperTorso", "LowerTorso", "UpperArm" },
    Arms = { "LowerArm", "Hand" },
    Legs = { "UpperLeg", "LowerLeg", "Foot" },
}
ArmourLooks.Covers = table.freeze(covers)

-- The metal of the edges and rivets, from Common to Legendary, and the Restorers' own.
local trims: { [Armour.RarityId]: string } = {
    Common = "#7D7A73",
    Uncommon = "#A9794A",
    Rare = "#A9C4DC",
    Epic = "#A48BE0",
    Legendary = "#F0B94F",
    Restorer = "#D9B26A",
}
ArmourLooks.Trims = table.freeze(trims)

local looks: { [Armour.SetId]: Look } = {
    ScrapKing = {
        name = "The Scrap King's armour",
        pieces = {
            Helmet = {
                name = "Scrap Crown",
                line = "Bent from the bars of a furnace door. It never asked whose door it was.",
            },
            Chest = {
                name = "Scrap King's Plate",
                line = "Eleven machines gave a plate each. None of them offered.",
            },
            Arms = {
                name = "Scrap King's Gauntlets",
                line = "Still warm, however long you leave them lying.",
            },
            Legs = {
                name = "Scrap King's Greaves",
                line = "No two rivets are alike. It limped in them, and nobody laughed.",
            },
        },
        metal = { color = "#8C6B4E", material = "CorrodedMetal" },
        dark = { color = "#40372F", material = "Metal" },
        light = "#FF9A45",
    },
    TwinSentinels = {
        name = "The Two Sentinels' armour",
        pieces = {
            Helmet = {
                name = "Sentinel's Hood",
                line = "The rim is worn thin on one side, where it leaned against the other.",
            },
            Chest = {
                name = "Sentinel's Breastplate",
                line = "Poured from one ladle, with another just like it.",
            },
            Arms = {
                name = "Sentinel's Vambraces",
                line = "Scratched on the inside, by whoever stood beside them.",
            },
            Legs = {
                name = "Sentinel's Greaves",
                line = "They stood so long that the floor kept their shape.",
            },
        },
        metal = { color = "#8F978C", material = "Metal" },
        dark = { color = "#39433F", material = "Slate" },
        light = "#6FE3D2",
    },
    Swordswoman = {
        name = "The Unfinished Daughter's armour",
        pieces = {
            Helmet = {
                name = "Daughter's Circlet",
                line = "The sculptor marked where a crown should go, and went to look for the gold.",
            },
            Chest = {
                name = "Daughter's Long Coat",
                line = "Carved as thin as cloth. It moves when nobody is looking.",
            },
            Arms = {
                name = "Daughter's Sleeves",
                line = "The chisel marks run down both arms and stop at the wrists.",
            },
            Legs = {
                name = "Daughter's Boots",
                line = "One is polished. The other is still waiting for it.",
            },
        },
        metal = { color = "#D3CBBA", material = "Limestone" },
        dark = { color = "#5A5149", material = "Fabric" },
        light = "#F6E7BE",
        keepsHair = true,
    },
    Restorer = {
        name = "What the Restorers wore",
        pieces = {
            Helmet = {
                name = "Restorer's Hood",
                line = "They wore it up while they worked, so the giants would not see them worry.",
            },
            Chest = {
                name = "Restorer's Mantle",
                line = "Patched at the elbow with a piece of somebody else's.",
            },
            Arms = {
                name = "Restorer's Gloves",
                line = "The fingertips are worn through. Nobody has worn out a pair since.",
            },
            Legs = {
                name = "Restorer's Boots",
                line = "The mud on them is from the last night before the Stilling.",
            },
        },
        metal = { color = "#41575C", material = "Fabric" },
        dark = { color = "#262E33", material = "Fabric" },
        light = "#7CF5DC",
    },
}
ArmourLooks.looks = table.freeze(looks)

-- The stand-ins --------------------------------------------------------------------------

local blocks: { [Armour.SetId]: { Block } } = {
    -- Plates of many machines, and a crown of bent bars.
    ScrapKing = {
        { limb = "Head", at = { 0, 0.46, 0 }, size = { 1.36, 0.42, 1.36 }, paint = "Metal" },
        { limb = "Head", at = { 0, -0.06, 0.61 }, size = { 1.36, 0.86, 0.18 }, paint = "Metal" },
        { limb = "Head", at = { 0.65, -0.14, 0.14 }, size = { 0.16, 0.7, 0.92 }, paint = "Dark", pair = true },
        { limb = "Head", at = { 0, 0.22, -0.64 }, size = { 1.44, 0.18, 0.2 }, paint = "Trim" },
        { limb = "Head", at = { 0, 0.92, -0.58 }, size = { 0.2, 0.6, 0.14 }, paint = "Dark" },
        {
            limb = "Head",
            at = { 0.44, 0.86, -0.52 },
            size = { 0.18, 0.5, 0.14 },
            turn = { 0, -20, -10 },
            paint = "Dark",
            pair = true,
        },
        {
            limb = "Head",
            at = { 0.64, 0.84, 0.05 },
            size = { 0.14, 0.46, 0.2 },
            turn = { 0, 0, -14 },
            paint = "Trim",
            from = 2,
            pair = true,
        },
        {
            limb = "Head",
            at = { 0.4, 0.84, 0.6 },
            size = { 0.2, 0.46, 0.14 },
            turn = { -12, 0, -8 },
            paint = "Trim",
            from = 3,
            pair = true,
        },
        {
            limb = "Head",
            at = { 0, 0.24, -0.74 },
            size = { 0.24, 0.24, 0.1 },
            turn = { 0, 0, 45 },
            paint = "Light",
            from = 4,
        },
        {
            limb = "Head",
            at = { 0.78, 1, -0.3 },
            size = { 0.16, 0.95, 0.2 },
            turn = { 12, 0, -24 },
            paint = "Trim",
            from = 5,
            pair = true,
        },

        { limb = "UpperTorso", at = { 0, 0.2, -0.56 }, size = { 2.08, 1.06, 0.16 }, paint = "Metal" },
        { limb = "UpperTorso", at = { 0, 0.08, 0.55 }, size = { 2.08, 1.36, 0.12 }, paint = "Metal" },
        {
            limb = "UpperTorso",
            at = { 0.44, 0.28, -0.67 },
            size = { 0.94, 0.7, 0.1 },
            turn = { 0, 0, 8 },
            paint = "Dark",
        },
        { limb = "UpperTorso", at = { 0, 0.82, 0 }, size = { 1.34, 0.24, 1.16 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0, -0.54, -0.55 }, size = { 1.8, 0.46, 0.14 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0, -0.29, -0.65 }, size = { 2.12, 0.11, 0.08 }, paint = "Trim", from = 2 },
        {
            limb = "UpperTorso",
            at = { -0.46, 0.24, -0.68 },
            size = { 0.2, 1.1, 0.08 },
            turn = { 0, 0, 20 },
            paint = "Trim",
            from = 3,
        },
        {
            limb = "UpperTorso",
            at = { 0, 0.18, -0.74 },
            size = { 0.42, 0.42, 0.1 },
            turn = { 0, 0, 45 },
            paint = "Light",
            from = 4,
        },
        { limb = "LowerTorso", at = { 0, 0.02, 0 }, size = { 2.1, 0.3, 1.12 }, paint = "Dark" },
        { limb = "LowerTorso", at = { 0, 0.02, -0.6 }, size = { 0.42, 0.34, 0.1 }, paint = "Trim", from = 2 },
        {
            limb = "UpperArm",
            at = { 0.06, 0.42, 0 },
            size = { 1.22, 0.46, 1.2 },
            turn = { 0, 0, -8 },
            paint = "Metal",
        },
        { limb = "UpperArm", at = { 0.06, 0.14, 0 }, size = { 1.16, 0.16, 1.12 }, paint = "Dark" },
        {
            limb = "UpperArm",
            at = { 0.5, 0.78, 0 },
            size = { 0.2, 0.5, 0.2 },
            turn = { 0, 0, -26 },
            paint = "Trim",
            from = 3,
        },
        {
            limb = "UpperArm",
            at = { 0.24, 0.8, 0 },
            size = { 0.18, 0.7, 0.18 },
            turn = { 0, 0, -10 },
            paint = "Trim",
            from = 5,
        },

        { limb = "LowerArm", at = { 0, -0.06, 0 }, size = { 1.16, 0.78, 1.16 }, paint = "Metal" },
        { limb = "LowerArm", at = { 0, 0.36, 0 }, size = { 1.28, 0.18, 1.28 }, paint = "Dark" },
        { limb = "LowerArm", at = { 0, -0.4, 0 }, size = { 1.22, 0.11, 1.22 }, paint = "Trim", from = 2 },
        { limb = "LowerArm", at = { 0.62, 0, 0 }, size = { 0.12, 0.5, 0.5 }, paint = "Trim", from = 3 },
        { limb = "LowerArm", at = { 0.68, 0, 0 }, size = { 0.06, 0.34, 0.18 }, paint = "Light", from = 4 },
        {
            limb = "LowerArm",
            at = { 0.66, 0.42, 0 },
            size = { 0.14, 0.5, 0.2 },
            turn = { 0, 0, -18 },
            paint = "Trim",
            from = 5,
        },
        { limb = "Hand", at = { 0.48, 0.02, 0 }, size = { 0.16, 0.3, 0.96 }, paint = "Dark" },

        { limb = "UpperLeg", at = { 0.5, 0.12, 0 }, size = { 0.16, 0.8, 1.04 }, paint = "Metal" },
        { limb = "UpperLeg", at = { 0, 0.14, -0.53 }, size = { 0.92, 0.72, 0.12 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0, 0.14, 0.53 }, size = { 0.92, 0.9, 0.12 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0.6, -0.2, 0 }, size = { 0.06, 0.1, 1.06 }, paint = "Trim", from = 3 },
        { limb = "LowerLeg", at = { 0, -0.08, 0 }, size = { 1.14, 0.84, 1.14 }, paint = "Metal" },
        { limb = "LowerLeg", at = { 0, 0.42, -0.56 }, size = { 0.84, 0.42, 0.22 }, paint = "Dark" },
        { limb = "LowerLeg", at = { 0, 0.42, -0.7 }, size = { 0.5, 0.12, 0.08 }, paint = "Trim", from = 2 },
        {
            limb = "LowerLeg",
            at = { 0, -0.02, -0.62 },
            size = { 0.24, 0.24, 0.08 },
            turn = { 0, 0, 45 },
            paint = "Light",
            from = 4,
        },
        {
            limb = "LowerLeg",
            at = { 0, 0.76, -0.68 },
            size = { 0.18, 0.4, 0.14 },
            turn = { 14, 0, 0 },
            paint = "Trim",
            from = 5,
        },
        { limb = "Foot", at = { 0, 0.02, -0.06 }, size = { 1.12, 0.32, 1.2 }, paint = "Dark" },
    },
    -- A deep hood over smooth plates that lie one over the other.
    TwinSentinels = {
        { limb = "Head", at = { 0, 0.66, 0.06 }, size = { 1.26, 0.2, 1.36 }, paint = "Dark" },
        { limb = "Head", at = { 0, 0, 0.64 }, size = { 1.42, 1.34, 0.16 }, paint = "Dark" },
        { limb = "Head", at = { 0.67, 0.02, 0.02 }, size = { 0.16, 1.32, 1.3 }, paint = "Dark", pair = true },
        {
            limb = "Head",
            at = { 0, 0.62, -0.68 },
            size = { 1.3, 0.16, 0.34 },
            turn = { -28, 0, 0 },
            paint = "Metal",
        },
        { limb = "Head", at = { 0.68, 0.04, -0.68 }, size = { 0.18, 1.2, 0.1 }, paint = "Trim", from = 2, pair = true },
        { limb = "Head", at = { 0, 0.5, -0.83 }, size = { 1.32, 0.1, 0.1 }, paint = "Trim", from = 3 },
        {
            limb = "Head",
            at = { 0, 0.62, -0.88 },
            size = { 0.22, 0.22, 0.08 },
            turn = { 0, 0, 45 },
            paint = "Light",
            from = 4,
        },
        {
            limb = "Head",
            at = { 0, 0.96, 0.16 },
            size = { 0.14, 0.5, 1.3 },
            turn = { -10, 0, 0 },
            paint = "Trim",
            from = 5,
        },

        { limb = "UpperTorso", at = { 0, 0.16, -0.56 }, size = { 1.96, 1.16, 0.16 }, paint = "Metal" },
        { limb = "UpperTorso", at = { 0, 0.1, -0.67 }, size = { 0.34, 1.2, 0.1 }, paint = "Metal" },
        { limb = "UpperTorso", at = { 0, 0.1, 0.55 }, size = { 1.96, 1.36, 0.12 }, paint = "Metal" },
        { limb = "UpperTorso", at = { 0, 0.76, 0 }, size = { 2.16, 0.28, 1.28 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0, -0.6, 0 }, size = { 2.06, 0.3, 1.1 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0, 0.55, -0.7 }, size = { 2, 0.1, 0.1 }, paint = "Trim", from = 2 },
        {
            limb = "UpperTorso",
            at = { 0.7, 0.1, -0.67 },
            size = { 0.12, 0.9, 0.08 },
            paint = "Trim",
            from = 3,
            pair = true,
        },
        { limb = "UpperTorso", at = { 0, 0.12, -0.74 }, size = { 0.1, 0.8, 0.06 }, paint = "Light", from = 4 },
        { limb = "LowerTorso", at = { 0, 0.04, 0 }, size = { 2.08, 0.26, 1.12 }, paint = "Metal" },
        { limb = "LowerTorso", at = { 0, -0.36, -0.6 }, size = { 0.6, 0.7, 0.08 }, paint = "Dark" },
        {
            limb = "UpperArm",
            at = { 0.06, 0.44, 0 },
            size = { 1.2, 0.34, 1.22 },
            turn = { 0, 0, -10 },
            paint = "Metal",
        },
        {
            limb = "UpperArm",
            at = { 0.12, 0.16, 0 },
            size = { 1.16, 0.26, 1.16 },
            turn = { 0, 0, -10 },
            paint = "Dark",
        },
        {
            limb = "UpperArm",
            at = { 0.08, 0.63, 0 },
            size = { 1.24, 0.08, 0.3 },
            turn = { 0, 0, -10 },
            paint = "Trim",
            from = 3,
        },
        {
            limb = "UpperArm",
            at = { 0.6, 0.66, 0 },
            size = { 0.12, 0.7, 0.7 },
            turn = { 0, 0, -20 },
            paint = "Trim",
            from = 5,
        },

        { limb = "LowerArm", at = { 0, 0, 0 }, size = { 1.14, 0.92, 1.14 }, paint = "Metal" },
        { limb = "LowerArm", at = { 0.6, 0.04, 0 }, size = { 0.1, 0.9, 0.4 }, paint = "Dark" },
        { limb = "LowerArm", at = { 0, 0.42, 0 }, size = { 1.2, 0.1, 1.2 }, paint = "Trim", from = 2 },
        { limb = "LowerArm", at = { 0, -0.42, 0 }, size = { 1.2, 0.1, 1.2 }, paint = "Trim", from = 3 },
        { limb = "LowerArm", at = { 0.67, 0.04, 0 }, size = { 0.06, 0.6, 0.1 }, paint = "Light", from = 4 },
        {
            limb = "LowerArm",
            at = { 0.72, 0.2, 0.3 },
            size = { 0.1, 0.8, 0.3 },
            turn = { -14, 0, 0 },
            paint = "Trim",
            from = 5,
        },
        { limb = "Hand", at = { 0, 0.04, 0 }, size = { 1.06, 0.18, 1.06 }, paint = "Dark" },

        { limb = "UpperLeg", at = { 0, 0.1, -0.54 }, size = { 0.96, 0.86, 0.14 }, paint = "Metal" },
        { limb = "UpperLeg", at = { 0.5, 0.16, 0 }, size = { 0.14, 0.8, 1.02 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0, 0.12, 0.54 }, size = { 0.98, 0.9, 0.12 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0, -0.28, -0.62 }, size = { 0.98, 0.09, 0.06 }, paint = "Trim", from = 3 },
        { limb = "LowerLeg", at = { 0, -0.04, 0 }, size = { 1.12, 1, 1.12 }, paint = "Metal" },
        { limb = "LowerLeg", at = { 0, 0.06, -0.6 }, size = { 0.3, 1.02, 0.12 }, paint = "Dark" },
        { limb = "LowerLeg", at = { 0, 0.5, 0 }, size = { 1.18, 0.1, 1.18 }, paint = "Trim", from = 2 },
        { limb = "LowerLeg", at = { 0, 0.06, -0.68 }, size = { 0.1, 0.7, 0.06 }, paint = "Light", from = 4 },
        {
            limb = "LowerLeg",
            at = { 0.6, 0.36, 0.1 },
            size = { 0.1, 0.6, 0.6 },
            turn = { 0, 0, -10 },
            paint = "Trim",
            from = 5,
        },
        { limb = "Foot", at = { 0, 0.01, -0.05 }, size = { 1.1, 0.3, 1.16 }, paint = "Dark" },
    },
    -- Pale stone over a long coat, and the wedges they left in it.
    Swordswoman = {
        { limb = "Head", at = { 0, 0.34, -0.63 }, size = { 1.3, 0.14, 0.1 }, paint = "Trim" },
        { limb = "Head", at = { 0, 0.34, 0.63 }, size = { 1.3, 0.14, 0.1 }, paint = "Trim" },
        { limb = "Head", at = { 0.65, 0.34, 0 }, size = { 0.1, 0.14, 1.32 }, paint = "Trim", pair = true },
        { limb = "Head", at = { 0, 0.5, -0.66 }, size = { 0.22, 0.4, 0.1 }, paint = "Metal" },
        {
            limb = "Head",
            at = { 0.34, 0.5, -0.65 },
            size = { 0.14, 0.32, 0.08 },
            turn = { 0, 0, -12 },
            paint = "Metal",
            from = 2,
            pair = true,
        },
        { limb = "Head", at = { 0.7, 0.1, -0.2 }, size = { 0.08, 0.5, 0.3 }, paint = "Trim", from = 3, pair = true },
        {
            limb = "Head",
            at = { 0, 0.36, -0.73 },
            size = { 0.16, 0.16, 0.08 },
            turn = { 0, 0, 45 },
            paint = "Light",
            from = 4,
        },
        {
            limb = "Head",
            at = { 0.72, 0.7, 0.1 },
            size = { 0.08, 0.8, 0.34 },
            turn = { -24, 0, -14 },
            paint = "Trim",
            from = 5,
            pair = true,
        },

        { limb = "UpperTorso", at = { 0, 0.3, -0.54 }, size = { 1.7, 0.9, 0.12 }, paint = "Metal" },
        { limb = "UpperTorso", at = { 0, -0.02, 0.54 }, size = { 2.06, 1.64, 0.1 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0.96, -0.02, -0.02 }, size = { 0.16, 1.64, 1.1 }, paint = "Dark", pair = true },
        { limb = "UpperTorso", at = { 0.66, -0.46, -0.55 }, size = { 0.6, 0.76, 0.1 }, paint = "Dark", pair = true },
        { limb = "UpperTorso", at = { 0, 0.84, 0.36 }, size = { 1.3, 0.34, 0.4 }, paint = "Dark" },
        {
            limb = "UpperTorso",
            at = { 0.36, -0.46, -0.61 },
            size = { 0.08, 0.76, 0.06 },
            paint = "Trim",
            from = 2,
            pair = true,
        },
        {
            limb = "UpperTorso",
            at = { -0.4, 0.3, -0.62 },
            size = { 0.1, 0.8, 0.06 },
            turn = { 0, 0, 34 },
            paint = "Trim",
            from = 3,
        },
        {
            limb = "UpperTorso",
            at = { 0.36, 0.3, -0.62 },
            size = { 0.1, 0.7, 0.06 },
            turn = { 0, 0, -20 },
            paint = "Light",
            from = 4,
        },
        { limb = "UpperTorso", at = { 0, -0.46, -0.52 }, size = { 0.9, 0.7, 0.08 }, paint = "Metal" },
        { limb = "LowerTorso", at = { 0, -0.02, 0 }, size = { 2.06, 0.4, 1.08 }, paint = "Dark" },
        { limb = "LowerTorso", at = { 0, 0.05, 0 }, size = { 2.12, 0.18, 1.14 }, paint = "Trim", from = 2 },
        { limb = "UpperArm", at = { 0, 0.02, 0 }, size = { 1.1, 1.16, 1.1 }, paint = "Dark" },
        {
            limb = "UpperArm",
            at = { 0.1, 0.52, 0 },
            size = { 1.1, 0.24, 1.18 },
            turn = { 0, 0, -10 },
            paint = "Metal",
        },
        {
            limb = "UpperArm",
            at = { 0.56, 0.36, 0 },
            size = { 0.1, 0.6, 0.7 },
            turn = { 0, 0, -8 },
            paint = "Trim",
            from = 5,
        },

        { limb = "LowerArm", at = { 0, 0, 0 }, size = { 1.1, 0.98, 1.1 }, paint = "Dark" },
        { limb = "LowerArm", at = { 0, -0.36, 0 }, size = { 1.22, 0.28, 1.22 }, paint = "Metal" },
        { limb = "LowerArm", at = { 0, -0.18, 0 }, size = { 1.24, 0.07, 1.24 }, paint = "Trim", from = 2 },
        { limb = "LowerArm", at = { 0.58, 0.16, 0 }, size = { 0.08, 0.5, 0.36 }, paint = "Metal", from = 3 },
        { limb = "LowerArm", at = { 0.63, 0.16, 0 }, size = { 0.05, 0.36, 0.08 }, paint = "Light", from = 4 },
        {
            limb = "LowerArm",
            at = { 0.68, -0.2, 0.2 },
            size = { 0.08, 0.6, 0.26 },
            turn = { -20, 0, -6 },
            paint = "Trim",
            from = 5,
        },
        { limb = "Hand", at = { 0.5, 0.02, 0 }, size = { 0.1, 0.28, 0.9 }, paint = "Metal" },

        -- (The tails of the coat, one on each leg, so that they move with it.)
        { limb = "UpperLeg", at = { 0, -0.24, 0.57 }, size = { 1.02, 1.66, 0.1 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0.52, -0.1, 0.12 }, size = { 0.1, 1.4, 0.94 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0, -1.03, 0.6 }, size = { 1.04, 0.09, 0.1 }, paint = "Trim", from = 3 },
        { limb = "LowerLeg", at = { 0, -0.02, 0 }, size = { 1.1, 1.06, 1.1 }, paint = "Metal" },
        { limb = "LowerLeg", at = { 0, 0.5, -0.1 }, size = { 1.16, 0.16, 1.24 }, paint = "Metal" },
        { limb = "LowerLeg", at = { 0, 0.36, 0 }, size = { 1.16, 0.08, 1.16 }, paint = "Trim", from = 2 },
        {
            limb = "LowerLeg",
            at = { 0.2, 0, -0.57 },
            size = { 0.08, 0.7, 0.06 },
            turn = { 0, 0, 16 },
            paint = "Light",
            from = 4,
        },
        {
            limb = "LowerLeg",
            at = { 0.6, -0.2, 0.2 },
            size = { 0.08, 0.5, 0.3 },
            turn = { -30, 0, 0 },
            paint = "Trim",
            from = 5,
        },
        { limb = "Foot", at = { 0, 0, -0.06 }, size = { 1.08, 0.3, 1.16 }, paint = "Metal" },
    },
    -- Work clothes: a hood, a short mantle, brass where it wears out, and a seam that still glows.
    Restorer = {
        { limb = "Head", at = { 0, 0.66, 0.08 }, size = { 1.34, 0.18, 1.34 }, paint = "Metal" },
        { limb = "Head", at = { 0, 0, 0.66 }, size = { 1.44, 1.3, 0.18 }, paint = "Metal" },
        { limb = "Head", at = { 0.68, 0.02, 0.06 }, size = { 0.16, 1.34, 1.24 }, paint = "Metal", pair = true },
        { limb = "Head", at = { 0, 0.3, 0.86 }, size = { 0.9, 0.7, 0.3 }, turn = { 24, 0, 0 }, paint = "Metal" },
        { limb = "Head", at = { 0, 0.62, -0.62 }, size = { 1.46, 0.14, 0.12 }, paint = "Trim" },
        { limb = "Head", at = { 0.7, 0, -0.58 }, size = { 0.14, 1.2, 0.1 }, paint = "Trim", pair = true },
        {
            limb = "Head",
            at = { 0, 0.66, -0.7 },
            size = { 0.2, 0.2, 0.08 },
            turn = { 0, 0, 45 },
            paint = "Light",
        },
        { limb = "UpperTorso", at = { 0, 0, -0.54 }, size = { 2.04, 1.6, 0.1 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0, 0, 0.54 }, size = { 2.04, 1.6, 0.1 }, paint = "Dark" },
        { limb = "UpperTorso", at = { 0, 0.56, 0 }, size = { 2.24, 0.56, 1.3 }, paint = "Metal" },
        { limb = "UpperTorso", at = { 0, 0.28, 0 }, size = { 2.28, 0.09, 1.34 }, paint = "Trim" },
        {
            limb = "UpperTorso",
            at = { 0, 0.5, -0.7 },
            size = { 0.34, 0.34, 0.1 },
            turn = { 0, 0, 45 },
            paint = "Trim",
        },
        {
            limb = "UpperTorso",
            at = { 0, 0.5, -0.76 },
            size = { 0.18, 0.18, 0.06 },
            turn = { 0, 0, 45 },
            paint = "Light",
        },
        { limb = "UpperTorso", at = { 0, -0.3, -0.6 }, size = { 0.07, 0.9, 0.06 }, paint = "Light" },
        { limb = "LowerTorso", at = { 0, 0.04, 0 }, size = { 2.1, 0.28, 1.14 }, paint = "Trim" },
        { limb = "LowerTorso", at = { 0.8, -0.12, -0.6 }, size = { 0.4, 0.44, 0.2 }, paint = "Dark" },
        { limb = "UpperArm", at = { 0.04, 0.3, 0 }, size = { 1.16, 0.6, 1.16 }, paint = "Metal" },
        { limb = "UpperArm", at = { 0.04, 0.02, 0 }, size = { 1.2, 0.08, 1.2 }, paint = "Trim" },
        { limb = "LowerArm", at = { 0, -0.06, 0 }, size = { 1.12, 0.86, 1.12 }, paint = "Dark" },
        { limb = "LowerArm", at = { 0, 0.38, 0 }, size = { 1.24, 0.2, 1.24 }, paint = "Metal" },
        { limb = "LowerArm", at = { 0.58, -0.08, 0 }, size = { 0.08, 0.6, 0.5 }, paint = "Trim" },
        { limb = "LowerArm", at = { 0.63, -0.08, 0 }, size = { 0.05, 0.44, 0.09 }, paint = "Light" },
        { limb = "Hand", at = { 0, 0.05, 0 }, size = { 1.06, 0.18, 1.06 }, paint = "Dark" },
        { limb = "UpperLeg", at = { 0, 0.08, -0.54 }, size = { 1, 0.96, 0.1 }, paint = "Metal" },
        { limb = "UpperLeg", at = { 0.52, 0.08, 0.04 }, size = { 0.1, 0.96, 1.02 }, paint = "Metal" },
        { limb = "UpperLeg", at = { 0, 0.06, 0.56 }, size = { 1, 1, 0.1 }, paint = "Metal" },
        { limb = "UpperLeg", at = { 0, -0.38, -0.56 }, size = { 1.02, 0.08, 0.1 }, paint = "Trim" },
        { limb = "LowerLeg", at = { 0, -0.1, 0 }, size = { 1.12, 0.94, 1.12 }, paint = "Dark" },
        { limb = "LowerLeg", at = { 0, 0.36, 0 }, size = { 1.28, 0.2, 1.28 }, paint = "Metal" },
        { limb = "LowerLeg", at = { 0, 0, -0.6 }, size = { 0.5, 0.5, 0.1 }, paint = "Trim" },
        { limb = "LowerLeg", at = { 0, 0, -0.66 }, size = { 0.09, 0.4, 0.05 }, paint = "Light" },
        { limb = "Foot", at = { 0, 0.01, -0.06 }, size = { 1.1, 0.32, 1.18 }, paint = "Dark" },
    },
}

local stepOf: { [string]: number } = {}
for i, rarity in Armour.rarities do
    -- (The Restorers' set has one step, with everything in it.)
    stepOf[rarity.id] = if rarity.id == "Restorer" then 1 else i
end

-- How many steps of its set a piece of this rarity has.
function ArmourLooks.step(rarity: Armour.RarityId): number
    return stepOf[rarity]
end

-- The stand-in blocks of one piece on one limb.
function ArmourLooks.blocks(set: Armour.SetId, limb: LimbId, step: number): { Block }
    local list: { Block } = {}
    for _, block in blocks[set] do
        if block.limb == limb and (block.from or 1) <= step then
            table.insert(list, block)
        end
    end
    return list
end

function ArmourLooks.name(piece: Armour.Piece): string
    return looks[piece.set].pieces[piece.slot].name
end

function ArmourLooks.line(piece: Armour.Piece): string
    return looks[piece.set].pieces[piece.slot].line
end

return table.freeze(ArmourLooks)
