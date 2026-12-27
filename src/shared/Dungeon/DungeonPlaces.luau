--!strict

--[[
    The places of the dungeon, one for each floor (Kevin's pick, 27 Dec 2026): the Buried
    Foundry, the Drowned Halls and the Unfinished Giants. Below the third the three come again.
    Pure: tested in Lune.
]]

local Music = require("../Config/Music")
local RoomPlan = require("./RoomPlan")

-- Colours are hex.
export type Light = {
    brightness: number,
    exposure: number,
    ambient: string,
    air: string,
    decay: string,
    density: number,
    haze: number,
}

export type Place = {
    theme: RoomPlan.Theme,
    name: string,
    -- Under its name, when you come in.
    words: string,
    -- What runs in the channels at the sides, and the light that comes off it.
    metal: string,
    isGlowing: boolean,
    -- What is alight there: the lamps, and the strips along the ways between the rooms.
    glow: string,
    light: Light,
    -- While the rooms are fought, and for the boss.
    music: Music.PlaylistId,
    bossMusic: Music.PlaylistId,
}

local function place(given: Place): Place
    table.freeze(given.light)
    return table.freeze(given)
end

local places: { Place } = {
    place({
        theme = "Foundry",
        name = "The Buried Foundry",
        words = "Nobody ever told it to stop",
        metal = "#FF7A2E",
        isGlowing = true,
        glow = "#FF7A2E",
        light = {
            brightness = 0.4,
            exposure = 0.15,
            ambient = "#5A5048",
            air = "#4A3A30",
            decay = "#1A120E",
            density = 0.26,
            haze = 1.2,
        },
        music = "Dungeon",
        bossMusic = "DungeonBoss",
    }),
    place({
        theme = "Drowned",
        name = "The Drowned Halls",
        words = "The river came in, and they went on working",
        metal = "#1E6E68",
        isGlowing = false,
        glow = "#4FE3CF",
        light = {
            brightness = 0.35,
            exposure = 0.15,
            ambient = "#3C5654",
            air = "#1F3F3E",
            decay = "#0B1615",
            density = 0.32,
            haze = 1.6,
        },
        music = "DungeonDrowned",
        bossMusic = "DungeonDrownedBoss",
    }),
    place({
        theme = "Giants",
        name = "The Unfinished Giants",
        words = "Only one of them was ever finished",
        metal = "#39424F",
        isGlowing = false,
        glow = "#BFD8FF",
        light = {
            brightness = 0.4,
            exposure = 0.15,
            ambient = "#4C5668",
            air = "#2C3648",
            decay = "#10141C",
            density = 0.28,
            haze = 1.2,
        },
        music = "DungeonGiants",
        bossMusic = "DungeonGiantsBoss",
    }),
}

local DungeonPlaces = {}

DungeonPlaces.list = table.freeze(places)

function DungeonPlaces.of(floor: number): Place
    return places[(floor - 1) % #places + 1]
end

return table.freeze(DungeonPlaces)
