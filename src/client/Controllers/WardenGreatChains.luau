--!strict

--[[
    The great chains that come out of the dark for the Warden as his second phase begins
    (WardenChange), on this screen only: each flies in from far off, takes hold of him,
    pulls tight, and in the end lets go and falls.
]]

local SkyParts = require(script.Parent.SkyParts)
local WardenLinks = require(script.Parent.WardenLinks)

-- One length of a great chain: as long as a man.
local LINK = 6.4
-- How far a chain hangs in the middle while it flies, and once it's tight.
local SAG_LOOSE, SAG_TIGHT = 34, 2.5
-- How far its head whips from side to side as it comes.
local WHIP = 9
local FALL = 60
local FAR = CFrame.new(0, -5000, 0)

local WardenGreatChains = {}

type Chain = { from: Vector3, links: { WardenLinks.Link }, phase: number }

export type Chains = { list: { Chain }, parts: { BasePart }, places: { CFrame } }

-- Gets a chain ready for each point in `from` (world), none of it seen yet. `reach` is
-- the furthest any of them will have to go.
function WardenGreatChains.build(from: { Vector3 }, reach: number, parent: Instance): Chains
    local made: Chains = { list = {}, parts = {}, places = {} }
    for index, start in from do
        -- A phone draws fewer of them.
        if SkyParts.share() < 1 and index > 4 then
            break
        end
        local links: { WardenLinks.Link } = {}
        for _ = 1, math.ceil(reach / LINK) do
            local link = WardenLinks.make(LINK * 1.12, parent)
            link.part.CastShadow = false
            link.part.CFrame = FAR
            table.insert(links, link)
            table.insert(made.parts, link.part)
        end
        table.insert(made.list, { from = start, links = links, phase = index * 1.9 })
    end
    return made
end

--[[
    Draws them: each runs to its hook (world), so much (`outs`, 0 to 1) of the way there so
    far, and pulled so tight (`tights`, 0 to 1). `loose` is how many seconds ago they let go
    of him (0 while they hold).
]]
function WardenGreatChains.draw(chains: Chains, hooks: { Vector3 }, outs: { number }, tights: { number }, loose: number)
    table.clear(chains.places)
    local drop = Vector3.new(0, -0.5 * FALL * loose * loose, 0)
    for index, chain in chains.list do
        local out, tight = outs[index], tights[index]
        local sag = SAG_LOOSE + (SAG_TIGHT - SAG_LOOSE) * tight
        local from, to = chain.from, hooks[index]
        local span = (to - from).Magnitude
        local side = (to - from):Cross(Vector3.yAxis)
        side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
        local function along(k: number): Vector3
            local whip = math.sin(k * 11 - out * 9 + chain.phase) * WHIP * k * (1 - tight) * (1 - out * 0.6)
            -- Once it's let go, the end that held him falls first.
            local fall = drop * (0.35 + 0.65 * k)
            return from:Lerp(to, k) - Vector3.new(0, sag * 4 * k * (1 - k), 0) + side * whip + fall
        end
        local count = math.max(1, math.min(#chain.links, math.ceil(span / LINK)))
        -- Counted from him, so that its links arrive with its head and none pop in there.
        local head = math.max(out, 0.001)
        for i, link in chain.links do
            local far, near = head - (i * LINK) / span, head - ((i - 1) * LINK) / span
            if i > count or out <= 0 or near <= 0 then
                table.insert(chains.places, FAR)
                continue
            end
            local a, b = along(math.max(far, 0)), along(near)
            local up = if math.abs((b - a).Unit.Y) > 0.97 then Vector3.xAxis else Vector3.yAxis
            -- Its own +Y runs along the chain; every other link is turned a quarter.
            local place = CFrame.lookAt((a + b) / 2, b, up)
                * CFrame.Angles(-math.pi / 2, 0, 0)
                * CFrame.Angles(0, if i % 2 == 0 then math.pi / 2 else 0, 0)
            table.insert(chains.places, place * link.turn)
        end
    end
    workspace:BulkMoveTo(chains.parts, chains.places, Enum.BulkMoveMode.FireCFrameChanged)
end

function WardenGreatChains.destroy(chains: Chains)
    for _, part in chains.parts do
        part:Destroy()
    end
    table.clear(chains.parts)
    table.clear(chains.list)
end

return WardenGreatChains
