--!strict

--[[
    Crafting at workbenches.

    A workbench is a BasePart tagged "Workbench". The server gives it a "Craft" prompt;
    the client opens the crafting panel when that prompt is triggered and sends
    CraftRequest with a recipe id. The server checks everything again: that the id is
    a real recipe, that the player stands at a workbench, their level and their items.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Crafting = require(Shared.Crafting.Crafting)
local Gauntlets = require(Shared.Config.Gauntlets)
local Items = require(Shared.Config.Items)
local Progression = require(Shared.Progression.Progression)
local Recipes = require(Shared.Config.Recipes)
local Remotes = require(Shared.Net.Remotes)

local GauntletService = require(script.Parent.GauntletService)
local Net = require(script.Parent.Net)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Proximity = require(script.Parent.Proximity)

local TAG = "Workbench"
local PROMPT_NAME = "CraftPrompt"
-- A little more than the prompt's range, so a player who steps back slightly can still craft.
local CRAFT_DISTANCE = 20
local PROMPT_DISTANCE = 12
-- Fastest a player can send craft requests. Honest clicks are far slower than this.
local MIN_SECONDS_BETWEEN_REQUESTS = 0.2

local CraftingService = {}

local benches: { [BasePart]: boolean } = {}
local lastRequest: { [Player]: number } = {}

local function nearBench(player: Player): boolean
    for bench in benches do
        if bench.Parent ~= nil and Proximity.distanceTo(player, bench) <= CRAFT_DISTANCE then
            return true
        end
    end
    return false
end

local function onCraftRequest(player: Player, recipeId: unknown)
    local now = os.clock()
    local last = lastRequest[player]
    if last ~= nil and now - last < MIN_SECONDS_BETWEEN_REQUESTS then
        return
    end
    lastRequest[player] = now

    local data = PlayerDataService.getData(player)
    if data == nil or not Recipes.isRecipeId(recipeId) or not nearBench(player) then
        return
    end
    local recipe = Recipes.get(recipeId :: Recipes.RecipeId)
    local level = Progression.levelForXp(data.Xp)
    local capacity = PlayerDataService.getCapacity(player)

    local ok, reason = Crafting.craft(data.Inventory, level, recipe.id, capacity, data.GauntletTier)
    local output: Items.ItemId? = recipe.output
    if ok and recipe.weaponTier ~= nil then
        -- A reforged weapon: the new tier, in the hand at once.
        data.GauntletTier = math.max(data.GauntletTier, recipe.weaponTier)
        GauntletService.hold(player, "Weapon")
        GauntletService.refresh(player)
        local name = Gauntlets.get(data.GauntletTier).displayName
        PlayerDataService.notify(player, `Your blade is reforged: the {name}!`, "Success")
        ProgressionService.award(player, data, recipe.xp)
        PlayerDataService.replicate(player)
    elseif ok and output ~= nil then
        PlayerDataService.notify(player, `Crafted {recipe.outputAmount} {Items.get(output).displayName}`, "Success")
        ProgressionService.award(player, data, recipe.xp)
        PlayerDataService.replicate(player)
    elseif reason == "LevelTooLow" then
        PlayerDataService.notify(player, `{recipe.displayName} unlocks at level {recipe.unlockLevel}`, "Warning")
    elseif reason == "NotEnough" then
        PlayerDataService.notify(player, `Needs {Recipes.describeCost(recipe)}`, "Warning")
    elseif reason == "Full" and output ~= nil then
        PlayerDataService.notify(player, `Your {Items.get(output).displayName} storage is full`, "Warning")
    elseif reason == "AlreadyOwned" then
        PlayerDataService.notify(player, `You already carry the {recipe.displayName}`, "Info")
    elseif reason == "NeedsWeapon" then
        PlayerDataService.notify(player, "Reforging needs the Restorer's Blade first", "Warning")
    end
end

local function setUpBench(instance: Instance)
    if not instance:IsA("BasePart") or benches[instance] then
        return
    end
    benches[instance] = true
    local prompt = Proximity.createPrompt(instance, "Craft", "Workbench", 0, PROMPT_DISTANCE)
    prompt.Name = PROMPT_NAME
    instance.AncestryChanged:Connect(function()
        if instance.Parent == nil then
            benches[instance] = nil
        end
    end)
end

function CraftingService.start()
    for _, instance in CollectionService:GetTagged(TAG) do
        setUpBench(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUpBench)
    Net.event(Remotes.CraftRequest).OnServerEvent:Connect(onCraftRequest)
    Players.PlayerRemoving:Connect(function(player: Player)
        lastRequest[player] = nil
    end)
end

return CraftingService
