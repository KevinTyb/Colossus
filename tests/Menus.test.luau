--!strict

-- What the menus say: the lines for what you just gained, the Forge's words, and the Satchel.

local ForgeStatus = require("../src/shared/Ui/ForgeStatus")
local ItemNotes = require("../src/shared/Config/ItemNotes")
local Items = require("../src/shared/Config/Items")
local PickupFeed = require("../src/shared/Ui/PickupFeed")
local QuestItems = require("../src/shared/Config/QuestItems")
local Recipes = require("../src/shared/Config/Recipes")
local Satchel = require("../src/shared/Ui/Satchel")
local TestHelpers = require("./TestHelpers")

local test = TestHelpers.test
local assertEqual = TestHelpers.assertEqual

type Inventory = { [Items.ItemId]: number }

test("Loading in shows nothing, and gaining shows how much and how many", function()
    local feed = PickupFeed.new()
    assertEqual(PickupFeed.update(feed, { Iron = 300 } :: Inventory, 0), false, "the first state")
    assertEqual(#feed.lines, 0, "no lines")
    assertEqual(PickupFeed.update(feed, { Iron = 303 } :: Inventory, 1), true, "three more")
    assertEqual(feed.lines[1].gained, 3, "gained")
    assertEqual(feed.lines[1].total, 303, "total")
    assertEqual(PickupFeed.update(feed, { Iron = 303 } :: Inventory, 2), false, "nothing new")
end)

test("More of the same adds to its line and keeps it up", function()
    local feed = PickupFeed.new()
    PickupFeed.update(feed, {} :: Inventory, 0)
    PickupFeed.update(feed, { Iron = 3 } :: Inventory, 0)
    PickupFeed.update(feed, { Iron = 6 } :: Inventory, 3)
    assertEqual(#feed.lines, 1, "one line")
    assertEqual(feed.lines[1].gained, 6, "both together")
    assertEqual(PickupFeed.expire(feed, 4), false, "still up")
    assertEqual(PickupFeed.expire(feed, 3 + PickupFeed.HoldSeconds), true, "gone after the hold")
    assertEqual(#feed.lines, 0, "no lines")
end)

test("Spending never makes a line, but keeps a line's count right", function()
    local feed = PickupFeed.new()
    PickupFeed.update(feed, { Iron = 20, Copper = 5 } :: Inventory, 0)
    PickupFeed.update(feed, { Iron = 23, Copper = 5 } :: Inventory, 1)
    PickupFeed.update(feed, { Iron = 8, Copper = 1 } :: Inventory, 2)
    assertEqual(#feed.lines, 1, "only the iron")
    assertEqual(feed.lines[1].total, 8, "what is left")
    assertEqual(feed.lines[1].gained, 3, "what was gained")
end)

test("The oldest line makes room when many come at once", function()
    local feed = PickupFeed.new()
    PickupFeed.update(feed, {} :: Inventory, 0)
    PickupFeed.update(feed, { Iron = 1 } :: Inventory, 0)
    PickupFeed.update(
        feed,
        { Iron = 1, Copper = 1, MechanicalScrap = 1, EnergyCrystal = 1, CircuitFragment = 1 } :: Inventory,
        1
    )
    assertEqual(#feed.lines, PickupFeed.MaxLines, "no more than the most")
    assertEqual(feed.lines[1].id, "Copper", "the iron went first")
end)

test("The Forge says what is in the way", function()
    local actuator = Recipes.get("MechanicalActuator")
    local held: Inventory = { Iron = 10, Copper = 5, MechanicalScrap = 5 }
    assertEqual(ForgeStatus.of(actuator, held, 1, 500, 1).text, "Level 2", "too early")
    assertEqual(ForgeStatus.of(actuator, held, 2, 500, 1).kind, "Ready", "all there")
    local few: Inventory = { Iron = 8, Copper = 1, MechanicalScrap = 90 }
    assertEqual(ForgeStatus.of(actuator, few, 2, 500, 1).text, "6 short", "two iron and four copper")
    local full: Inventory = { Iron = 10, Copper = 5, MechanicalScrap = 5, MechanicalActuator = 500 }
    assertEqual(ForgeStatus.of(actuator, full, 2, 500, 1).kind, "Full", "no room")
    local blade = Recipes.get("EmpoweredBlade")
    local plenty: Inventory = { AncientAlloy = 4, AdvancedCircuit = 2, Copper = 20 }
    assertEqual(ForgeStatus.of(blade, plenty, 7, 500, 3).kind, "Owned", "already his")
    assertEqual(ForgeStatus.of(blade, plenty, 7, 500, 1).kind, "Locked", "no blade yet")
    assertEqual(ForgeStatus.of(blade, plenty, 7, 500, 2).kind, "Ready", "ready to reforge")
    local early = ForgeStatus.of(blade, plenty, 3, 500, 2)
    assertEqual(ForgeStatus.inTheWay(blade, early), "From level 7", "the button says from when")
    local bare = ForgeStatus.of(blade, plenty, 7, 500, 1)
    assertEqual(ForgeStatus.inTheWay(blade, bare), "Needs your blade", "or what else is missing")
end)

test("A recipe's needs come in item order, with what you hold", function()
    local needs = ForgeStatus.needs(Recipes.get("MechanicalActuator"), { Iron = 23 } :: Inventory)
    assertEqual(#needs, 3, "three things")
    assertEqual(needs[1].id, "Iron", "iron first")
    assertEqual(needs[1].have, 23, "all of it, not only what is needed")
    assertEqual(needs[2].have, 0, "none")
end)

test("The Satchel holds what you carry and nothing else", function()
    assertEqual(#Satchel.groups({}, {}), 0, "empty")
    local kept: { [QuestItems.QuestItemId]: boolean } = { WardensHead = true }
    local groups = Satchel.groups({ Iron = 23, Copper = 0, EnergyConduit = 2 } :: Inventory, kept)
    assertEqual(#groups, 3, "materials, parts and keepsakes")
    assertEqual(#groups[1].entries, 1, "no copper, no line")
    assertEqual(groups[1].entries[1].count, 23, "iron")
    assertEqual(groups[2].entries[1].name, "Energy Conduit", "a part")
    assertEqual(groups[3].entries[1].count, nil, "a keepsake has no number")
end)

test("Every material and every part has its lines and something it is good for", function()
    for _, id: Items.ItemId in Items.order do
        assertEqual(#ItemNotes.of(id) > 20, true, `{id} has a note`)
        assertEqual(#Satchel.usesOf(id) > 0, true, `{id} is good for something`)
    end
end)

test("Every quest item can lie in the Satchel", function()
    local listed: { [string]: boolean } = {}
    for _, id: QuestItems.QuestItemId in Satchel.keepsakes do
        listed[id] = true
    end
    for id: QuestItems.QuestItemId in QuestItems.definitions do
        assertEqual(listed[id], true, id)
    end
end)

TestHelpers.finish("Menus")
