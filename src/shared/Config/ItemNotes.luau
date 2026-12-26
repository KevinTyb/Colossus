--!strict

--[[
    One or two lines about each material, for the Satchel page of the Journal: what it is
    and where to look for it. Quest items have their own lines (QuestItems).
]]

local Items = require("./Items")

local notes: { [Items.ItemId]: string } = {
    Iron = "It runs in rusty veins through the Grove and the Quarry. Most of a giant is iron.",
    Copper = "Green where the rain gets at it, warm where it breaks. Veins of it lie in the Grove, the Quarry and the Caverns.",
    MechanicalScrap = "Teeth, bolts and bent plate from machines nobody remembers. Look in the scrap piles, or take it from Scavengers.",
    EnergyCrystal = "The old light, grown hard. A few hide in the Grove until you scan for them. The Caverns are full of them.",
    CircuitFragment = "Broken off a Sentinel's thoughts. Search the wreckage in the Ruins, or the Sentinels that still walk there.",
    AncientAlloy = "The Restorers' own metal, and nothing has ever scratched it. Pour it at the Forge, or scan for the three seams still hidden in the valley.",
    ReinforcedFrame = "Bones for something large. The Forge makes them from iron and scrap.",
    MechanicalActuator = "Muscle, in brass and iron. It pushes, and it never tires.",
    ConductiveWiring = "Copper drawn thin. The old light runs along it like water along a leaf.",
    EnergyConduit = "A crystal in a copper sleeve. It wakes whatever it is set into.",
    AdvancedCircuit = "Three broken thoughts, mended into one. The Guardian needs these to see.",
}
table.freeze(notes)

local ItemNotes = {}

function ItemNotes.of(id: Items.ItemId): string
    return notes[id]
end

return table.freeze(ItemNotes)
