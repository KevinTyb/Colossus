--!strict

--[[
    The Journal's page of the dungeon's armour: the chances of every boss, and the sets with the
    pieces you have. Every piece shows on you, also one you haven't found yet. The page is there
    once you have been in the dungeon. The server checks every choice.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Armour = require(Shared:WaitForChild("Dungeon"):WaitForChild("Armour"))
local ArmourLooks = require(Shared:WaitForChild("Config"):WaitForChild("ArmourLooks"))
local ArmourSets = require(Shared:WaitForChild("Dungeon"):WaitForChild("ArmourSets"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local WeeklyGoods = require(Shared:WaitForChild("Expeditions"):WaitForChild("WeeklyGoods"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)

type State = Remotes.StateSnapshot

local CHANCES = "Chances"
-- The row of a whole set is called this and its id.
local WHOLE = "Set:"
local PLACES: { [Armour.SlotId]: string } = { Helmet = "Head", Chest = "Body", Arms = "Arms", Legs = "Legs" }

local ArmourPage = {}

local remote: RemoteEvent? = nil

function ArmourPage.start(remotes: Folder)
    remote = remotes:WaitForChild(Remotes.Armour) :: RemoteEvent
end

function ArmourPage.isThere(state: State): boolean
    return state.dungeon.runs > 0 or next(state.armour.owned) ~= nil
end

local function colorOf(rarity: Armour.RarityId): Color3
    return Color3.fromHex(Armour.rarity(rarity).colorHex)
end

local function week(): number
    return WeeklyGoods.weekOf(ExpeditionDay.today())
end

-- How many of the weekly sets are open at least (a Studio aid of server ArmourService).
local function testSets(): number
    local many = workspace:GetAttribute("TestArmourSets")
    return if type(many) == "number" then many else 0
end

-- The sets of this week, the rarest first.
local function openSets(): { ArmourSets.Set }
    local list = ArmourSets.open(week(), testSets())
    local rank: { [string]: number } = {}
    for i, rarity in Armour.rarities do
        rank[rarity.id] = i
    end
    local place: { [string]: number } = {}
    for i, set in list do
        place[set.id] = i
    end
    table.sort(list, function(a, b)
        if a.rarity ~= b.rarity then
            return rank[a.rarity] > rank[b.rarity]
        end
        return place[a.id] < place[b.id]
    end)
    return list
end

local function percent(chance: number): string
    return `{chance}%`
end

local function writeChances(state: State, paper: Menu.Paper)
    paper.title("What the bosses leave")
    paper.rule()
    paper.body(
        "Every boss you beat in the dungeon leaves one thing. A piece you have already breaks up into resources."
    )
    local star = ArmourSets.ofWeek(week(), testSets())
    paper.body(`This week's set: {ArmourLooks.looks[star.id].name}`, colorOf(star.rarity))
    paper.quiet(
        `It is {star.rarity}, and comes twice as often as another set of its rarity. A new week begins on Monday.`
    )
    paper.quiet("On the first floor, on the second, and from the third on:")
    for i, rarity in Armour.rarities do
        local shares: { string } = {}
        for floor = 1, 3 do
            table.insert(shares, percent(Armour.chances(floor)[i]))
        end
        paper.line("Gem", rarity.id, table.concat(shares, "  "), colorOf(rarity.id))
    end
    local only: { string } = {}
    for floor = 1, 3 do
        local left = 100
        for _, chance in Armour.chances(floor) do
            left -= chance
        end
        table.insert(only, percent(math.round(left * 10) / 10))
    end
    paper.line("Gem", "Only resources", table.concat(only, "  "), Look.Quiet)
    local dry = math.min(state.armour.dry, Armour.CertainAfter)
    paper.progress("Without a Legendary piece", `{dry} of {Armour.CertainAfter} bosses`, dry / Armour.CertainAfter)
    paper.quiet(`After {Armour.CertainAfter} bosses without one, the next one is certain.`)
end

local function writePiece(state: State, piece: Armour.Piece, paper: Menu.Paper)
    paper.title(ArmourLooks.name(piece))
    paper.body(piece.rarity, colorOf(piece.rarity))
    -- You as you are, with this piece in its place.
    local worn = table.clone(state.armour.worn)
    worn[piece.slot] = Armour.key(piece)
    paper.figure(worn)
    paper.quiet(`<i>{ArmourLooks.line(piece)}</i>`)
    if not state.armour.owned[Armour.key(piece)] then
        paper.body("You haven't found it yet.", Look.Quiet)
    end
end

local function writeSet(state: State, id: Armour.SetId, paper: Menu.Paper)
    local pieces = Armour.ofSet(id)
    paper.title(ArmourLooks.looks[id].name)
    paper.body(pieces[1].rarity, colorOf(pieces[1].rarity))
    local worn: { [Armour.SlotId]: string } = {}
    for _, piece in pieces do
        worn[piece.slot] = Armour.key(piece)
    end
    paper.figure(worn)
    local many = Armour.count(state.armour, id)
    paper.progress("The whole set", `{many} of {#pieces}`, many / #pieces)
end

-- The set of a row for a whole one.
local function setOf(rowId: string?): Armour.SetId?
    if rowId == nil or string.sub(rowId, 1, #WHOLE) ~= WHOLE then
        return nil
    end
    local id = string.sub(rowId, #WHOLE + 1)
    if ArmourSets.rarity(id) == nil then
        return nil
    end
    return id :: any
end

function ArmourPage.content(state: State): Menu.Content
    local rows: { Menu.Row } = {}
    local missing: { Menu.Row } = {}
    local total, mine = 0, 0
    for _, set in openSets() do
        local pieces, many = Armour.ofSet(set.id), Armour.count(state.armour, set.id)
        total += #pieces
        mine += many
        local whole: Menu.Row = {
            id = WHOLE .. set.id,
            name = ArmourLooks.looks[set.id].name,
            swatch = colorOf(set.rarity),
            note = set.rarity,
            noteColor = colorOf(set.rarity),
            isDim = many == 0,
        }
        if many == 0 then
            table.insert(missing, whole)
            continue
        end
        whole.note = `{many} of {#pieces}`
        table.insert(rows, { name = set.rarity :: string })
        table.insert(rows, whole)
        for _, piece in pieces do
            local key = Armour.key(piece)
            local isMine, isWorn = state.armour.owned[key] == true, state.armour.worn[piece.slot] == key
            table.insert(rows, {
                id = key,
                name = ArmourLooks.name(piece),
                note = if isWorn then "Worn" elseif isMine then PLACES[piece.slot] else "Not found",
                noteColor = if isWorn then Look.Light else Look.Quiet,
                isDim = not isMine,
            })
        end
    end
    if #missing > 0 then
        table.insert(rows, { name = "Nothing found of these yet" })
        table.move(missing, 1, #missing, #rows + 1, rows)
    end
    local title: Menu.Row = { name = `Armour, {mine} of {total}`, isTitle = true }
    local chances: Menu.Row = { id = CHANCES, name = "What the bosses leave", icon = "IconGuide" }
    table.insert(rows, 1, title)
    table.insert(rows, 2, chances)

    return {
        rows = rows,
        write = function(rowId, paper)
            local piece, set = Armour.piece(rowId), setOf(rowId)
            if piece ~= nil then
                writePiece(state, piece, paper)
            elseif set ~= nil then
                writeSet(state, set :: any, paper)
            else
                writeChances(state, paper)
            end
        end,
        foot = function(rowId, paper)
            local piece = Armour.piece(rowId)
            if piece == nil or not state.armour.owned[Armour.key(piece)] then
                return
            end
            local isWorn = state.armour.worn[piece.slot] == rowId
            paper.button(if isWorn then "Take it off" else "Wear it", if isWorn then "Stone" else "Go", function()
                if remote ~= nil then
                    remote:FireServer(if isWorn then "Off" else "Wear", if isWorn then piece.slot else rowId)
                end
            end)
        end,
    }
end

return ArmourPage
