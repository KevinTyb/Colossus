--!strict

--[[
    A panel that "peeks": it opens for a few seconds, then folds to a small tab.
    It opens again when its content changes (a new key, such as a new objective)
    or when the player taps it. Pure timing logic so it can be tested; the HUD
    passes in the clock.
]]

export type Peek = {
    holdSeconds: number,
    expanded: boolean,
    openedAt: number,
    key: string?,
}

local PanelPeek = {}

-- How long a panel stays open on small screens before folding away.
PanelPeek.DefaultHoldSeconds = 6

function PanelPeek.new(holdSeconds: number?): Peek
    return {
        holdSeconds = holdSeconds or PanelPeek.DefaultHoldSeconds,
        expanded = true,
        openedAt = 0,
        key = nil,
    }
end

-- Opens the panel now and restarts its timer.
function PanelPeek.open(peek: Peek, now: number)
    peek.expanded = true
    peek.openedAt = now
end
local open = PanelPeek.open

-- Call with the content's key whenever it renders. Returns true when the key is new
-- and the panel opened because of it.
function PanelPeek.setKey(peek: Peek, key: string, now: number): boolean
    if peek.key == key then
        return false
    end
    peek.key = key
    open(peek, now)
    return true
end

-- The player tapped the panel: open a folded panel, or fold an open one.
function PanelPeek.toggle(peek: Peek, now: number)
    if peek.expanded then
        peek.expanded = false
    else
        open(peek, now)
    end
end

-- Folds the panel once it has been open for the hold time. Returns true if it folded.
function PanelPeek.update(peek: Peek, now: number): boolean
    if peek.expanded and now - peek.openedAt >= peek.holdSeconds then
        peek.expanded = false
        return true
    end
    return false
end

return PanelPeek
