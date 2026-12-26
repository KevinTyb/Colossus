--!strict

--[[
    The pictures the menus are made of, all on one sheet: the frame of light around a menu,
    the stones you press, and every icon.

    Upload UiSheet.png as an image and paste its id here as "rbxassetid://123". While the id is
    empty the menus draw plain boxes instead, and leave the icons out.

    Everything on the sheet is drawn at twice its size on a 1280 x 720 screen, so it stays
    sharp on bigger ones. Sizes and places here are the sheet's own pixels.
]]

export type SpriteName =
    "Menu"
    | "Smoke"
    | "Streak"
    | "Key"
    | "KeyOn"
    | "KeyGo"
    | "NamePlate"
    | "Diamond"
    | "DiamondOn"
    | "DiamondBig"
    | "Cap"
    | "Gem"
    | "GemOn"
    | "IconIron"
    | "IconCopper"
    | "IconMechanicalScrap"
    | "IconEnergyCrystal"
    | "IconCircuitFragment"
    | "IconAncientAlloy"
    | "IconReinforcedFrame"
    | "IconMechanicalActuator"
    | "IconConductiveWiring"
    | "IconEnergyConduit"
    | "IconAdvancedCircuit"
    | "IconGroundskeeperCore"
    | "IconControlBlueprint"
    | "IconGuardianCore"
    | "IconAncientAccessKey"
    | "IconWardensHead"
    | "IconBlade"
    | "IconPick"
    | "IconScan"
    | "IconJournal"
    | "IconSprint"
    | "IconLock"
    | "IconSatchel"
    | "IconOwl"
    | "IconGuide"
    | "IconClose"
    | "IconFist"
    | "IconSwap"
    | "IconMark"
    | "IconMarkOpen"
    | "IconFold"
    | "IconPlay"

export type Sprite = {
    x: number,
    y: number,
    width: number,
    height: number,
    -- How far in from each side the corners reach. The middle stretches. Nil if it never does.
    corner: number?,
    -- The same from the top and the bottom, where that is different.
    cornerDown: number?,
}

local UiArt = {}

UiArt.Sheet = "rbxassetid://92378491949908"
-- The letters of names and titles. (Everything longer is in Garamond.)
UiArt.TitleFont = "rbxasset://fonts/families/Balthazar.json"
-- The sheet is drawn at this many times its size on screen.
UiArt.Detail = 2
UiArt.SheetSize = 1024
-- How far inside the "Menu" piece its line of light runs (the smoke outside it fades away).
UiArt.MenuLine = 52

local function sprite(x: number, y: number, width: number, height: number, corner: number?, cornerDown: number?): Sprite
    return table.freeze({
        x = x,
        y = y,
        width = width,
        height = height,
        corner = corner,
        cornerDown = cornerDown,
    })
end

local sprites: { [SpriteName]: Sprite } = {
    Menu = sprite(2, 2, 320, 320, 96),
    Smoke = sprite(760, 244, 200, 200, 92),
    Streak = sprite(152, 368, 260, 110, 124, 44),
    Key = sprite(328, 2, 220, 120, 28),
    KeyOn = sprite(554, 2, 220, 120, 28),
    KeyGo = sprite(328, 128, 260, 130, 32),
    NamePlate = sprite(594, 128, 260, 110, 28),
    Diamond = sprite(864, 2, 144, 144),
    DiamondOn = sprite(2, 328, 144, 144),
    DiamondBig = sprite(500, 264, 240, 240),
    Cap = sprite(780, 2, 80, 80),
    Gem = sprite(864, 152, 72, 72),
    GemOn = sprite(942, 152, 72, 72),
    IconIron = sprite(2, 512, 96, 96),
    IconCopper = sprite(106, 512, 96, 96),
    IconMechanicalScrap = sprite(210, 512, 96, 96),
    IconEnergyCrystal = sprite(314, 512, 96, 96),
    IconCircuitFragment = sprite(418, 512, 96, 96),
    IconAncientAlloy = sprite(522, 512, 96, 96),
    IconReinforcedFrame = sprite(626, 512, 96, 96),
    IconMechanicalActuator = sprite(730, 512, 96, 96),
    IconConductiveWiring = sprite(834, 512, 96, 96),
    IconEnergyConduit = sprite(2, 616, 96, 96),
    IconAdvancedCircuit = sprite(106, 616, 96, 96),
    IconGroundskeeperCore = sprite(210, 616, 96, 96),
    IconControlBlueprint = sprite(314, 616, 96, 96),
    IconGuardianCore = sprite(418, 616, 96, 96),
    IconAncientAccessKey = sprite(522, 616, 96, 96),
    IconWardensHead = sprite(626, 616, 96, 96),
    IconBlade = sprite(730, 616, 96, 96),
    IconPick = sprite(834, 616, 96, 96),
    IconScan = sprite(2, 720, 96, 96),
    IconJournal = sprite(106, 720, 96, 96),
    IconSprint = sprite(210, 720, 96, 96),
    IconLock = sprite(314, 720, 96, 96),
    IconSatchel = sprite(418, 720, 96, 96),
    IconOwl = sprite(522, 720, 96, 96),
    IconGuide = sprite(626, 720, 96, 96),
    IconClose = sprite(730, 720, 96, 96),
    IconFist = sprite(834, 720, 96, 96),
    IconSwap = sprite(2, 824, 96, 96),
    IconMark = sprite(106, 824, 96, 96),
    IconMarkOpen = sprite(210, 824, 96, 96),
    IconFold = sprite(314, 824, 96, 96),
    IconPlay = sprite(418, 824, 96, 96),
}
table.freeze(sprites)
UiArt.sprites = sprites

function UiArt.get(name: SpriteName): Sprite
    return sprites[name]
end

-- The icon of an item or a quest item, by its id.
function UiArt.iconOf(id: string): SpriteName?
    local name: any = `Icon{id}`
    return if sprites[name] ~= nil then name else nil
end

-- True for an empty id (not uploaded yet) or a proper asset id.
function UiArt.isValidImage(id: string): boolean
    return id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil
end

return UiArt
