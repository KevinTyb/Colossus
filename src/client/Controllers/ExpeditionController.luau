--!strict

--[[
    The expeditions, taken at the Salvager's counter in the Camp (tagged "ExpeditionGiver"): the
    day's three jobs on the left, and what the chosen one asks and pays on the right (Menu). The
    second page is what he sells this week (GoodsPage). There is nothing before the Groundskeeper
    is awake.

    It only shows what the server last sent and asks it to take a job or to pay for one. The
    server checks everything again (ExpeditionService).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Areas = require(Shared:WaitForChild("World"):WaitForChild("Areas"))
local BladeColours = require(Config:WaitForChild("BladeColours"))
local ExpeditionBoard = require(Shared:WaitForChild("Expeditions"):WaitForChild("ExpeditionBoard"))
local Expeditions = require(Config:WaitForChild("Expeditions"))
local Inventory = require(Shared:WaitForChild("Inventory"):WaitForChild("Inventory"))
local Items = require(Config:WaitForChild("Items"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local UiArt = require(Config:WaitForChild("UiArt"))

local ExpeditionDay = require(script.Parent.ExpeditionDay)
local ExpeditionPieces = require(script.Parent.ExpeditionPieces)
local ExpeditionPylons = require(script.Parent.ExpeditionPylons)
local GoodsPage = require(script.Parent.GoodsPage)
local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)
local StateController = require(script.Parent.StateController)

type TemplateId = Expeditions.TemplateId
type View = ExpeditionBoard.View

local TAG = "ExpeditionGiver"
-- The menu closes when the player walks further than this from the counter.
local CLOSE_DISTANCE = 22
local CLICK_COOLDOWN = 0.25

local ExpeditionController = {}

local prompts: { [Instance]: ProximityPrompt } = {}
local openAt: BasePart? = nil
local remote: RemoteEvent? = nil
local goodsRemote: RemoteEvent? = nil
local lastClick = 0

local function ask(action: "Take" | "Hand", id: TemplateId)
    local now = os.clock()
    if remote ~= nil and now - lastClick >= CLICK_COOLDOWN then
        lastClick = now
        remote:FireServer(action, id)
    end
end

local function askGoods(action: "Buy" | "Wear", choice: BladeColours.Choice | "Mending")
    local now = os.clock()
    if goodsRemote ~= nil and now - lastClick >= CLICK_COOLDOWN then
        lastClick = now
        goodsRemote:FireServer(action, choice)
    end
end

local function tokensOf(count: number): string
    return if count == 1 then "1 expedition token" else `{count} expedition tokens`
end

local function noteOf(view: View): (string, Color3)
    if view.status == "New" then
        return Areas.get(view.job.area).displayName, Look.Quiet
    elseif view.status == "Taken" then
        return `{view.count} of {view.job.amount}`, Look.Brass
    elseif view.status == "Ready" then
        return "Done", Look.Light
    end
    return "Paid", Look.Quiet
end

local function writeJob(view: View, paper: Menu.Paper)
    local state = StateController.get()
    if state == nil then
        return
    end
    local job = view.job
    local area = Areas.get(job.area)
    paper.portrait(ExpeditionDay.icon(job.template), Expeditions.template(job.template).title, area.displayName)
    paper.rule()
    paper.body(job.brief)
    if view.status == "New" then
        paper.heading(Expeditions.task(job))
    else
        paper.progress(Expeditions.task(job), `{view.count} of {job.amount}`, view.count / job.amount)
    end
    local cost = job.cost
    if cost ~= nil and view.status ~= "Ready" and view.status ~= "Paid" then
        for _, item: Items.ItemId in Items.order do
            local amount: number? = cost[item]
            if amount ~= nil then
                local have = Inventory.get(state.inventory, item)
                local icon: UiArt.SpriteName? = UiArt.iconOf(item)
                local color = if have >= amount then Look.Light else Look.Bad
                paper.line(
                    icon or "Gem",
                    `{Items.get(item).displayName}, for each`,
                    `<font color="#{color:ToHex()}">{amount}</font>{if have > 0
                        then ` of your {have}`
                        else ", you have none"}`,
                    Look.Quiet
                )
            end
        end
    end
    paper.heading("It pays")
    paper.line("Gem", tokensOf(job.pay.tokens), `{job.pay.xp} XP`, Look.Light)
    for _, item: Items.ItemId in Items.order do
        local amount: number? = job.pay.items[item]
        if amount ~= nil then
            local icon: UiArt.SpriteName? = UiArt.iconOf(item)
            paper.line(icon or "Gem", `{amount} {Items.get(item).displayName}`, nil)
        end
    end
    if view.status == "New" and Progression.levelForXp(state.xp) < job.level then
        paper.body(`It is hard below level {job.level}.`, Look.Bad)
    end
    if view.status == "Taken" and view.day < ExpeditionDay.today() then
        paper.quiet("Yesterday's job. It is taken down tonight.")
    elseif view.status == "Paid" then
        paper.quiet(ExpeditionDay.next())
    end
end

local function writeButton(view: View, paper: Menu.Paper)
    local id: TemplateId = view.job.template
    if view.status == "New" then
        paper.button("Take the job", "Go", function()
            ask("Take", id)
        end)
    elseif view.status == "Ready" then
        paper.button("Take your pay", "Go", function()
            ask("Hand", id)
        end)
    elseif view.status == "Taken" then
        paper.button("Come back when it is done", "Stone", nil)
    else
        paper.button("Paid", "Stone", nil)
    end
end

local function content(tab: string): Menu.Content
    local state = StateController.get()
    if state == nil then
        return { rows = {}, write = function() end }
    end
    if tab == "Goods" then
        return GoodsPage.content(state, askGoods)
    end
    local rows: { Menu.Row } = {
        { name = "Expeditions", isTitle = true },
        { name = ExpeditionDay.next() },
    }
    for _, id: TemplateId in Expeditions.order do
        local view = ExpeditionDay.view(id)
        if view ~= nil then
            local note, color = noteOf(view)
            table.insert(rows, {
                id = id :: string,
                name = Expeditions.template(id).title,
                icon = ExpeditionDay.icon(id),
                note = note,
                noteColor = color,
                isAside = view.status == "New",
                isDim = view.status == "Paid",
            })
        end
    end
    table.insert(rows, { name = `You have {tokensOf(state.expeditions.tokens)}` })
    local function with(write: (View, Menu.Paper) -> ()): (string, Menu.Paper) -> ()
        return function(row, paper)
            local view = if Expeditions.isTemplateId(row) then ExpeditionDay.view(row :: any) else nil
            if view ~= nil then
                write(view, paper)
            end
        end
    end
    return { rows = rows, write = with(writeJob), foot = with(writeButton) }
end

local function tabs(): { Menu.Tab }
    return {
        { id = "Expeditions", name = "Jobs", icon = "IconGuide" },
        { id = "Goods", name = "Goods", icon = "IconBlade" },
    }
end

local function isNear(part: BasePart): boolean
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    return root ~= nil
        and root:IsA("BasePart")
        and part.Parent ~= nil
        and (part:GetClosestPointOnSurface(root.Position) - root.Position).Magnitude <= CLOSE_DISTANCE
end

function ExpeditionController.start(remotes: Folder)
    local event = remotes:WaitForChild(Remotes.Expedition) :: RemoteEvent
    remote = event
    goodsRemote = remotes:WaitForChild(Remotes.Goods) :: RemoteEvent
    local menu = Menu.new("Expeditions", tabs, content)

    local function setUp(instance: Instance)
        if not instance:IsA("BasePart") or instance:FindFirstChild("ExpeditionPrompt") ~= nil then
            return
        end
        local prompt = Instance.new("ProximityPrompt")
        prompt.Name = "ExpeditionPrompt"
        prompt.ActionText = "Jobs"
        prompt.ObjectText = "Expeditions"
        prompt.HoldDuration = 0
        prompt.MaxActivationDistance = Expeditions.GiverReach
        prompt.RequiresLineOfSight = false
        prompt.Enabled = ExpeditionDay.isUnlocked()
        prompt.Parent = instance
        prompts[instance] = prompt
        prompt.Triggered:Connect(function()
            openAt = instance
            menu.open()
        end)
    end
    for _, instance in CollectionService:GetTagged(TAG) do
        setUp(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUp)

    ExpeditionPieces.start(event)
    ExpeditionPylons.start(event)
    StateController.subscribe(function()
        for _, prompt in prompts do
            prompt.Enabled = ExpeditionDay.isUnlocked()
        end
        menu.refresh()
    end)
    -- It closes when the player walks away, and turns with the day.
    task.spawn(function()
        local day = ExpeditionDay.today()
        while true do
            task.wait(0.25)
            local at = openAt
            if at ~= nil and not menu.isOpen() then
                openAt = nil
            elseif at ~= nil and not isNear(at) then
                openAt = nil
                menu.close()
            elseif ExpeditionDay.today() ~= day then
                day = ExpeditionDay.today()
                menu.refresh()
            end
        end
    end)
end

return ExpeditionController
