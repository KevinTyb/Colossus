--!strict

--[[
    The Journal's page of what you can wear: titles, swords, and the colours bought from the
    Salvager. It is there once there is anything to choose. The server checks every choice.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BladeColours = require(Shared:WaitForChild("Config"):WaitForChild("BladeColours"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local SwordLooks = require(Shared:WaitForChild("Config"):WaitForChild("SwordLooks"))
local Titles = require(Shared:WaitForChild("Progression"):WaitForChild("Titles"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))
local WeeklyGoods = require(Shared:WaitForChild("Expeditions"):WaitForChild("WeeklyGoods"))

local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)

type State = Remotes.StateSnapshot

local WORN: UiArt.SpriteName = "IconMark"
local OPEN: UiArt.SpriteName = "IconMarkOpen"
local TITLE, BLADE, COLOUR = "Title:", "Blade:", "Colour:"

local LooksPage = {}

local wearTitle: RemoteEvent? = nil
local wearBlade: RemoteEvent? = nil
local goods: RemoteEvent? = nil

function LooksPage.start(remotes: Folder)
    wearTitle = remotes:WaitForChild(Remotes.WearTitle) :: RemoteEvent
    wearBlade = remotes:WaitForChild(Remotes.WearBlade) :: RemoteEvent
    goods = remotes:WaitForChild(Remotes.Goods) :: RemoteEvent
end

local function swords(state: State): { SwordLooks.Look }
    local list: { SwordLooks.Look } = {}
    for _, look in SwordLooks.all do
        if SwordLooks.isEarned(look.id, state.flags) then
            table.insert(list, look)
        end
    end
    return list
end

-- Whether there is anything to choose yet.
function LooksPage.isThere(state: State): boolean
    return #Titles.earned(state.flags, state.discoveries) > 0
        or #swords(state) > 1
        or #WeeklyGoods.ownedColours(state.goods) > 0
end

-- The rest of a line's id after `prefix`, or nil when it starts with something else.
local function after(id: string, prefix: string): string?
    return if string.sub(id, 1, #prefix) == prefix then string.sub(id, #prefix + 1) else nil
end

local function writeTitle(state: State, id: string, paper: Menu.Paper)
    local name, earnedBy = "No title", "Nothing over your name but the sky."
    for _, title in Titles.earned(state.flags, state.discoveries) do
        if title.id == id then
            name, earnedBy = title.name, title.earnedBy
        end
    end
    paper.title(name)
    paper.rule()
    paper.body(earnedBy)
    if id ~= "None" then
        paper.quiet("Other players see it over your name.")
    end
end

local function writeBlade(id: string, paper: Menu.Paper)
    for _, look in SwordLooks.all do
        if look.id == id then
            paper.portrait("IconBlade", look.name, "")
            paper.rule()
            paper.body(look.line)
        end
    end
end

local function writeColour(id: string, paper: Menu.Paper)
    if not BladeColours.isColourId(id) then
        paper.title("Its own colour")
        paper.rule()
        paper.body("The light your sword was made with.")
        return
    end
    local colour = BladeColours.get(id :: any)
    paper.title(colour.name)
    paper.quiet(`<i>{colour.line}</i>`)
    paper.blade(colour)
end

function LooksPage.content(state: State): Menu.Content
    local rows: { Menu.Row } = {}
    local current: { [string]: boolean } = {}
    local function choice(id: string, name: string, isWorn: boolean, swatch: Color3?)
        current[id] = isWorn
        table.insert(rows, {
            id = id,
            name = name,
            icon = if swatch ~= nil then nil elseif isWorn then WORN else OPEN,
            swatch = swatch,
            note = if isWorn then "Worn" else nil,
            noteColor = Look.Light,
        })
    end

    local titles = Titles.earned(state.flags, state.discoveries)
    if #titles > 0 then
        local worn = Titles.worn(state.wearing.title, state.flags, state.discoveries)
        table.insert(rows, { name = "Titles" })
        for _, title in titles do
            choice(TITLE .. title.id, title.name, worn ~= nil and worn.id == title.id)
        end
        choice(`{TITLE}None`, "No title", worn == nil)
    end
    local blade = SwordLooks.worn(state.wearing.blade, state.flags)
    table.insert(rows, { name = "Your sword" })
    for _, look in swords(state) do
        choice(BLADE .. look.id, look.name, look.id == blade.id)
    end
    local colours = WeeklyGoods.ownedColours(state.goods)
    if #colours > 0 then
        local worn = WeeklyGoods.worn(state.goods, state.wearing.colour)
        table.insert(rows, { name = "Its light" })
        choice(`{COLOUR}Own`, "Its own colour", worn == nil)
        for _, colour in colours do
            local isWorn = worn ~= nil and worn.id == colour.id
            choice(COLOUR .. colour.id, colour.name, isWorn, Color3.fromHex(colour.aura))
        end
    end

    return {
        rows = rows,
        write = function(rowId, paper)
            local title, look, colour = after(rowId, TITLE), after(rowId, BLADE), after(rowId, COLOUR)
            if title ~= nil then
                writeTitle(state, title, paper)
            elseif look ~= nil then
                writeBlade(look, paper)
            elseif colour ~= nil then
                writeColour(colour, paper)
            end
        end,
        foot = function(rowId, paper)
            if current[rowId] then
                paper.button("Worn now", "Stone", nil)
                return
            end
            paper.button("Wear it", "Go", function()
                local title, look, colour = after(rowId, TITLE), after(rowId, BLADE), after(rowId, COLOUR)
                if title ~= nil and wearTitle ~= nil then
                    wearTitle:FireServer(title)
                elseif look ~= nil and wearBlade ~= nil then
                    wearBlade:FireServer(look)
                elseif colour ~= nil and goods ~= nil then
                    goods:FireServer("Wear", colour)
                end
            end)
        end,
    }
end

return LooksPage
