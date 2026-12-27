--!strict

--[[
    The second page of the Salvager's menu (ExpeditionController): the five things he sells this
    week for big piles of resources (rules: Expeditions/WeeklyGoods), each shown on your own
    blade. Buying and wearing are asked of the server (GoodsService).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BladeColours = require(Config:WaitForChild("BladeColours"))
local Inventory = require(Shared:WaitForChild("Inventory"):WaitForChild("Inventory"))
local Items = require(Config:WaitForChild("Items"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local UiArt = require(Config:WaitForChild("UiArt"))
local WeeklyGoods = require(Shared:WaitForChild("Expeditions"):WaitForChild("WeeklyGoods"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)

type State = Remotes.StateSnapshot
type Ask = (action: "Buy" | "Wear", choice: BladeColours.Choice) -> ()

local GoodsPage = {}

local function week(): number
    return WeeklyGoods.weekOf(ExpeditionDay.today())
end

-- "New goods in 3 days 5 h".
local function nextGoods(): string
    local seconds = WeeklyGoods.secondsLeft(ExpeditionDay.today(), workspace:GetServerTimeNow())
    local hours = math.floor(seconds / 3600)
    local days = hours // 24
    if days > 0 then
        return `New goods in {days} {if days == 1 then "day" else "days"} {hours % 24} h`
    end
    return `New goods in {hours} h {math.ceil(seconds % 3600 / 60)} min`
end

local function wornId(state: State): string?
    local worn = WeeklyGoods.worn(state.goods, state.wearing.colour)
    return if worn ~= nil then worn.id else nil
end

local function writePrice(state: State, cost: Inventory.Cost, paper: Menu.Paper)
    for _, item: Items.ItemId in Items.order do
        local amount: number? = cost[item]
        if amount ~= nil then
            local have = Inventory.get(state.inventory, item)
            local icon: UiArt.SpriteName? = UiArt.iconOf(item)
            local color = if have >= amount then Look.Light else Look.Bad
            paper.line(
                icon or "Gem",
                Items.get(item).displayName,
                `<font color="#{color:ToHex()}">{amount}</font> of your {have}`,
                Look.Quiet
            )
        end
    end
end

function GoodsPage.content(state: State, ask: Ask): Menu.Content
    local worn = wornId(state)
    local rows: { Menu.Row } = {
        { name = "This week's goods", isTitle = true },
        { name = nextGoods() },
    }
    for _, good in WeeklyGoods.inWeek(week()) do
        local colour = BladeColours.get(good.colour)
        local isOwned = WeeklyGoods.owns(state.goods, good.colour)
        local canPay = not isOwned and Inventory.canAfford(state.inventory, good.cost)
        table.insert(rows, {
            id = good.colour :: string,
            name = colour.name,
            swatch = Color3.fromHex(colour.aura),
            note = if worn == good.colour
                then "On your blade"
                elseif isOwned then "Yours"
                elseif canPay then "You have enough"
                else nil,
            noteColor = if isOwned then Look.Light else Look.Brass,
            isAside = canPay,
        })
    end
    table.insert(rows, { name = "What he has comes round again." })
    return {
        rows = rows,
        write = function(id, paper)
            local good = WeeklyGoods.find(week(), id)
            if good == nil then
                return
            end
            local colour = BladeColours.get(good.colour)
            paper.title(colour.name)
            paper.quiet(`<i>{colour.line}</i>`)
            paper.blade(colour)
            if WeeklyGoods.owns(state.goods, good.colour) then
                paper.quiet("It is yours. The Journal has all your colours, under Looks.")
            else
                paper.heading("He wants for it")
                writePrice(state, good.cost, paper)
            end
        end,
        foot = function(id, paper)
            local good = WeeklyGoods.find(week(), id)
            if good == nil then
                return
            end
            if worn == good.colour then
                paper.button("On your blade", "Stone", nil)
            elseif WeeklyGoods.owns(state.goods, good.colour) then
                paper.button("Wear it", "Go", function()
                    ask("Wear", good.colour)
                end)
            elseif Inventory.canAfford(state.inventory, good.cost) then
                paper.button("Buy it", "Go", function()
                    ask("Buy", good.colour)
                end)
            else
                paper.button("You don't have enough yet", "Stone", nil)
            end
        end,
    }
end

return GoodsPage
