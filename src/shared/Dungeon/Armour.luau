--!strict

--[[
    Armour from the dungeon: every boss you beat rolls once for one piece (docs 20-Dungeon.md).
    Kevin fixed the chances on 27 Dec 2026. It changes how you look and nothing else, it is never
    sold for Robux, and the game shows its chances.
    Pure: tested in Lune. The server rolls.

    Each boss has a set of its own in five rarities, each a better version of the one before.
    Restorer is one more set, which no boss made.
]]

local Dungeon = require("./Dungeon")
local Inventory = require("../Inventory/Inventory")

export type SlotId = "Helmet" | "Chest" | "Arms" | "Legs"
export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Restorer"
-- Whose set it is: a boss's, or the Restorers' own.
export type SetId = Dungeon.BossId | "Restorer"

export type Rarity = {
    id: RarityId,
    colorHex: string,
    -- What a piece you have already breaks up into.
    double: Inventory.Cost,
}
export type Piece = { set: SetId, slot: SlotId, rarity: RarityId }

-- A player's armour, as saved. Pieces are written as their key ("ScrapKing.Helmet.Rare").
export type State = {
    owned: { [string]: boolean },
    worn: { [SlotId]: string },
    -- Bosses beaten since the last Legendary piece.
    dry: number,
}

-- What a boss leaves behind: a piece, new or not, or only resources.
export type Drop = { piece: Piece?, isNew: boolean, resources: Inventory.Cost? }

local Armour = {}

local slots: { SlotId } = { "Helmet", "Chest", "Arms", "Legs" }
Armour.slots = table.freeze(slots)

local rarities: { Rarity } = {
    { id = "Common", colorHex = "#B9B2A3", double = { Iron = 40, MechanicalScrap = 25 } },
    { id = "Uncommon", colorHex = "#86C46F", double = { Iron = 80, Copper = 50 } },
    { id = "Rare", colorHex = "#62A8EC", double = { Copper = 120, EnergyCrystal = 25 } },
    { id = "Epic", colorHex = "#B685F0", double = { EnergyCrystal = 70, AncientAlloy = 3 } },
    { id = "Legendary", colorHex = "#F2AE49", double = { EnergyCrystal = 150, AncientAlloy = 10 } },
    { id = "Restorer", colorHex = "#7CF5DC", double = { EnergyCrystal = 300, AncientAlloy = 25 } },
}
for _, rarity in rarities do
    table.freeze(rarity.double)
    table.freeze(rarity)
end
-- From the most common to the rarest.
Armour.rarities = table.freeze(rarities)

-- In a hundred, on the first floor, the second, and the third and all deeper ones, in the order
-- of the rarities. What is missing to a hundred leaves only resources.
local CHANCES: { { number } } = {
    { 40, 20, 9, 2, 1, 0 },
    { 35, 27, 16, 5, 1.5, 0.1 },
    { 28, 30, 24, 10, 2, 0.2 },
}
-- After so many bosses without a Legendary piece (forty runs of three) the next one leaves one.
Armour.CertainAfter = 120
-- What a boss leaves when it leaves no piece, times the floor.
local ONLY: Inventory.Cost = table.freeze({ Iron = 60, Copper = 40, MechanicalScrap = 40 })
local MOST_FLOORS = 5

local byId: { [string]: Rarity } = {}
for _, rarity in rarities do
    byId[rarity.id] = rarity
end

function Armour.rarity(id: RarityId): Rarity
    return byId[id]
end

function Armour.isRarity(id: unknown): boolean
    return type(id) == "string" and byId[id] ~= nil
end

-- The chance (in a hundred) of each rarity on this floor.
function Armour.chances(floor: number): { number }
    return CHANCES[math.clamp(floor, 1, #CHANCES)]
end

function Armour.key(piece: Piece): string
    return `{piece.set}.{piece.slot}.{piece.rarity}`
end

local function isSet(id: string): boolean
    if id == "Restorer" then
        return true
    end
    for _, boss in Dungeon.bosses do
        if boss.id == id then
            return true
        end
    end
    return false
end

-- The piece a key stands for, or nil if there is none like it.
function Armour.piece(key: unknown): Piece?
    if type(key) ~= "string" then
        return nil
    end
    local parts = string.split(key, ".")
    local set, slot, rarity = parts[1], parts[2], parts[3]
    if #parts ~= 3 or not isSet(set) or byId[rarity] == nil or table.find(slots, slot :: any) == nil then
        return nil
    end
    -- The Restorers' set has one rarity, and it is only theirs.
    if (set == "Restorer") ~= (rarity == "Restorer") then
        return nil
    end
    return { set = set :: any, slot = slot :: any, rarity = rarity :: any }
end

local function rarityFor(floor: number, dry: number, roll: number): RarityId?
    local chances = Armour.chances(floor)
    -- From the rarest down, so that a very small roll is a very rare piece.
    local at, reached = roll * 100, 0
    for i = #rarities, 1, -1 do
        reached += chances[i]
        if at < reached then
            local id: RarityId = rarities[i].id
            if id == "Restorer" or dry < Armour.CertainAfter then
                return id
            end
            break
        end
    end
    if dry >= Armour.CertainAfter then
        return "Legendary"
    end
    return nil
end

--[[
    Gives them this piece. If they have it already it breaks up into resources by itself.
]]
function Armour.give(state: State, piece: Piece): Drop
    local key = Armour.key(piece)
    if state.owned[key] then
        return { piece = piece, isNew = false, resources = Armour.rarity(piece.rarity).double }
    end
    state.owned[key] = true
    return { piece = piece, isNew = true, resources = nil }
end

-- A piece of this rarity, as this boss leaves it: whose it is, and where it is worn.
function Armour.pieceOf(boss: Dungeon.BossId, id: RarityId, roll: number): Piece
    local slot: SlotId = slots[math.min(math.floor(roll * #slots) + 1, #slots)]
    return { set = if id == "Restorer" then "Restorer" else boss, slot = slot, rarity = id }
end

--[[
    What this boss leaves for this player, and writes it into their armour. `roll` gives numbers
    in [0, 1).
]]
function Armour.drop(state: State, boss: Dungeon.BossId, floor: number, roll: () -> number): Drop
    local id: RarityId? = rarityFor(floor, state.dry, roll())
    state.dry = if id == "Legendary" then 0 else state.dry + 1
    if id == nil then
        local much = math.min(floor, MOST_FLOORS)
        local resources: Inventory.Cost = {}
        for item: any, amount in ONLY do
            resources[item] = amount * much
        end
        return { piece = nil, isNew = false, resources = resources }
    end
    return Armour.give(state, Armour.pieceOf(boss, id, roll()))
end

-- Puts a piece on. False if they don't have it.
function Armour.wear(state: State, key: string): boolean
    local piece = Armour.piece(key)
    if piece == nil or not state.owned[key] then
        return false
    end
    state.worn[piece.slot] = key
    return true
end

function Armour.takeOff(state: State, slot: SlotId)
    state.worn[slot] = nil
end

function Armour.isSlot(id: unknown): boolean
    return type(id) == "string" and table.find(slots, id :: any) ~= nil
end

-- Every piece there is, slot by slot, set by set, from the most common to the rarest.
function Armour.all(): { Piece }
    local list: { Piece } = {}
    for _, slot: SlotId in slots do
        for _, boss in Dungeon.bosses do
            for _, rarity in rarities do
                if rarity.id ~= "Restorer" then
                    table.insert(list, { set = boss.id, slot = slot, rarity = rarity.id })
                end
            end
        end
        table.insert(list, { set = "Restorer", slot = slot, rarity = "Restorer" })
    end
    return list
end

-- A copy to send to the player's own screen.
function Armour.snapshot(state: State): State
    return { owned = table.clone(state.owned), worn = table.clone(state.worn), dry = state.dry }
end

function Armour.new(): State
    return { owned = {}, worn = {}, dry = 0 }
end

-- What a save holds, cleaned.
function Armour.sanitize(raw: unknown): State
    local state = Armour.new()
    if type(raw) ~= "table" then
        return state
    end
    local source = raw :: { [string]: any }
    if type(source.owned) == "table" then
        for key, has in source.owned do
            if has == true and Armour.piece(key) ~= nil then
                state.owned[key] = true
            end
        end
    end
    if type(source.worn) == "table" then
        for _, slot in slots do
            local key = source.worn[slot]
            local piece = Armour.piece(key)
            if piece ~= nil and piece.slot == slot then
                Armour.wear(state, key)
            end
        end
    end
    local dry = source.dry
    if type(dry) == "number" and dry == dry and dry >= 0 and dry < 1e6 then
        state.dry = math.floor(dry)
    end
    return state
end

return table.freeze(Armour)
