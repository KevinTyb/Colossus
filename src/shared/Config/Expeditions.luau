--!strict

--[[
    The jobs on the expedition board (GDD v2, "Expeditions"): three kinds of job, and for each
    kind the pool its job of the day is taken from. The board's rules are in
    Expeditions/ExpeditionBoard. Pure: tested in Lune.

    Everything a job needs is already in the valley: its places, its machines, its materials.
    The places of the lost pieces and of the old pylons are here too, so that the server can
    check that a player is really there.
]]

local Areas = require("../World/Areas")
local Enemies = require("./Enemies")
local Items = require("./Items")

export type TemplateId = "Salvage" | "Purge" | "Restore"

export type Template = {
    id: TemplateId,
    title: string,
    -- What there is to do, with how many: "Find 3 lost pieces".
    task: (amount: number) -> string,
    -- What the short line on the screen says is counted.
    counted: string,
}

export type Pay = { xp: number, tokens: number, items: { [Items.ItemId]: number } }

export type Job = {
    -- Saved with a player's job, so it must never change once players have it.
    id: string,
    template: TemplateId,
    area: Areas.AreaId,
    amount: number,
    brief: string,
    -- The level it is meant for.
    level: number,
    pay: Pay,
    -- Purge: which machines.
    enemy: Enemies.EnemyTypeId?,
    -- Restore: what each pylon takes.
    cost: { [Items.ItemId]: number }?,
}

-- A place, as an offset from the middle of its area (studs), and how high its ground is.
export type Spot = { x: number, z: number }
export type SpotSet = { x: number, y: number, z: number, spots: { Spot } }

local templates: { [TemplateId]: Template } = {
    Salvage = table.freeze({
        id = "Salvage" :: TemplateId,
        title = "Salvage Run",
        task = function(amount: number): string
            return `Find {amount} lost pieces`
        end,
        counted = "Lost pieces",
    }),
    Purge = table.freeze({
        id = "Purge" :: TemplateId,
        title = "Purge the Corruption",
        task = function(amount: number): string
            return `Bring down {amount} machines`
        end,
        counted = "Machines",
    }),
    Restore = table.freeze({
        id = "Restore" :: TemplateId,
        title = "Restore the Network",
        task = function(amount: number): string
            return `Mend {amount} pylons`
        end,
        counted = "Pylons",
    }),
}
table.freeze(templates)

-- The order they hang on the board.
local order: { TemplateId } = { "Salvage", "Purge", "Restore" }
table.freeze(order)

local function job(definition: Job): Job
    table.freeze(definition.pay.items)
    table.freeze(definition.pay)
    if definition.cost ~= nil then
        table.freeze(definition.cost)
    end
    return table.freeze(definition)
end

local pools: { [TemplateId]: { Job } } = {
    Salvage = {
        job({
            id = "SalvageGrove",
            template = "Salvage",
            area = "Grove",
            amount = 3,
            brief = "Rain has been at the old garden again, and things are coming up that nobody planted. Bring them in before the roots take them back.",
            level = 3,
            pay = { xp = 60, tokens = 1, items = { Iron = 12, MechanicalScrap = 8 } },
        }),
        job({
            id = "SalvageCaverns",
            template = "Salvage",
            area = "Caverns",
            amount = 3,
            brief = "The water down there carries small things in and never carries them out. Look by the crystals. They like the light.",
            level = 4,
            pay = { xp = 90, tokens = 2, items = { EnergyCrystal = 8, Copper = 10 } },
        }),
        job({
            id = "SalvageQuarry",
            template = "Salvage",
            area = "Quarry",
            amount = 4,
            brief = "A cart went over here, long ago, and the miners picked up only what they could see in the dark. The rest is still lying about.",
            level = 3,
            pay = { xp = 70, tokens = 1, items = { Copper = 12, MechanicalScrap = 8 } },
        }),
        job({
            id = "SalvageRuins",
            template = "Salvage",
            area = "Ruins",
            amount = 3,
            brief = "The Sentinels guard the walls and step over everything else. Pick up what lies between their feet.",
            level = 5,
            pay = { xp = 120, tokens = 2, items = { CircuitFragment = 3, MechanicalScrap = 12 } },
        }),
        job({
            id = "SalvageGroveDeep",
            template = "Salvage",
            area = "Grove",
            amount = 5,
            brief = "The Groundskeeper has been turning the beds. It heard metal under the spade five times, and stopped each time, to be careful.",
            level = 4,
            pay = { xp = 90, tokens = 2, items = { Iron = 18, MechanicalScrap = 12 } },
        }),
    },
    Purge = {
        job({
            id = "PurgeQuarry",
            template = "Purge",
            area = "Quarry",
            enemy = "Scavenger",
            amount = 5,
            brief = "Scavengers are pulling the old rails up for scrap, and what they can't carry they break. Thin them out.",
            level = 3,
            pay = { xp = 70, tokens = 1, items = { Iron = 12, MechanicalScrap = 10 } },
        }),
        job({
            id = "PurgeRuins",
            template = "Purge",
            area = "Ruins",
            enemy = "Sentinel",
            amount = 3,
            brief = "They were told to let nobody in, and nobody ever told them to stop. Let them rest.",
            level = 5,
            pay = { xp = 130, tokens = 2, items = { CircuitFragment = 3, Copper = 10 } },
        }),
        job({
            id = "PurgeCaverns",
            template = "Purge",
            area = "Caverns",
            enemy = "Scavenger",
            amount = 5,
            brief = "Something down there is teaching the Scavengers to eat crystal. It doesn't agree with them, or with anybody they meet.",
            level = 4,
            pay = { xp = 90, tokens = 2, items = { EnergyCrystal = 8, MechanicalScrap = 8 } },
        }),
        job({
            id = "PurgeQuarryNest",
            template = "Purge",
            area = "Quarry",
            enemy = "Scavenger",
            amount = 10,
            brief = "There is a nest. There is always a nest. Ten of them should be enough to make the rest think.",
            level = 5,
            pay = { xp = 130, tokens = 2, items = { Iron = 18, Copper = 12 } },
        }),
        job({
            id = "PurgeRuinsWatch",
            template = "Purge",
            area = "Ruins",
            enemy = "Sentinel",
            amount = 5,
            brief = "The night watch has started to walk further out than it was ever told to. Meet it before it meets the road.",
            level = 6,
            pay = { xp = 200, tokens = 3, items = { CircuitFragment = 5, EnergyCrystal = 6 } },
        }),
    },
    Restore = {
        job({
            id = "RestoreGrove",
            template = "Restore",
            area = "Grove",
            amount = 3,
            brief = "The old line used to run through the garden, and the lamps here were never dark. A little metal would put that right.",
            level = 3,
            cost = { Iron = 8, Copper = 8 },
            pay = { xp = 90, tokens = 2, items = { EnergyCrystal = 6 } },
        }),
        job({
            id = "RestoreBasin",
            template = "Restore",
            area = "Basin",
            amount = 3,
            brief = "He stood in the light of four pylons once. Mend the line round the water, so that he need not stand in the dark.",
            level = 4,
            cost = { ConductiveWiring = 1, Iron = 6 },
            pay = { xp = 120, tokens = 2, items = { EnergyCrystal = 8, MechanicalScrap = 10 } },
        }),
        job({
            id = "RestoreQuarry",
            template = "Restore",
            area = "Quarry",
            amount = 3,
            brief = "The winches stopped when the line did. Nobody wants the winches back. Only the light over them.",
            level = 4,
            cost = { ConductiveWiring = 1, MechanicalScrap = 6 },
            pay = { xp = 120, tokens = 2, items = { EnergyCrystal = 6, Copper = 12 } },
        }),
        job({
            id = "RestoreRuins",
            template = "Restore",
            area = "Ruins",
            amount = 3,
            brief = "The line ends here, outside the walls. Whoever built it did not want the Sentinels to have it. Mend it from the outside.",
            level = 5,
            cost = { EnergyConduit = 1 },
            pay = { xp = 170, tokens = 3, items = { CircuitFragment = 4, EnergyCrystal = 6 } },
        }),
    },
}
for _, pool in pools do
    table.freeze(pool)
end
table.freeze(pools)

local byId: { [string]: Job } = {}
for _, id: TemplateId in order do
    for _, entry in pools[id] do
        byId[entry.id] = entry
    end
end
table.freeze(byId)

local function around(area: Areas.AreaId, y: number, spots: { Spot }): SpotSet
    local middle = Areas.get(area)
    for _, spot in spots do
        table.freeze(spot)
    end
    return table.freeze({ x = middle.x, y = y, z = middle.z, spots = table.freeze(spots) })
end

-- The Caverns are measured from the middle of the Quarry over them (server World/Caverns).
local CAVERN_FLOOR = -36
local quarry = Areas.get("Quarry")

--[[
    Where lost pieces can lie. A day's job uses some of its area's; the client moves a piece a
    little if something stands on the spot.
]]
local pieces: { [Areas.AreaId]: SpotSet } = {
    Grove = around("Grove", 0, {
        { x = -78, z = -42 },
        { x = 28, z = -78 },
        { x = 78, z = -32 },
        { x = 34, z = 82 },
        { x = -36, z = 84 },
        { x = -88, z = 14 },
        { x = 12, z = 22 },
    }),
    Quarry = around("Quarry", 0, {
        { x = -70, z = 24 },
        { x = 0, z = -42 },
        { x = 54, z = 28 },
        { x = 12, z = -76 },
        { x = -24, z = 40 },
        { x = 40, z = 78 },
        { x = -42, z = -36 },
    }),
    Caverns = table.freeze({
        x = quarry.x,
        y = CAVERN_FLOOR,
        z = quarry.z,
        spots = table.freeze({
            table.freeze({ x = 146, z = 12 }),
            table.freeze({ x = 168, z = -48 }),
            table.freeze({ x = 194, z = -30 }),
            table.freeze({ x = 236, z = -22 }),
            table.freeze({ x = 214, z = 30 }),
            table.freeze({ x = 170, z = 40 }),
        }),
    }),
    Ruins = around("Ruins", 0, {
        { x = -44, z = -34 },
        { x = 22, z = -40 },
        { x = -42, z = 34 },
        { x = 46, z = 38 },
        { x = 52, z = -22 },
        { x = -14, z = 0 },
    }),
}
table.freeze(pieces)

-- Where the old network's pylons stand (server World/NetworkPylons builds them there), in the
-- order the line runs.
local pylons: { [Areas.AreaId]: SpotSet } = {
    Grove = around("Grove", 0, { { x = -72, z = 62 }, { x = 8, z = 96 }, { x = 92, z = 22 } }),
    Basin = around("Basin", 0, { { x = -78, z = -24 }, { x = -64, z = 56 }, { x = 80, z = 24 } }),
    Quarry = around("Quarry", 0, { { x = -34, z = 60 }, { x = 28, z = 64 }, { x = 52, z = -8 } }),
    Ruins = around("Ruins", 0, { { x = -84, z = 26 }, { x = -34, z = 76 }, { x = 36, z = 78 } }),
}
table.freeze(pylons)

local Expeditions = {}

Expeditions.order = order
Expeditions.pools = pools
Expeditions.pieces = pieces
Expeditions.pylons = pylons
-- How near a player must be to a piece or a pylon, and to the board (studs).
Expeditions.PieceReach = 10
Expeditions.PylonReach = 12
Expeditions.BoardReach = 12

function Expeditions.isTemplateId(value: unknown): boolean
    return type(value) == "string" and templates[value :: TemplateId] ~= nil
end

function Expeditions.template(id: TemplateId): Template
    return templates[id]
end

-- The job with this id, or nil if there is none (any more).
function Expeditions.find(id: unknown): Job?
    return if type(id) == "string" then byId[id] else nil
end

-- What the job counts, named properly: "Scavengers", "Lost pieces".
function Expeditions.counted(entry: Job): string
    local enemy: Enemies.EnemyTypeId? = entry.enemy
    if enemy ~= nil then
        return `{Enemies.get(enemy).displayName}s`
    end
    return templates[entry.template].counted
end

-- What there is to do: "Bring down 5 Scavengers".
function Expeditions.task(entry: Job): string
    local enemy: Enemies.EnemyTypeId? = entry.enemy
    if enemy ~= nil then
        return `Bring down {entry.amount} {Enemies.get(enemy).displayName}s`
    end
    return templates[entry.template].task(entry.amount)
end

-- What one pylon takes: "8 Iron and 8 Copper". Empty for a job that costs nothing.
function Expeditions.describeCost(entry: Job): string
    local cost = entry.cost
    local parts: { string } = {}
    if cost ~= nil then
        for _, item: Items.ItemId in Items.order do
            local amount: number? = cost[item]
            if amount ~= nil then
                table.insert(parts, `{amount} {Items.get(item).displayName}`)
            end
        end
    end
    return table.concat(parts, " and ")
end

-- Where this job's pieces or pylons can be, or nil if it has none.
function Expeditions.spotsOf(entry: Job): SpotSet?
    if entry.template == "Salvage" then
        return pieces[entry.area]
    elseif entry.template == "Restore" then
        return pylons[entry.area]
    end
    return nil
end

return table.freeze(Expeditions)
