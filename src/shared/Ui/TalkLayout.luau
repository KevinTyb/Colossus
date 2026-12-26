--!strict

--[[
    How a talk fits the bottom of the screen: the name, what they say, and under it the
    questions you can ask, in one column or two. Everything is in the screen's own units,
    before its UIScale. Pure maths, so it can be tested.
]]

local HudLayout = require("./HudLayout")

export type TalkLayout = {
    scale: number,
    -- What the size of every letter is multiplied by.
    letters: number,
    width: number,
    columns: number,
    rowHeight: number,
    -- The room for what they say, and for the questions under it.
    saidLines: number,
    saidHeight: number,
    askHeight: number,
    -- From the name plate down to the last question.
    height: number,
    -- How far the last question is from the bottom of the screen, clear of a scene's dark bar.
    foot: number,
}

local TalkLayout = {}

TalkLayout.PlateHeight = 40
TalkLayout.RuleHeight = 16
-- More questions than this in one column would cover the speaker; fewer still on a phone.
TalkLayout.MostRows = 6
TalkLayout.MostRowsSmall = 3
-- The dark bar of a scene at the bottom of the screen, as a share of its height (Cinematic).
TalkLayout.Bar = 0.11

-- `count` is how many lines you can choose from, with the farewell.
function TalkLayout.compute(width: number, height: number, count: number): TalkLayout
    local hud = HudLayout.compute(width, height)
    local W = width / hud.scale
    local letters = if hud.compact then 1.35 else 1
    local most = if hud.compact then TalkLayout.MostRowsSmall else TalkLayout.MostRows
    local columns = if count > most and not hud.portrait then 2 else 1
    local rowHeight = if hud.compact then 46 else 34
    local rows = math.ceil(count / columns)
    local wide = if hud.compact then 1040 else 820
    local across = math.min(W - 48, wide)
    -- The longest thing anyone says is about 1350 units long in a computer's letters.
    local saidLines = math.max(2, math.ceil(1350 * letters / across))
    local saidHeight = (saidLines * 28 + 12) * letters
    local askHeight = rows * rowHeight
    local plate = TalkLayout.PlateHeight * letters
    return {
        scale = hud.scale,
        letters = letters,
        width = across,
        columns = columns,
        rowHeight = rowHeight,
        saidLines = saidLines,
        saidHeight = saidHeight,
        askHeight = askHeight,
        height = plate + TalkLayout.RuleHeight + saidHeight + askHeight,
        foot = TalkLayout.Bar * height / hud.scale + (if hud.compact then 6 else 12),
    }
end

return table.freeze(TalkLayout)
