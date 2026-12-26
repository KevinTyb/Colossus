--!strict

--[[
    The Journal: a big menu (Menu) with everything the player has and knows.

    Press J (keyboard), D-pad up (gamepad) or its button (touch) to open it. The Satchel holds
    what you carry and what it is for. Discoveries are the ten hidden things, with a hint for
    those still missing. Once Echo is awake it has a page: the titles and the swords you can
    wear, what Echo does for you, and the old writing only Echo can read. The Guide holds the
    controls and the basics, the same as the notice board in the Camp.

    A find shows a short card, and once a discovery is in the Journal its Examine prompt is
    hidden for this player.
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Discoveries = require(Shared:WaitForChild("Config"):WaitForChild("Discoveries"))
local EchoGifts = require(Shared:WaitForChild("Config"):WaitForChild("EchoGifts"))
local Guide = require(Shared:WaitForChild("Config"):WaitForChild("Guide"))
local Journal = require(Shared:WaitForChild("Discoveries"):WaitForChild("Journal"))
local PlayerFlags = require(Shared:WaitForChild("Config"):WaitForChild("PlayerFlags"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Satchel = require(Shared:WaitForChild("Ui"):WaitForChild("Satchel"))
local SwordLooks = require(Shared:WaitForChild("Config"):WaitForChild("SwordLooks"))
local Titles = require(Shared:WaitForChild("Progression"):WaitForChild("Titles"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))
local Writings = require(Shared:WaitForChild("Config"):WaitForChild("Writings"))

local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)
local Screens = require(script.Parent.Screens)
local StateController = require(script.Parent.StateController)
local UiScale = require(script.Parent.UiScale)

type State = Remotes.StateSnapshot
export type TabId = "Satchel" | "Discoveries" | "Echo" | "Guide"

local ACTION = "Journal"
local CARD_SECONDS = 6
local OWL_FLAG: PlayerFlags.FlagId = "EchoAwake"
local DONE: UiArt.SpriteName = "IconMark"
local OPEN: UiArt.SpriteName = "IconMarkOpen"

local JournalController = {}

local menu: Menu.Menu? = nil
local cardGui: ScreenGui? = nil
local cardGeneration = 0
local wearTitle: RemoteEvent? = nil
local wearBlade: RemoteEvent? = nil

-- The rest of a line's id after `prefix`, or nil when it starts with something else.
local function after(id: string, prefix: string): string?
    return if string.sub(id, 1, #prefix) == prefix then string.sub(id, #prefix + 1) else nil
end

local function satchelContent(state: State): Menu.Content
    local rows: { Menu.Row } = {}
    local entries: { [string]: Satchel.Entry } = {}
    for _, group in Satchel.groups(state.inventory, state.questItems) do
        table.insert(rows, { name = group.title })
        for _, entry in group.entries do
            entries[entry.id] = entry
            local isFull = entry.count ~= nil and entry.count >= state.capacity
            table.insert(rows, {
                id = entry.id,
                name = entry.name,
                icon = UiArt.iconOf(entry.id),
                note = if entry.count == nil
                    then nil
                    elseif isFull then `{entry.count}, full`
                    else tostring(entry.count),
                noteColor = if isFull then Look.Bad else Look.Ink,
            })
        end
    end
    if #rows == 0 then
        table.insert(rows, { id = "Empty", name = "Nothing yet", icon = "IconSatchel", isDim = true })
    end
    return {
        rows = rows,
        write = function(id, paper)
            local entry = entries[id]
            if entry == nil then
                paper.portrait("IconSatchel", "An empty satchel", "")
                paper.rule()
                paper.body("Mine the iron and copper veins in the Forgotten Grove. What you gather is kept here.")
                return
            end
            local have = if entry.count ~= nil then `You have {entry.count} of {state.capacity}` else "A keepsake"
            paper.portrait(UiArt.iconOf(id) or "IconSatchel", entry.name, have)
            paper.rule()
            paper.body(entry.about)
            if #entry.uses > 0 then
                paper.heading("Good for")
                for _, use in entry.uses do
                    paper.line("Gem", use)
                end
            end
        end,
        foot = nil,
    }
end

local function discoveriesContent(state: State): Menu.Content
    local found = state.discoveries
    local rows: { Menu.Row } = {}
    for _, id: Discoveries.DiscoveryId in Discoveries.order do
        local definition = Discoveries.get(id)
        local isFound = Journal.has(found, id)
        table.insert(rows, {
            id = id :: string,
            name = if isFound then definition.displayName else "Not found yet",
            icon = if isFound then DONE else OPEN,
            -- Only the place itself: "Luminous Caverns", without the part that gives it away.
            note = string.match(definition.location, "^[^,]+"),
            isAside = true,
            isDim = not isFound,
        })
    end
    return {
        rows = rows,
        write = function(rowId, paper)
            local id: Discoveries.DiscoveryId = rowId :: any
            local definition = Discoveries.get(id)
            local isFound = Journal.has(found, id)
            paper.title(if isFound then definition.displayName else "Not found yet")
            paper.quiet(definition.location)
            paper.rule()
            if isFound then
                paper.body(definition.entry)
            else
                paper.body(`<i>{definition.hint}</i>`, Look.Quiet)
            end
        end,
        foot = function(_id, paper)
            local count, total = Journal.count(found), Journal.total()
            local title = Journal.title(found)
            local left = total - count
            paper.progress(
                `{count} of {total} found`,
                if title ~= nil then `Title: {title}` else `{left} more for a title`,
                count / total
            )
        end,
    }
end

local function echoContent(state: State): Menu.Content
    local rows: { Menu.Row } = { { name = "Titles" } }
    local worn = Titles.worn(state.wearing.title, state.flags, state.discoveries)
    for _, title in Titles.earned(state.flags, state.discoveries) do
        local isWorn = worn ~= nil and worn.id == title.id
        table.insert(rows, {
            id = `Title:{title.id}`,
            name = title.name,
            icon = if isWorn then DONE else OPEN,
            note = if isWorn then "Worn" else nil,
            noteColor = Look.Light,
        })
    end
    table.insert(rows, {
        id = "Title:None",
        name = "No title",
        icon = if worn == nil then DONE else OPEN,
        note = if worn == nil then "Worn" else nil,
        noteColor = Look.Light,
    })
    table.insert(rows, { name = "Your sword" })
    local blade = SwordLooks.worn(state.wearing.blade, state.flags)
    for _, look in SwordLooks.all do
        if SwordLooks.isEarned(look.id, state.flags) then
            local isWorn = look.id == blade.id
            table.insert(rows, {
                id = `Blade:{look.id}`,
                name = look.name,
                icon = if isWorn then DONE else OPEN,
                note = if isWorn then "Worn" else nil,
                noteColor = Look.Light,
            })
        end
    end
    table.insert(rows, { name = "What Echo gives you" })
    for i, gift in EchoGifts.all do
        table.insert(rows, { id = `Gift:{i}`, name = gift.name, icon = "IconOwl" })
    end
    table.insert(rows, { name = `Old writing, {Writings.count(state.flags)} of {Writings.total} read` })
    for _, writing in Writings.all do
        local isRead = Writings.isRead(state.flags, writing.id)
        table.insert(rows, {
            id = `Writing:{writing.id}`,
            name = if isRead then writing.title else "Not read yet",
            icon = if isRead then DONE else OPEN,
            note = writing.place,
            isAside = true,
            isDim = not isRead,
        })
    end

    local function writeTitle(id: string, paper: Menu.Paper)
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
    local function writeWriting(id: string, paper: Menu.Paper)
        for _, writing in Writings.all do
            if writing.id == id then
                local isRead = Writings.isRead(state.flags, writing.id)
                paper.title(if isRead then writing.title else "Not read yet")
                paper.quiet(writing.place)
                paper.rule()
                if isRead then
                    for _, line in writing.lines do
                        paper.body(`<i>{line}</i>`)
                    end
                else
                    paper.body(`<i>{writing.hint}</i>`, Look.Quiet)
                end
            end
        end
    end
    return {
        rows = rows,
        write = function(rowId, paper)
            local title, look = after(rowId, "Title:"), after(rowId, "Blade:")
            local gift, writing = after(rowId, "Gift:"), after(rowId, "Writing:")
            if title ~= nil then
                writeTitle(title, paper)
            elseif look ~= nil then
                writeBlade(look, paper)
            elseif gift ~= nil then
                local given = EchoGifts.all[tonumber(gift) or 1]
                paper.portrait("IconOwl", given.name, "")
                paper.rule()
                paper.body(given.line)
            elseif writing ~= nil then
                writeWriting(writing, paper)
            end
        end,
        foot = function(rowId, paper)
            local title, look = after(rowId, "Title:"), after(rowId, "Blade:")
            if title == nil and look == nil then
                return
            end
            local remote = if title ~= nil then wearTitle else wearBlade
            local choice = title or look
            local current: string = if title ~= nil then (if worn ~= nil then worn.id else "None") else blade.id
            if choice == current then
                paper.button("Worn now", "Stone", nil)
            else
                paper.button("Wear it", "Go", function()
                    if remote ~= nil then
                        remote:FireServer(choice)
                    end
                end)
            end
        end,
    }
end

-- The column of the controls that fits what the player is holding.
local function controlFor(control: Guide.Control): string
    local kind = InputKind.get()
    return if kind == "Touch" then control.touch elseif kind == "Gamepad" then control.gamepad else control.keyboard
end

local function guideContent(): Menu.Content
    local rows: { Menu.Row } = {}
    for i, page in Guide.Pages do
        table.insert(rows, { id = tostring(i), name = page.title, icon = "IconGuide" })
    end
    return {
        rows = rows,
        write = function(rowId, paper)
            local page = Guide.Pages[tonumber(rowId) or 1]
            paper.title(page.title)
            paper.rule()
            if page.controls then
                for _, control in Guide.Controls do
                    paper.line("Gem", control.action, controlFor(control), Look.Brass)
                end
            end
            for _, line in page.lines do
                paper.line("Gem", line)
            end
        end,
        foot = nil,
    }
end

local function tabs(): { Menu.Tab }
    local all: { Menu.Tab } = {
        { id = "Satchel", name = "Satchel", icon = "IconSatchel" },
        { id = "Discoveries", name = "Discoveries", icon = "IconJournal" },
    }
    local state = StateController.get()
    if state ~= nil and state.flags[OWL_FLAG] == true then
        table.insert(all, { id = "Echo", name = "Echo", icon = "IconOwl" })
    end
    table.insert(all, { id = "Guide", name = "Guide", icon = "IconGuide" })
    return all
end

local function contentOf(tab: string): Menu.Content
    local state = StateController.get()
    if tab == "Guide" or state == nil then
        return guideContent()
    elseif tab == "Discoveries" then
        return discoveriesContent(state)
    elseif tab == "Echo" then
        return echoContent(state)
    end
    return satchelContent(state)
end

-- Opens the Journal, on this page if one is given.
function JournalController.open(tab: TabId?)
    if menu ~= nil then
        menu.open(tab)
    end
end

function JournalController.close()
    if menu ~= nil then
        menu.close()
    end
end

function JournalController.toggle()
    if menu ~= nil then
        menu.toggle()
    end
end

function JournalController.isOpen(): boolean
    return menu ~= nil and menu.isOpen()
end

-- A short card at the top of the screen for a new find.
local function showFind(id: Discoveries.DiscoveryId, xp: number, completed: boolean)
    local gui = cardGui
    if gui == nil then
        return
    end
    for _, child in gui:GetChildren() do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    cardGeneration += 1
    local generation = cardGeneration
    local state = StateController.get()
    local found = if state ~= nil then Journal.count(state.discoveries) else 0
    -- The new state may not have arrived yet; this find counts either way.
    if state == nil or not Journal.has(state.discoveries, id) then
        found += 1
    end

    local card = Look.holder("Card", gui)
    card.AnchorPoint = Vector2.new(0.5, 0)
    card.Position = UDim2.new(0.5, 0, 0, 84)
    card.Size = UDim2.fromOffset(460, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    Look.smoke(card, "Smoke", 70, 36, 1.2)
    local inner = Look.holder("Words", card)
    inner.Size = UDim2.fromScale(1, 0)
    inner.AutomaticSize = Enum.AutomaticSize.Y
    Look.list(inner, 3).HorizontalAlignment = Enum.HorizontalAlignment.Center
    local middle = Enum.TextXAlignment.Center
    Look.icon(inner, "GemOn", 40, 1)
    Look.text(inner, Discoveries.get(id).displayName, "Title", { size = 32, order = 2, align = middle, edged = true })
    Look.text(
        inner,
        `Found {found} of {Journal.total()}  ·  +{xp} XP  ·  it is in your Journal`,
        "Quiet",
        { size = 18, order = 3, align = middle, edged = true }
    )
    if completed then
        Look.text(
            inner,
            `All of them. You have earned a title: {Discoveries.CollectionTitle}`,
            "Body",
            { size = 20, order = 4, color = Look.Light, align = middle, edged = true }
        )
    end
    Look.fade(card, 0, 0)
    Look.fade(card, 1, 0.5)

    task.delay(CARD_SECONDS, function()
        if generation ~= cardGeneration or card.Parent == nil then
            return
        end
        Look.fade(card, 0, 0.6)
        task.delay(0.7, function()
            if generation == cardGeneration then
                card:Destroy()
            end
        end)
    end)
end

-- Hides the Examine prompt on discoveries this player already has.
local function applyPrompts()
    local state = StateController.get()
    local found: Journal.Found = if state ~= nil and state.discoveries ~= nil then state.discoveries else {}
    for _, part in CollectionService:GetTagged("Discovery") do
        local id = part:GetAttribute("DiscoveryId")
        local prompt = part:FindFirstChild("DiscoveryPrompt")
        if prompt ~= nil and prompt:IsA("ProximityPrompt") and Discoveries.isDiscoveryId(id) then
            prompt.Enabled = not Journal.has(found, id :: Discoveries.DiscoveryId)
        end
    end
end

local function onAction(_name: string, inputState: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if inputState == Enum.UserInputState.Begin then
        JournalController.toggle()
    end
    return Enum.ContextActionResult.Pass
end

function JournalController.start(remotes: Folder)
    menu = Menu.new("Journal", tabs, contentOf)
    local cards = Instance.new("ScreenGui")
    cards.Name = "DiscoveryCard"
    cards.ResetOnSpawn = false
    cards.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    cards.DisplayOrder = 15
    cards.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    Screens.add(cards)
    UiScale.attach(cards)
    cardGui = cards

    ContextActionService:BindAction(ACTION, onAction, false, Enum.KeyCode.J, Enum.KeyCode.DPadUp)

    wearTitle = remotes:WaitForChild(Remotes.WearTitle) :: RemoteEvent
    wearBlade = remotes:WaitForChild(Remotes.WearBlade) :: RemoteEvent
    local discovered = remotes:WaitForChild(Remotes.Discovered) :: RemoteEvent
    discovered.OnClientEvent:Connect(function(id: unknown, xp: unknown, completed: unknown)
        if Discoveries.isDiscoveryId(id) and type(xp) == "number" then
            showFind(id :: Discoveries.DiscoveryId, xp, completed == true)
        end
    end)

    StateController.subscribe(function()
        applyPrompts()
        if menu ~= nil then
            menu.refresh()
        end
    end)
    -- With streaming on, discoveries and their prompts can arrive after the state.
    CollectionService:GetInstanceAddedSignal("Discovery"):Connect(function(instance: Instance)
        applyPrompts()
        instance.ChildAdded:Connect(applyPrompts)
    end)
    for _, instance in CollectionService:GetTagged("Discovery") do
        instance.ChildAdded:Connect(applyPrompts)
    end
end

return JournalController
