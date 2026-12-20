--!strict

--[[
    The Restorer's Guide shown at the Camp notice board: controls and the basics,
    for players who forget. Plain data so it can be tested and edited easily.
]]

export type Control = { action: string, keyboard: string, gamepad: string, touch: string }
export type Section = { title: string, lines: { string } }
-- One page of the guide book: the controls table, or a section's lines.
export type Page = { title: string, controls: boolean, lines: { string } }

local Guide = {}

Guide.Title = "Restorer's Guide"
Guide.Subtitle = "Pinned to the Camp notice board"

Guide.Controls = table.freeze({
    table.freeze({ action = "Move", keyboard = "W A S D", gamepad = "Left stick", touch = "Thumbstick" }),
    table.freeze({ action = "Jump", keyboard = "Space", gamepad = "A", touch = "Jump button" }),
    table.freeze({
        action = "Sprint",
        keyboard = "Hold Left Shift",
        gamepad = "Left stick click",
        touch = "Sprint button",
    }),
    table.freeze({
        action = "Dash (from level 5)",
        keyboard = "Double-tap Left Shift",
        gamepad = "Double-click left stick",
        touch = "Double-tap Sprint",
    }),
    table.freeze({
        action = "Double jump (level 10)",
        keyboard = "Space in mid-air",
        gamepad = "A in mid-air",
        touch = "Jump in mid-air",
    }),
    table.freeze({ action = "Use / mine / pick up", keyboard = "E", gamepad = "X", touch = "Tap the prompt" }),
    table.freeze({ action = "Scan", keyboard = "Q", gamepad = "Y", touch = "Scan button" }),
    table.freeze({ action = "Strike", keyboard = "Click or F", gamepad = "R2", touch = "Strike button" }),
    table.freeze({ action = "Weapon / pick", keyboard = "1 / 2", gamepad = "D-pad right", touch = "Swap button" }),
    table.freeze({ action = "Lock on", keyboard = "Middle click or Z", gamepad = "R3", touch = "Lock button" }),
    table.freeze({ action = "Journal", keyboard = "J", gamepad = "D-pad up", touch = "Journal button" }),
    table.freeze({ action = "Close a panel", keyboard = "Esc", gamepad = "B", touch = "X button" }),
}) :: { Control }

Guide.Sections = table.freeze({
    table.freeze({
        title = "How restoring works",
        lines = table.freeze({
            "Mine iron, copper and scrap by hand. Scan to find hidden energy crystals.",
            "Craft parts at the workbench in the Camp.",
            "Repair each part of a sleeping Colossus, then awaken it.",
            "Follow the objective in the top-right corner if you're unsure what's next.",
        }),
    }),
    table.freeze({
        title = "Exploring",
        lines = table.freeze({
            "Every area has a level range. Its name shows when you enter it.",
            "Some ways are blocked until you carry a strong enough blade. Try striking what's in the way.",
            "Ten hidden discoveries are scattered around the valley. The scanner marks them in gold.",
            "Examine a discovery to add it to your Journal. Find them all for a title.",
            "The glowing pools in the Caverns heal you quickly, even mid-fight.",
        }),
    }),
    table.freeze({
        title = "Good to know",
        lines = table.freeze({
            "Your progress saves automatically.",
            "Machines in the Quarry fight back. Watch for their core flaring white, then step away.",
            "The level above a machine shows how tough it is: green is easy, white is even, red is dangerous.",
            "If you're knocked out you wake at the Camp and keep everything.",
            "Restoring a Colossus is personal: each player repairs their own.",
            "Be kind to other Restorers. Exploiting or harassing gets you removed.",
        }),
    }),
}) :: { Section }

-- The book: controls on the first page, then one page per section.
local pages: { Page } = { table.freeze({ title = "Controls", controls = true, lines = table.freeze({}) }) :: Page }
for _, section in Guide.Sections do
    table.insert(pages, table.freeze({ title = section.title, controls = false, lines = section.lines }) :: Page)
end
Guide.Pages = table.freeze(pages)

-- The page after turning `delta` pages from `page`, staying inside the book.
function Guide.turn(page: number, delta: number): number
    return math.clamp(page + delta, 1, #Guide.Pages)
end

return table.freeze(Guide)
