--!strict

--[[
    Which expeditions there are for this player now (rules: Expeditions/ExpeditionBoard), for
    everything on this screen that shows it: the menu, the lines in the corner, the lost pieces,
    the pylons, and the Salvager himself.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ExpeditionBoard = require(Shared:WaitForChild("Expeditions"):WaitForChild("ExpeditionBoard"))
local Expeditions = require(Shared:WaitForChild("Config"):WaitForChild("Expeditions"))
local UiArt = require(Shared:WaitForChild("Config"):WaitForChild("UiArt"))

local StateController = require(script.Parent.StateController)

type TemplateId = Expeditions.TemplateId

local ICONS: { [TemplateId]: UiArt.SpriteName } = {
    Salvage = "IconMechanicalScrap",
    Purge = "IconBlade",
    Restore = "IconEnergyConduit",
}

local ExpeditionDay = {}

function ExpeditionDay.icon(id: TemplateId): UiArt.SpriteName
    return ICONS[id]
end

-- The day by the server's clock (and the Studio aid of server ExpeditionService).
function ExpeditionDay.today(): number
    local extra = workspace:GetAttribute("TestExpeditionDay")
    return ExpeditionBoard.dayAt(workspace:GetServerTimeNow(), if type(extra) == "number" then extra else 0)
end

-- "New jobs in 5 h 20 min".
function ExpeditionDay.next(): string
    local minutes = math.ceil(ExpeditionBoard.secondsLeft(workspace:GetServerTimeNow()) / 60)
    local hours = math.floor(minutes / 60)
    return if hours > 0 then `New jobs in {hours} h {minutes % 60} min` else `New jobs in {minutes} min`
end

function ExpeditionDay.isUnlocked(): boolean
    local state = StateController.get()
    return state ~= nil and ExpeditionBoard.isUnlocked(state.restoration)
end

-- What he has of this kind, or nil while there is nothing.
function ExpeditionDay.view(id: TemplateId): ExpeditionBoard.View?
    local state = StateController.get()
    if state == nil or not ExpeditionBoard.isUnlocked(state.restoration) then
        return nil
    end
    return ExpeditionBoard.view(state.expeditions, id, ExpeditionDay.today())
end

-- The jobs this player is on, or has to be paid for.
function ExpeditionDay.running(): { ExpeditionBoard.View }
    local views: { ExpeditionBoard.View } = {}
    for _, id: TemplateId in Expeditions.order do
        local view = ExpeditionDay.view(id)
        if view ~= nil and (view.status == "Taken" or view.status == "Ready") then
            table.insert(views, view)
        end
    end
    return views
end

-- Whether this piece or pylon is still to be done.
function ExpeditionDay.isOpen(id: TemplateId, spot: number): boolean
    local state = StateController.get()
    return state ~= nil
        and ExpeditionBoard.isUnlocked(state.restoration)
        and ExpeditionBoard.isOpen(state.expeditions, id, spot, ExpeditionDay.today())
end

return ExpeditionDay
