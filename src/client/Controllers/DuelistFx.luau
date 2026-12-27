--!strict

--[[
    The cracks that run through the floor under the swordswoman while she hangs over you
    (DuelistActor). What her blows leave in the air is DuelistBlows.
]]

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local WARNING = Color3.fromHex("#FF9A3C")
local LIGHT = Color3.fromHex("#FFF1C9")
-- The cracks of a mark: how many, and how wide.
local CRACKS, CRACK_WIDE = 13, 0.5
-- How long they burn once she is down (seconds).
local BURNS = 0.9

export type Mark = { parts: { Part }, turns: { number }, long: { number }, radius: number }

local DuelistFx = {}

-- Cracks out from the point she will come down on, as far as the blow reaches.
function DuelistFx.mark(radius: number): Mark
    local mark: Mark = { parts = {}, turns = {}, long = {}, radius = radius }
    for i = 1, CRACKS do
        local part = Instance.new("Part")
        part.Name = "DuelistMark"
        part.Anchored = true
        part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
        part.Material = Enum.Material.Neon
        part.Color = WARNING
        part.Transparency = 0.5
        part.Size = Vector3.new(CRACK_WIDE, 0.08, 1)
        part.Parent = workspace
        mark.parts[i] = part
        mark.turns[i] = (i + math.random() * 0.55 - 0.27) / CRACKS * math.pi * 2
        -- (Every one of them ends where it is safe, or just short of it.)
        mark.long[i] = 0.86 + 0.14 * math.random()
    end
    return mark
end

-- The mark at `at`, `k` (0 to 1) of the way to the blow. `isSet`: it won't move any more.
function DuelistFx.moveMark(mark: Mark, at: Vector3, k: number, isSet: boolean)
    for i, part in mark.parts do
        local out = mark.radius * mark.long[i] * (0.35 + 0.65 * math.clamp(k * 1.6, 0, 1))
        part.Size = Vector3.new(CRACK_WIDE * (if isSet then 1.7 else 1), 0.08, out)
        part.CFrame = CFrame.new(at + Vector3.yAxis * 0.06)
            * CFrame.Angles(0, mark.turns[i], 0)
            * CFrame.new(0, 0.002 * i, -out / 2)
        part.Transparency = if isSet then 0.1 else 0.55
    end
end

function DuelistFx.endMark(mark: Mark)
    for _, part in mark.parts do
        TweenService:Create(part, TweenInfo.new(0.3), { Transparency = 1 }):Play()
        Debris:AddItem(part, 0.35)
    end
end

-- She has come down on it: they burn white, and go out slowly.
function DuelistFx.burnMark(mark: Mark)
    for _, part in mark.parts do
        part.Color = LIGHT
        part.Transparency = 0
        local info = TweenInfo.new(BURNS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        TweenService:Create(part, info, { Transparency = 1, Color = WARNING }):Play()
        Debris:AddItem(part, BURNS + 0.1)
    end
end

return DuelistFx
