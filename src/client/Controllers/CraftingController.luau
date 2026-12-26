--!strict

--[[
    The Forge, opened from its "Craft" prompt: everything it can make on the left, and what the
    chosen thing is, takes and needs on the right (Menu).

    It only shows what the server last sent and asks the server to craft. The server checks the
    recipe, the player's level, their items and that they stand at the Forge, then sends the new
    state.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local ForgeStatus = require(Shared:WaitForChild("Ui"):WaitForChild("ForgeStatus"))
local ItemNotes = require(Config:WaitForChild("ItemNotes"))
local Items = require(Config:WaitForChild("Items"))
local Progression = require(Shared:WaitForChild("Progression"):WaitForChild("Progression"))
local Recipes = require(Config:WaitForChild("Recipes"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Satchel = require(Shared:WaitForChild("Ui"):WaitForChild("Satchel"))
local UiArt = require(Config:WaitForChild("UiArt"))

local Look = require(script.Parent.Look)
local Menu = require(script.Parent.Menu)
local StateController = require(script.Parent.StateController)

local PROMPT_NAME = "CraftPrompt"
-- The menu closes when the player walks further than this from the Forge.
local CLOSE_DISTANCE = 22
local CLICK_COOLDOWN = 0.25

local CraftingController = {}

local openBench: BasePart? = nil
local craftRequest: RemoteEvent? = nil
local lastClick = 0

local NOTE_COLOURS: { [ForgeStatus.Kind]: Color3 } = {
    Ready = Look.Light,
    Short = Look.Quiet,
    Locked = Look.Quiet,
    Owned = Look.Brass,
    Full = Look.Bad,
}

local function statusOf(recipe: Recipes.RecipeDefinition, state: Remotes.StateSnapshot): ForgeStatus.Status
    local level = Progression.levelForXp(state.xp)
    return ForgeStatus.of(recipe, state.inventory, level, state.capacity, state.gauntletTier)
end

local function iconOf(recipe: Recipes.RecipeDefinition): UiArt.SpriteName
    local output: Items.ItemId? = recipe.output
    local icon: UiArt.SpriteName? = if output ~= nil then UiArt.iconOf(output) else nil
    return icon or "IconBlade"
end

local function craft(id: Recipes.RecipeId)
    local now = os.clock()
    if craftRequest ~= nil and now - lastClick >= CLICK_COOLDOWN then
        lastClick = now
        craftRequest:FireServer(id)
    end
end

local function writeRecipe(id: string, paper: Menu.Paper)
    local state = StateController.get()
    if state == nil then
        return
    end
    local recipe = Recipes.get(id :: Recipes.RecipeId)
    local output: Items.ItemId? = recipe.output
    local under = "For the blade in your hand"
    if output ~= nil then
        under = `You have {state.inventory[output] or 0} of {state.capacity}`
    end
    paper.portrait(iconOf(recipe), recipe.displayName, under)
    paper.rule()
    for _, need in ForgeStatus.needs(recipe, state.inventory) do
        local icon: UiArt.SpriteName? = UiArt.iconOf(need.id)
        local color = if need.have >= need.need then Look.Light else Look.Bad
        local yours = if need.have > 0 then `of your {need.have}` else "you have none"
        paper.line(
            icon or "Gem",
            Items.get(need.id).displayName,
            `<font color="#{color:ToHex()}">{need.need}</font>{if need.have > 0 then " " else ", "}{yours}`,
            Look.Quiet
        )
    end
    if output == nil then
        paper.body(recipe.note or "")
        return
    end
    paper.body(ItemNotes.of(output))
    local uses = string.gsub(table.concat(Satchel.usesOf(output), ", "), "The ", "the ")
    paper.quiet(`Good for {uses}`)
end

local function writeButton(id: string, paper: Menu.Paper)
    local state = StateController.get()
    if state == nil then
        return
    end
    local recipe = Recipes.get(id :: Recipes.RecipeId)
    local isBlade = recipe.weaponTier ~= nil
    local status = statusOf(recipe, state)
    if status.kind == "Ready" then
        paper.button(if isBlade then "Reforge it" else "Make it", "Go", function()
            craft(recipe.id)
        end)
        return
    end
    paper.button(ForgeStatus.inTheWay(recipe, status), "Stone", nil)
end

local function content(_tab: string): Menu.Content
    local rows: { Menu.Row } = { { name = "The Restorer's Forge", isTitle = true } }
    local state = StateController.get()
    if state ~= nil then
        for _, tab in Recipes.tabs do
            table.insert(rows, { name = tab.title })
            for _, recipe in Recipes.onTab(tab.id) do
                local status = statusOf(recipe, state)
                table.insert(rows, {
                    id = recipe.id :: string,
                    name = recipe.displayName,
                    icon = iconOf(recipe),
                    note = status.text,
                    noteColor = NOTE_COLOURS[status.kind],
                    isDim = status.kind == "Locked",
                })
            end
        end
    end
    return { rows = rows, write = writeRecipe, foot = writeButton }
end

local function tabs(): { Menu.Tab }
    return { { id = "Forge", name = "Forge", icon = "IconAncientAlloy" } }
end

local function characterDistance(part: BasePart): number
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
    if root == nil or not root:IsA("BasePart") then
        return math.huge
    end
    return (part:GetClosestPointOnSurface(root.Position) - root.Position).Magnitude
end

function CraftingController.start(remotes: Folder)
    local forge = Menu.new("Forge", tabs, content)
    craftRequest = remotes:WaitForChild(Remotes.CraftRequest) :: RemoteEvent

    ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
        local bench = prompt.Parent
        if prompt.Name == PROMPT_NAME and bench ~= nil and bench:IsA("BasePart") then
            openBench = bench
            forge.open()
        end
    end)
    StateController.subscribe(function()
        forge.refresh()
    end)

    -- Close when the player walks away or the Forge disappears.
    local elapsed = 0
    RunService.Heartbeat:Connect(function(dt: number)
        elapsed += dt
        local bench = openBench
        if bench == nil or elapsed < 0.25 then
            return
        end
        elapsed = 0
        if not forge.isOpen() then
            openBench = nil
        elseif bench.Parent == nil or characterDistance(bench) > CLOSE_DISTANCE then
            openBench = nil
            forge.close()
        end
    end)
end

return CraftingController
