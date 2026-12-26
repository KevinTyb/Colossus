--!strict

local Inventory = require("../src/shared/Inventory/Inventory")
local Journal = require("../src/shared/Discoveries/Journal")
local PlayerDataSchema = require("../src/shared/PlayerData/PlayerDataSchema")
local QuestItemSet = require("../src/shared/QuestItems/QuestItemSet")
local Restoration = require("../src/shared/Restoration/Restoration")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

test("The template is a fresh, empty player", function()
    local data = PlayerDataSchema.template()
    assertEqual(data.SchemaVersion, PlayerDataSchema.CurrentVersion, "version")
    assertEqual(next(data.Inventory), nil, "empty inventory")
    assertEqual(next(data.QuestItems), nil, "no quest items")
    assertEqual(next(data.Restoration), nil, "no restoration")
    assertEqual(data.GauntletTier, 1, "Basic Gauntlet")
    assertEqual(data.Xp, 0, "no XP")
    assertEqual(next(data.Flags), nil, "no flags")
    assertEqual(next(data.Discoveries), nil, "no discoveries")
end)

test("Each template call returns new tables", function()
    local a = PlayerDataSchema.template()
    local b = PlayerDataSchema.template()
    Inventory.add(a.Inventory, "Iron", 5, 100)
    assertEqual(Inventory.get(b.Inventory, "Iron"), 0, "Templates must not share tables")
end)

test("sanitize of garbage gives a fresh player", function()
    local garbage: { any } = { 5, "text", true }
    assertEqual(next(PlayerDataSchema.sanitize(nil).Inventory), nil, "inventory from nil")
    for _, raw in garbage do
        local data = PlayerDataSchema.sanitize(raw)
        assertEqual(next(data.Inventory), nil, `inventory from {tostring(raw)}`)
        assertEqual(data.GauntletTier, 1, `tier from {tostring(raw)}`)
    end
end)

test("sanitize keeps a good save", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 2,
        Xp = 37,
        Flags = { SeenFirstSight = true },
        Inventory = { Iron = 12 },
        QuestItems = { GroundskeeperCore = true },
        Restoration = { Groundskeeper = { restored = { Frame = true }, awakened = false } },
        GauntletTier = 2,
    })
    assertEqual(Inventory.get(data.Inventory, "Iron"), 12, "Iron")
    assert(QuestItemSet.has(data.QuestItems, "GroundskeeperCore"), "Core kept")
    assert(Restoration.isRestored(data.Restoration, "Groundskeeper", "Frame"), "Frame kept")
    assertEqual(data.GauntletTier, 2, "tier")
    assertEqual(data.Xp, 37, "XP")
    local flags = (data.Flags :: any) :: { [string]: boolean? }
    assertEqual(flags.SeenFirstSight, true, "flag")
    assertEqual(data.SchemaVersion, PlayerDataSchema.CurrentVersion, "version")
end)

test("sanitize repairs bad parts and keeps good ones", function()
    local data = PlayerDataSchema.sanitize({
        Inventory = { Iron = -3, Copper = 4 },
        QuestItems = "broken",
        GauntletTier = 99,
    })
    assertEqual(Inventory.get(data.Inventory, "Iron"), 0, "Negative Iron dropped")
    assertEqual(Inventory.get(data.Inventory, "Copper"), 4, "Copper kept")
    assertEqual(next(data.QuestItems), nil, "Broken quest items reset")
    assertEqual(data.GauntletTier, 3, "Tier capped at 3")
end)

test("sanitize drops unknown and false flags and bad XP", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 2,
        Xp = -40,
        Flags = { SeenFirstSight = false, MadeUp = true, ScannerTutorialDone = true },
    })
    assertEqual(data.Xp, 0, "negative XP reset")
    local flags = (data.Flags :: any) :: { [string]: boolean? }
    assertEqual(flags.SeenFirstSight, nil, "false flag dropped")
    assertEqual(flags.MadeUp, nil, "unknown flag dropped")
    assertEqual(flags.ScannerTutorialDone, true, "good flag kept")
end)

test("What the player wears is kept, and older saves have chosen nothing", function()
    assertEqual(PlayerDataSchema.sanitize({ SchemaVersion = 4 }).Wearing.title, nil, "older save")
    local kept = PlayerDataSchema.sanitize({ SchemaVersion = 5, Wearing = { title = "None" } })
    assertEqual(kept.Wearing.title :: any, "None", "their choice")
    assertEqual(PlayerDataSchema.template().Wearing.title, nil, "new player")
end)

test("A version 1 save gets XP for its restoration", function()
    -- ProfileStore's Reconcile fills Xp = 0 from the template, but leaves SchemaVersion at 1.
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 1,
        Xp = 0,
        Restoration = {
            Groundskeeper = {
                restored = { Frame = true, Actuator = true, EnergySystem = true, Core = true },
                awakened = true,
            },
        },
    })
    assertEqual(data.Xp, 4 * 15 + 50, "four repairs and the awakening")
    assertEqual(data.SchemaVersion, PlayerDataSchema.CurrentVersion, "upgraded")
end)

test("A version 1 save with partial progress gets partial XP", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 1,
        Restoration = { Groundskeeper = { restored = { Frame = true }, awakened = false } },
    })
    assertEqual(data.Xp, 15, "one repair")
end)

test("Back-fill only runs for old saves", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 2,
        Xp = 3,
        Restoration = { Groundskeeper = { restored = { Frame = true }, awakened = false } },
    })
    assertEqual(data.Xp, 3, "version 2 XP is trusted as saved")
end)

test("An awakened Groundskeeper means at least the Tier II gauntlet", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 2,
        GauntletTier = 1,
        Restoration = {
            Groundskeeper = {
                restored = { Frame = true, Actuator = true, EnergySystem = true, Core = true },
                awakened = true,
            },
        },
    })
    assertEqual(data.GauntletTier, 2, "raised to Tier II")
    local higher = PlayerDataSchema.sanitize({ SchemaVersion = 2, GauntletTier = 3 })
    assertEqual(higher.GauntletTier, 3, "never lowered")
end)

test("Without an awakening the tier is left as saved", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 2,
        GauntletTier = 1,
        Restoration = { Groundskeeper = { restored = { Frame = true }, awakened = false } },
    })
    assertEqual(data.GauntletTier, 1, "still Tier I")
end)

test("A version 2 save loads into the current version with nothing discovered", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 2,
        Xp = 420,
        Flags = { SeenFirstSight = true, ScannerTutorialDone = true },
        Inventory = { Iron = 7, EnergyCrystal = 3 },
        Restoration = { Groundskeeper = { restored = { Frame = true }, awakened = true } },
        GauntletTier = 2,
    })
    assertEqual(data.SchemaVersion, PlayerDataSchema.CurrentVersion, "upgraded")
    assertEqual(data.Xp, 420, "XP kept")
    assertEqual(Inventory.get(data.Inventory, "EnergyCrystal"), 3, "inventory kept")
    assertEqual(data.GauntletTier, 2, "tier kept")
    local flags = (data.Flags :: any) :: { [string]: boolean? }
    assertEqual(flags.ScannerTutorialDone, true, "flags kept")
    assertEqual(flags.ShaftCleared, nil, "shaft still blocked")
    assertEqual(Journal.count(data.Discoveries), 0, "no discoveries yet")
end)

test("A version 3 save keeps its discoveries and the shaft, and drops unknown ones", function()
    local data = PlayerDataSchema.sanitize({
        SchemaVersion = 3,
        Flags = { ShaftCleared = true, VisitedQuarry = true, Bogus = true },
        Discoveries = { RestorersJournal = true, LuminousHeart = true, MadeUp = true, MiningInsignia = false },
    })
    local flags = (data.Flags :: any) :: { [string]: boolean? }
    assertEqual(flags.ShaftCleared, true, "shaft cleared kept")
    assertEqual(flags.VisitedQuarry, true, "visit kept")
    assertEqual(flags.Bogus, nil, "unknown flag dropped")
    assertEqual(Journal.count(data.Discoveries), 2, "two real discoveries")
    assert(Journal.has(data.Discoveries, "LuminousHeart"), "Luminous Heart kept")
    assert(not Journal.has(data.Discoveries, "MiningInsignia"), "false entries dropped")
end)

test("A version 3 save starts with no questions asked; version 4 keeps them", function()
    local old = PlayerDataSchema.sanitize({ SchemaVersion = 3 })
    assertEqual(next(old.Asked), nil, "none asked")
    local saved = PlayerDataSchema.sanitize({
        SchemaVersion = 4,
        Asked = { ["Tinker/Relic"] = true, ["Tinker/Fake"] = true },
    })
    assertEqual(saved.Asked["Tinker/Relic"], true, "real question kept")
    assert(saved.Asked["Tinker/Fake"] == nil, "unknown dropped")
end)

TestHelpers.finish("PlayerDataSchema")
