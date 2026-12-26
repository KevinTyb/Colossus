--!strict

--[[
    The named areas of Verdant Valley, for area banners, cave lighting and the
    "visited" flags that move objectives on. Pure: positions are plain numbers so
    the rules run in Lune.

    Surface areas are circles on the ground (x, z, radius). The Luminous Caverns lie
    under the valley floor, so anywhere below UndergroundY counts as the Caverns.
    The centres match the greybox (src/server/World/Greybox.luau).
]]

local PlayerFlags = require("../Config/PlayerFlags")
local Sanctuary = require("./Sanctuary")
local WardenArena = require("./WardenArena")

export type AreaId =
    "Camp"
    | "Grove"
    | "Quarry"
    | "Caverns"
    | "Basin"
    | "Ruins"
    | "Complex"
    | "Vault"
    | "Undercroft"
    | "WardenArena"
    | "Sanctuary"

export type AreaDefinition = {
    id: AreaId,
    displayName: string,
    -- Shown under the name on the banner.
    subtitle: string,
    -- The same for a player whose Guardian is awake, where that changes it.
    awakeSubtitle: string?,
    x: number,
    z: number,
    radius: number,
    -- Set the first time the player enters, or nil if entering changes nothing.
    visitFlag: PlayerFlags.FlagId?,
}

local function define(definition: AreaDefinition): AreaDefinition
    return table.freeze(definition)
end

-- Checked in this order, so an overlap goes to the first area listed.
local surface: { AreaDefinition } = {
    define({
        id = "Camp",
        displayName = "Restorer's Camp",
        subtitle = "Safe zone",
        x = 0,
        z = 250,
        radius = 75,
    }),
    define({
        id = "Grove",
        displayName = "Forgotten Grove",
        subtitle = "Level 1 to 2",
        x = -200,
        z = 185,
        radius = 120,
    }),
    define({
        id = "Quarry",
        displayName = "Ironwood Quarry",
        subtitle = "Level 2 to 4",
        x = 220,
        z = 195,
        radius = 110,
        visitFlag = "VisitedQuarry",
    }),
    define({
        id = "Basin",
        displayName = "Guardian's Basin",
        subtitle = "The Guardian sleeps",
        awakeSubtitle = "The Guardian is awake",
        x = 0,
        z = -20,
        radius = 115,
    }),
    define({
        id = "Ruins",
        displayName = "Sentinel Ruins",
        subtitle = "Level 4 to 6",
        x = 240,
        z = -280,
        radius = 95,
        visitFlag = "VisitedRuins",
    }),
    define({
        id = "Complex",
        displayName = "Temple of the Restorers",
        subtitle = "Level 7 and up",
        x = -240,
        z = -300,
        radius = 100,
        visitFlag = "VisitedArchive",
    }),
}
table.freeze(surface)

local caverns = define({
    id = "Caverns",
    displayName = "Luminous Caverns",
    subtitle = "Level 3 to 5",
    x = 400,
    z = 195,
    radius = 0,
    visitFlag = "VisitedCaverns",
})

-- The stair down from the Archive's terrace and the landing before the Vault's gate
-- (World/ArchiveInterior): underground, but not the Caverns.
local vault = define({
    id = "Vault",
    displayName = "The Warden's Vault",
    subtitle = "Level 8 to 10",
    x = -322,
    z = -226,
    radius = 55,
})

-- Under the Temple of the Restorers (World/UndercroftBuild): the descent and the Gate
-- Lion's arena, which lie under the temple's back half and the ground behind it. The
-- circle is centred on them (temple frame (-2, 50.5)) and reaches every corner.
local undercroft = define({
    id = "Undercroft",
    displayName = "The Undercroft",
    subtitle = "Level 8",
    x = -262,
    z = -328,
    radius = 100,
})

-- Through the Vault door at the top of the temple's spiral stair: the Warden's field,
-- far from the valley (Shared/World/WardenArena).
local wardenArena = define({
    id = "WardenArena",
    displayName = "The Warden's Vault",
    subtitle = "The night the hand closed",
    x = WardenArena.X,
    z = WardenArena.Z,
    radius = WardenArena.Reach,
})

-- Up the stairs of light from there, and as far from the valley (Shared/World/Sanctuary).
local sanctuary = define({
    id = "Sanctuary",
    displayName = "The Sanctuary",
    subtitle = "Where the hand never reached",
    x = Sanctuary.X,
    z = Sanctuary.Z,
    radius = Sanctuary.Reach,
})

local byId: { [AreaId]: AreaDefinition } = {
    Caverns = caverns,
    Vault = vault,
    Undercroft = undercroft,
    WardenArena = wardenArena,
    Sanctuary = sanctuary,
}
for _, area in surface do
    byId[area.id] = area
end
table.freeze(byId)

local Areas = {}

-- Below this height a player is underground: in the Vault's descent or the Undercroft,
-- else the Caverns.
Areas.UndergroundY = -8

Areas.surface = surface

function Areas.get(id: AreaId): AreaDefinition
    local area = byId[id]
    if area == nil then
        error(`Unknown area: {id}`, 2)
    end
    return area
end

-- The area at a position, or nil on the open valley between areas.
function Areas.at(x: number, y: number, z: number): AreaDefinition?
    if WardenArena.contains(x, y, z) then
        return wardenArena
    end
    if Sanctuary.contains(x, y, z) then
        return sanctuary
    end
    if y < Areas.UndergroundY then
        -- The Undercroft first: its circle overlaps the old Archive's Vault landing.
        local dx, dz = x - undercroft.x, z - undercroft.z
        if dx * dx + dz * dz <= undercroft.radius * undercroft.radius then
            return undercroft
        end
        dx, dz = x - vault.x, z - vault.z
        if dx * dx + dz * dz <= vault.radius * vault.radius then
            return vault
        end
        return caverns
    end
    for _, area in surface do
        local dx, dz = x - area.x, z - area.z
        if dx * dx + dz * dz <= area.radius * area.radius then
            return area
        end
    end
    return nil
end

return table.freeze(Areas)
