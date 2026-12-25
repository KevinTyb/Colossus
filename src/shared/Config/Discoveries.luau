--!strict

--[[
    The ten hidden discoveries of Verdant Valley (GDD v2, "Hidden discoveries").

    A discovery in the world is a part tagged "Discovery" with a "DiscoveryId"
    attribute. Examining it the first time gives XP, a notice and a Journal entry.
    Finding all ten gives extra XP and a title (the collection's appearance reward
    comes with the cosmetics in M7). The Archive and Vault discoveries are defined
    now and placed in M4, when those rooms are built.
]]

export type DiscoveryId =
    "RestorersJournal"
    | "MiningInsignia"
    | "FossilisedFragment"
    | "LuminousHeart"
    | "OriginalDirective"
    | "AbandonedCamp"
    | "BrokenObservatory"
    | "ArchiveMemoryCrystal"
    | "CivilisationMural"
    | "FirstRestorersEmblem"

export type DiscoveryDefinition = {
    id: DiscoveryId,
    displayName: string,
    -- Where it is, shown in the Journal before and after it's found.
    location: string,
    -- A nudge shown in the Journal while it's still missing.
    hint: string,
    -- The Journal entry once found.
    entry: string,
    xp: number,
    -- False until the place it sits in is built (the Archive and Vault, M4).
    placed: boolean,
}

local function define(definition: DiscoveryDefinition): DiscoveryDefinition
    return table.freeze(definition)
end

local definitions: { [DiscoveryId]: DiscoveryDefinition } = {
    RestorersJournal = define({
        id = "RestorersJournal",
        displayName = "Restorer's Journal",
        location = "Forgotten Grove",
        hint = "Someone sat among the Grove's fallen trees to write.",
        entry = 'A restorer\'s field notes, swollen with damp. The last page reads: "The small ones wake first. Start with the Groundskeeper and the valley will follow."',
        xp = 30,
        placed = true,
    }),
    MiningInsignia = define({
        id = "MiningInsignia",
        displayName = "Ancient Mining Insignia",
        location = "Ironwood Quarry",
        hint = "The quarry's old workers left their mark near their tools.",
        entry = "A brass badge stamped with a three-tooth bezel, the same shape as every Colossus core. The miners here worked for the machines, not the other way round.",
        xp = 40,
        placed = true,
    }),
    FossilisedFragment = define({
        id = "FossilisedFragment",
        displayName = "Fossilised Machine Fragment",
        location = "Quarry cliffside",
        hint = "Something mechanical is set into the Quarry's east cliff.",
        entry = "A gear turned to stone, grown through with rock. It must have lain in the cliff for thousands of years. The machines are far older than anyone thought.",
        xp = 40,
        placed = true,
    }),
    LuminousHeart = define({
        id = "LuminousHeart",
        displayName = "The Luminous Heart",
        location = "Luminous Caverns, a hidden chamber",
        hint = "Not every way out of the great cave is in plain sight.",
        entry = "A crystal the size of a person, pulsing slowly like a heartbeat. Every crystal in the Caverns glows in time with it.",
        xp = 60,
        placed = true,
    }),
    OriginalDirective = define({
        id = "OriginalDirective",
        displayName = "Guardian's Original Directive",
        location = "Sentinel Ruins",
        hint = "The Sentinels still guard something in the middle of their ruins.",
        entry = 'A cracked tablet: "Guardian. Hold the valley. Wake when the Restorers return." The Sentinels were built to keep watch until then.',
        xp = 50,
        placed = true,
    }),
    AbandonedCamp = define({
        id = "AbandonedCamp",
        displayName = "Abandoned Restorer Camp",
        location = "Forest shortcut",
        hint = "Between the Grove and the Basin, someone camped and never came back.",
        entry = "A cold fire, a torn tent and a gauntlet with no core. Whoever camped here left in a hurry, heading for the Guardian.",
        xp = 40,
        placed = true,
    }),
    BrokenObservatory = define({
        id = "BrokenObservatory",
        displayName = "The Broken Observatory",
        location = "Northern ridge",
        hint = "High on the valley's northern ridge, something once watched the sky.",
        entry = 'A toppled telescope aimed north, past the World Gate. Scratched beside it: "More of them, under the sand."',
        xp = 50,
        placed = true,
    }),
    ArchiveMemoryCrystal = define({
        id = "ArchiveMemoryCrystal",
        displayName = "Archive Memory Crystal",
        location = "Sealed Archive",
        hint = "Kept where the Restorers kept their most precious plans.",
        entry = 'A crystal that hums with stored voices. Most are too faded to hear. One says, close and tired: "If the light is ever taken again, wake the Guardian first. It remembers the way."',
        xp = 60,
        placed = true,
    }),
    CivilisationMural = define({
        id = "CivilisationMural",
        displayName = "Forgotten Civilisation Mural",
        location = "Warden's Vault",
        hint = "On the wall before the Vault, at the top of the temple.",
        entry = "A mural of a city of giants, every Colossus awake at once. Above them all, a great hand, open, full of light.",
        xp = 60,
        placed = true,
    }),
    FirstRestorersEmblem = define({
        id = "FirstRestorersEmblem",
        displayName = "The First Restorer's Emblem",
        location = "Guardian's Basin",
        hint = "Something glints in the water at the Guardian's feet.",
        entry = "A worn emblem of the first Restorer, left where the Guardian would always see it.",
        xp = 50,
        placed = true,
    }),
}
table.freeze(definitions)

-- Journal order: roughly the order a player meets them.
local order: { DiscoveryId } = {
    "RestorersJournal",
    "MiningInsignia",
    "FossilisedFragment",
    "LuminousHeart",
    "OriginalDirective",
    "AbandonedCamp",
    "BrokenObservatory",
    "FirstRestorersEmblem",
    "ArchiveMemoryCrystal",
    "CivilisationMural",
}
table.freeze(order)

local Discoveries = {}

Discoveries.definitions = definitions
Discoveries.order = order
-- Extra XP and a title for finding all ten.
Discoveries.CollectionXp = 300
Discoveries.CollectionTitle = "Keeper of Memories"
-- How close the player must stand to examine one.
Discoveries.ExamineDistance = 10

function Discoveries.isDiscoveryId(value: unknown): boolean
    return type(value) == "string" and definitions[value :: DiscoveryId] ~= nil
end

function Discoveries.get(id: DiscoveryId): DiscoveryDefinition
    local definition = definitions[id]
    if definition == nil then
        error(`Unknown discovery: {id}`, 2)
    end
    return definition
end

return table.freeze(Discoveries)
