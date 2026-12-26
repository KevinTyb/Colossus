--!strict

--[[
    One-time player flags: tutorials finished and moments already seen.
    Saved per player, so a tutorial or camera hint never repeats after rejoining.
    A flag is either set (true) or absent.
]]

export type FlagId =
    -- The first-sight camera hint that frames the Guardian.
    "SeenFirstSight"
    -- The Grove crystal deposit tutorial (scan, find, read, mine).
    | "ScannerTutorialDone"
    -- The Groundskeeper's awakening cinematic.
    | "SeenGroundskeeperAwakening"
    -- Areas entered at least once (they move the objectives on after the awakening).
    | "VisitedQuarry"
    | "VisitedCaverns"
    | "VisitedRuins"
    -- The rubble in the Quarry shaft, cleared with a Tier II strike.
    | "ShaftCleared"
    -- The level-10 cutscene where the dark aura fuses into the Restorer's Blade.
    | "SeenBladeAwakening"
    -- The three hidden Ancient Alloy seams, each found with the scanner (M4).
    | "FoundAlloyCaverns"
    | "FoundAlloyRidge"
    | "FoundAlloyScaffold"
    -- The Sealed Archive (M4): its three power nodes, each fed an Energy Conduit,
    -- which open the inner study; and the Vault seal, broken by an Empowered Blade.
    | "ArchiveNodeWest"
    | "ArchiveNodeEast"
    | "ArchiveNodeNorth"
    | "VaultSealBroken"
    | "VisitedArchive"
    -- The Gate Lion, beaten in the Undercroft (M4): it stays down for this player, and
    -- the Warden's Vault door above the spiral stair will open for them.
    | "GateLionDefeated"
    -- How the Gate Lion's story ended for this player: beheaded by the one who chose to
    -- execute him, or spared and then destroyed by the Warden.
    | "GateLionExecuted"
    | "GateLionSpared"
    -- The Guardian woke for this player (set by the server when the Core goes in), so
    -- dialogue and the World Gate can follow on from it.
    | "GuardianAwakened"
    -- They have stood in the Warden's fight.
    | "WardenMet"
    -- They have beaten the Warden: he is gone for them, and the storm with him.
    | "WardenDefeated"
    -- They have taken his head from the field (it is a quest item too), to show to whoever
    -- might know it.
    | "WardenHeadTaken"
    -- They have been up the stairs of light, and played back each of the crystal's songs
    -- there. After the third the wall has opened, and Echo is found.
    | "SanctuaryVisited"
    | "SanctuarySong1"
    | "SanctuarySong2"
    | "SanctuarySong3"
    -- They have wound Echo up: it is awake, and follows them.
    | "EchoAwake"
    -- The card that says what Echo does for them has been shown.
    | "SeenEchoGifts"
    -- The old writing that only Echo can read (Config/Writings): each piece they have read,
    -- and the letter at the end of it.
    | "WritingCamp"
    | "WritingGrove"
    | "WritingQuarry"
    | "WritingCaverns"
    | "WritingRuins"
    | "WritingBasin"
    | "WritingTemple"
    | "WritingLetter"

export type Flags = { [FlagId]: boolean }

local ids: { FlagId } = {
    "SeenFirstSight",
    "ScannerTutorialDone",
    "SeenGroundskeeperAwakening",
    "VisitedQuarry",
    "VisitedCaverns",
    "VisitedRuins",
    "ShaftCleared",
    "SeenBladeAwakening",
    "FoundAlloyCaverns",
    "FoundAlloyRidge",
    "FoundAlloyScaffold",
    "ArchiveNodeWest",
    "ArchiveNodeEast",
    "ArchiveNodeNorth",
    "VaultSealBroken",
    "VisitedArchive",
    "GateLionDefeated",
    "GateLionExecuted",
    "GateLionSpared",
    "GuardianAwakened",
    "WardenMet",
    "WardenDefeated",
    "WardenHeadTaken",
    "SanctuaryVisited",
    "SanctuarySong1",
    "SanctuarySong2",
    "SanctuarySong3",
    "EchoAwake",
    "SeenEchoGifts",
    "WritingCamp",
    "WritingGrove",
    "WritingQuarry",
    "WritingCaverns",
    "WritingRuins",
    "WritingBasin",
    "WritingTemple",
    "WritingLetter",
}
table.freeze(ids)

local known: { [string]: boolean } = {}
for _, id in ids do
    known[id] = true
end
table.freeze(known)

-- Flags the client may set itself: only "I've seen this" flags, which change no rewards.
local clientSettable: { [string]: boolean } = {
    SeenFirstSight = true,
    SeenGroundskeeperAwakening = true,
    -- The server also checks the player is at the top level (PlayerDataService).
    SeenBladeAwakening = true,
    SeenEchoGifts = true,
}
table.freeze(clientSettable)

local PlayerFlags = {}

PlayerFlags.ids = ids

function PlayerFlags.isClientSettable(value: unknown): boolean
    return type(value) == "string" and clientSettable[value] == true
end

function PlayerFlags.isFlagId(value: unknown): boolean
    return type(value) == "string" and known[value] == true
end

-- Keeps only known flags that are set to true.
function PlayerFlags.sanitize(raw: unknown): Flags
    local clean: Flags = {}
    if type(raw) ~= "table" then
        return clean
    end
    for key, value in raw :: { [any]: any } do
        if PlayerFlags.isFlagId(key) and value == true then
            clean[key :: FlagId] = true
        end
    end
    return clean
end

return table.freeze(PlayerFlags)
