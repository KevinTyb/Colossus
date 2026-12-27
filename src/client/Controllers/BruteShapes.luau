--!strict

--[[
    What the shapes of all big bosses have in common (KingShapes, GlaiveShapes, ShieldShapes): a
    shape is a table of numbers, each move goes from one to the next, and between a tell, a blow
    and picking itself up again nothing jumps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BruteFight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Combat"):WaitForChild("BruteFight"))

export type Key = { [string]: number }

-- One boss's moves: its shape when it does nothing, what it draws back to before a step, and how
-- it looks `k` of the way through the blow.
export type Moves = {
    fight: BruteFight.Fight,
    ready: Key,
    wind: (id: string, index: number, step: BruteFight.Step) -> Key,
    strike: (id: string, index: number, step: BruteFight.Step, k: number) -> Key,
    -- A tell is drawn back this far into it, and it lies there this long before it gets up (shares).
    winds: number,
    lies: number,
}

local BruteShapes = {}

-- `from` with some of its numbers changed.
function BruteShapes.key(from: Key, changes: Key): Key
    local made = table.clone(from)
    for name, value in changes do
        assert(made[name] ~= nil, name)
        made[name] = value
    end
    return table.freeze(made)
end

function BruteShapes.mix(a: Key, b: Key, k: number): Key
    local made: Key = {}
    for name, value in a do
        made[name] = value + (b[name] - value) * k
    end
    return made
end

-- Slow, fast, slow.
function BruteShapes.smooth(k: number): number
    local x = math.clamp(k, 0, 1)
    return x * x * (3 - 2 * x)
end

-- Its shape `k` (0 to 1) of the way through a stage of a step.
function BruteShapes.at(moves: Moves, id: string, index: number, stage: string, k: number): Key
    local step = BruteFight.stepOf(moves.fight, id, index)
    if step == nil then
        return moves.ready
    end
    if stage == "Tell" then
        -- (From where the last blow left it.)
        local before = BruteFight.stepOf(moves.fight, id, index - 1)
        local from = if before ~= nil then moves.strike(id, index - 1, before, 1) else moves.ready
        return BruteShapes.mix(from, moves.wind(id, index, step), BruteShapes.smooth(k / moves.winds))
    elseif stage == "Strike" then
        return moves.strike(id, index, step, k)
    end
    local up = BruteShapes.smooth((k - moves.lies) / (1 - moves.lies))
    return BruteShapes.mix(moves.strike(id, index, step, 1), moves.ready, up)
end

return BruteShapes
