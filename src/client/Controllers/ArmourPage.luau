--!strict

--[[
    The Journal's page of the dungeon's armour: the chances of every boss, and the pieces you
    have, on you. It is there once you have been in the dungeon. The server checks every choice.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Armour = require(Shared:WaitForChild("Dungeon"):WaitForChild("Armour"))
local ArmourLooks = require(Shared:WaitForChild("Config"):WaitForChild("ArmourLooks"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)

type State = Remotes.StateSnapshot

local CHANCES = "Chances"
local HEADINGS: { [Armour.SlotId]: string } = { Helmet = "Head", Chest = "Body", Arms = "Arms", Legs = "Legs" }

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

-- The pieces they have for this place, the rarest first.
local function owned(state: State, slot: Armour.SlotId): { Armour.Piece }
    local list: { Armour.Piece } = {}
    for _, piece in Armour.all() do
        if piece.slot == slot and state.armour.owned[Armour.key(piece)] then
            table.insert(list, 1, piece)
        end
    end
    -- (They come set by set: put equal rarities together.)
    local rank: { [string]: number } = {}
    for i, rarity in Armour.rarities do
        rank[rarity.id] = i
    end
    table.sort(list, function(a, b)
        if a.rarity ~= b.rarity then
            return rank[a.rarity] > rank[b.rarity]
        end
        return a.set < b.set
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
end

function ArmourPage.content(state: State): Menu.Content
    local rows: { Menu.Row } = {}
    local total, mine = 0, 0
    for _, piece in Armour.all() do
        total += 1
        if state.armour.owned[Armour.key(piece)] then
            mine += 1
        end
    end
    table.insert(rows, { name = `Armour, {mine} of {total}`, isTitle = true })
    table.insert(rows, { id = CHANCES, name = "What the bosses leave", icon = "IconGuide" })
    for _, slot: Armour.SlotId in Armour.slots do
        local pieces = owned(state, slot)
        if #pieces > 0 then
            table.insert(rows, { name = HEADINGS[slot] })
        end
        for _, piece in pieces do
            local key = Armour.key(piece)
            local isWorn = state.armour.worn[slot] == key
            local note: string = if isWorn then "Worn" else piece.rarity
            table.insert(rows, {
                id = key,
                name = ArmourLooks.name(piece),
                swatch = colorOf(piece.rarity),
                note = note,
                noteColor = if isWorn then Look.Light else colorOf(piece.rarity),
            })
        end
    end

    return {
        rows = rows,
        write = function(rowId, paper)
            local piece = Armour.piece(rowId)
            if piece ~= nil then
                writePiece(state, piece, paper)
            else
                writeChances(state, paper)
            end
        end,
        foot = function(rowId, paper)
            local piece = Armour.piece(rowId)
            if piece == nil then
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
