--!strict

--[[
    The colours a sword's light can have. The Salvager sells them, five each week
    (Expeditions/WeeklyGoods), and one goes on whichever sword you wear (Config/SwordLooks): its
    aura, its seams and gems, and the second strand once the blade has awakened. It changes
    nothing about the fight.

    `aura`, `glow` and `second` are hex, as in SwordLooks. Pure: tested in Lune.
]]

export type ColourId =
    "Moss"
    | "Rust"
    | "River"
    | "Honey"
    | "Dusk"
    | "Blossom"
    | "Frost"
    | "Ember"
    | "Bone"
    | "Verdigris"
    | "Storm"
    | "Nightshade"
    | "Sunrise"
    | "Aurora"
    | "Eclipse"
-- What they have chosen: a colour, or "Own" for the sword's own.
export type Choice = ColourId | "Own"

export type Colour = {
    id: ColourId,
    name: string,
    line: string,
    aura: string,
    glow: string,
    second: string,
}

local function define(id: ColourId, name: string, line: string, aura: string, glow: string, second: string): Colour
    return table.freeze({ id = id, name = name, line = line, aura = aura, glow = glow, second = second })
end

local all: { Colour } = {
    define("Moss", "Moss", "What grows over a thing that nobody came back for.", "#74C044", "#C2F59A", "#2F5A1E"),
    define("Rust", "Rust", "The river gives everything back in this colour.", "#C2562F", "#FFA878", "#4A1C10"),
    define("River", "Deep river", "He says it is the colour just above the bottom.", "#3F8FE8", "#B4DCFF", "#17407A"),
    define(
        "Honey",
        "Lamp oil",
        "The Camp by night, seen from the far side of the valley.",
        "#FFB02E",
        "#FFE6A8",
        "#8A4A0C"
    ),
    define("Dusk", "Last hour", "The sky on the evening before the Stilling.", "#8F63FF", "#DACBFF", "#3A1D86"),
    define(
        "Blossom",
        "Blossom",
        "Something flowered up there, long after everybody had gone.",
        "#FF6FA8",
        "#FFD6E6",
        "#9A2C62"
    ),
    define("Frost", "First frost", "So cold that it looks as if it stood still.", "#A9E8FF", "#F4FDFF", "#3E86B0"),
    define("Ember", "Open furnace", "Don't look into it for long, he says.", "#FF5A14", "#FFD08A", "#7A1606"),
    define("Bone", "Old stone", "Pale and patient, like the faces on the temple.", "#E6D3A8", "#FFF8E4", "#8C754A"),
    define(
        "Verdigris",
        "Verdigris",
        "Copper that has been left out in the rain for an age.",
        "#2FC4A0",
        "#B8F8E6",
        "#A8642C"
    ),
    define(
        "Storm",
        "Before the storm",
        "The hair on your arms stands up when you draw it.",
        "#5C7CFF",
        "#EEF2FF",
        "#F2DC5A"
    ),
    define("Nightshade", "Nightshade", "Pretty, and not to be put in your mouth.", "#C434DC", "#F7B8FF", "#4C0F62"),
    define(
        "Sunrise",
        "Sunrise",
        "Two colours that are only ever seen together for a minute.",
        "#FF9430",
        "#FFECC0",
        "#FF4F98"
    ),
    define("Aurora", "Northern light", "He won't say how he got it into the jar.", "#38F08E", "#D4FFE8", "#7B62FF"),
    define("Eclipse", "Eclipse", "A dark that shines at the edges.", "#33224E", "#EFE2FF", "#E9DBFF"),
}
table.freeze(all)

local byId: { [string]: Colour } = {}
for _, colour in all do
    byId[colour.id] = colour
end
table.freeze(byId)

local BladeColours = {}

BladeColours.all = all

function BladeColours.isColourId(value: unknown): boolean
    return type(value) == "string" and byId[value] ~= nil
end

function BladeColours.isChoice(value: unknown): boolean
    return value == "Own" or BladeColours.isColourId(value)
end

function BladeColours.get(id: ColourId): Colour
    return byId[id]
end

return table.freeze(BladeColours)
