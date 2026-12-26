--!strict

--[[
    The pylons of the Restorers' old network that the expedition "Restore the Network" mends
    (places: Shared/Config/Expeditions). They stand in the valley for everybody, broken and
    dark; whose have been mended is only seen on that player's own screen (client
    ExpeditionPylons).

    Each is a Model tagged "NetworkPylon" with Area and Spot attributes, its solid piece as the
    PrimaryPart and its light as a part named "Glow".

    Built last, because it looks for room: if something stands on a pylon's place, or a trail
    runs over it, it goes to the nearest free ground beside it.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Areas = require(ReplicatedStorage.Shared.World.Areas)
local Expeditions = require(ReplicatedStorage.Shared.Config.Expeditions)

local Build = require(script.Parent.Build)
local Kit = require(script.Parent.Kit)
local MeadowFinds = require(script.Parent.MeadowFinds)
local Palette = require(script.Parent.Palette)
local Trails = require(script.Parent.Trails)

local PROP = "VV_Valley_ConduitPylon_A"
local SCALE = 1.3
-- The room one needs, from a little over the ground (so that floors and kerbs don't count).
local ROOM = Vector3.new(10, 8, 10)
local OVER = 1.2
-- How far off to look for it, and in how many directions.
local ELSEWHERE, WAYS = { 5, 9, 13, 17 }, 12

local NetworkPylons = {}

local function isFree(at: Vector3, corridors: { Trails.Area }): boolean
    for _, corridor in corridors do
        local flat = Vector3.new(at.X - corridor.centre.X, 0, at.Z - corridor.centre.Z)
        if flat.Magnitude < corridor.radius + 3 then
            return false
        end
    end
    local params = OverlapParams.new()
    params.RespectCanCollide = true
    for _, part in workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.yAxis * (OVER + ROOM.Y / 2)), ROOM, params) do
        if not part:IsA("Terrain") then
            return false
        end
    end
    return true
end

local function findRoom(wanted: Vector3, corridors: { Trails.Area }): Vector3
    if isFree(wanted, corridors) then
        return wanted
    end
    for _, far in ELSEWHERE do
        for way = 0, WAYS - 1 do
            local angle = way * 2 * math.pi / WAYS
            local there = wanted + Vector3.new(math.sin(angle) * far, 0, math.cos(angle) * far)
            if isFree(there, corridors) then
                return there
            end
        end
    end
    warn(`[NetworkPylons] No room for a pylon near {wanted}: it stands there all the same.`)
    return wanted
end

local function pylon(ground: CFrame, model: Model)
    local solid = Kit.place(MeadowFinds.KitName, PROP, "Solid", ground, Vector3.one * SCALE, model)
    -- (A hair bigger, so that its faces never lie in the solid's faces: that flickers.)
    local glow = Kit.place(MeadowFinds.KitName, `{PROP}_Glow`, "Glow", ground, Vector3.one * SCALE * 1.01, model)
    if solid == nil then
        solid = Build.part("Solid", Vector3.new(6, 2, 5), ground * CFrame.new(0, 1, 0), Palette.StoneMid, model, {
            material = Enum.Material.Slate,
        })
        Build.part(
            "Mast",
            Vector3.new(1, 7, 1),
            ground * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.rad(12)),
            Palette.Ink,
            model,
            { material = Enum.Material.Metal }
        )
    end
    if glow == nil then
        glow = Build.part("Glow", Vector3.new(1.2, 1.6, 1.2), ground * CFrame.new(0, 3, 0), Palette.TealDeep, model)
    end
    if glow ~= nil then
        glow.Material = Enum.Material.Neon
        glow.Color = Palette.TealDeep
        glow.CastShadow = false
        glow.CanCollide = false
    end
    model.PrimaryPart = solid
end

function NetworkPylons.build(corridors: { Trails.Area }, parent: Instance)
    local folder = Build.folder("NetworkPylons", parent)
    for area: Areas.AreaId, set in Expeditions.pylons do
        for i, spot in set.spots do
            local at = findRoom(Vector3.new(set.x + spot.x, set.y, set.z + spot.z), corridors)
            local model = Instance.new("Model")
            model.Name = `VV_NetworkPylon_{area}_{i}`
            model:SetAttribute("Area", area)
            model:SetAttribute("Spot", i)
            -- A pylon reaches a player whole: its light belongs to it.
            model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
            pylon(CFrame.new(at) * CFrame.Angles(0, math.rad(i * 137 + set.x), 0), model)
            model.Parent = folder
            CollectionService:AddTag(model, "NetworkPylon")
        end
    end
end

return NetworkPylons
