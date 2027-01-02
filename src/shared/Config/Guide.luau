--!strict

--[[
    The Restorer's Guide, a page of the Journal that the Camp's notice board opens too: controls
    and the basics, for players who forget. Plain data so it can be tested and edited easily.
]]

export type Control = { action: string, keyboard: string, gamepad: string, touch: string }
export type Section = { title: string, lines: { string } }
-- One page of the guide book: the controls table, or a section's lines.
export type Page = { title: string, controls: boolean, lines: { string } }

local Guide = {}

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
    table.freeze({ action = "Use / mine / pick up", keyboard = "E", gamepad = "X", touch = "Button in the middle" }),
    table.freeze({ action = "Scan", keyboard = "Q", gamepad = "Y", touch = "Scan button" }),
    table.freeze({ action = "Strike", keyboard = "Click or F", gamepad = "R2", touch = "Strike button" }),
    table.freeze({ action = "Weapon / pick", keyboard = "1 / 2", gamepad = "D-pad right", touch = "Swap button" }),
    table.freeze({ action = "Lock on", keyboard = "Middle click or Z", gamepad = "R3", touch = "Lock button" }),
    table.freeze({ action = "Journal", keyboard = "J", gamepad = "D-pad up", touch = "Journal button" }),
    table.freeze({ action = "Close a menu", keyboard = "Its key again", gamepad = "B", touch = "The cross" }),
}) :: { Control }

Guide.Sections = table.freeze({
    table.freeze({
        title = "How restoring works",
        lines = table.freeze({
            "Mine iron, copper and scrap by hand. Scan to find hidden energy crystals.",
            "Make parts at the Restorer's Forge in the Camp.",
            "Repair each part of a sleeping Colossus, then awaken it.",
            "The words in the top right corner say what comes next.",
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
        title = "Expeditions",
        lines = table.freeze({
            "Once the Groundskeeper is awake, the Salvager under the upturned boat in the Camp has three jobs for you. They change every day.",
            "Take one, do it, and go back to him for your pay.",
            "Lost pieces glint in the ground, and the scanner finds them.",
            "A pylon that can be mended sparks. Bring what it needs.",
            "A job you have taken can still be finished the day after.",
            "He also sells colours for your blade, for a lot of material. He has five others every Monday. The Journal keeps yours, under Looks.",
        }),
    }),
    table.freeze({
        title = "The Guardian's gift",
        lines = table.freeze({
            "Once the Guardian is awake, a light falls from his Core into the bowl at his feet, every day.",
            "Take what is in it whenever you like. If you miss a day, nothing is lost: the next gift is the one you would have had.",
        }),
    }),
    table.freeze({
        title = "The Buried Foundry",
        lines = table.freeze({
            "The stone in the Camp leads down to where the giants were made. It never stopped making machines. All you need is the Restorer's Blade, but level 8 is a good level to start with.",
            "Three rooms full of them, and then a boss: that is one floor. Each floor is harder than the last, and there is no end to them.",
            "No health comes back while you fight. A little does when a room is cleared, and more after a boss.",
            "After every room you choose one of three blessings. They are yours until the run ends.",
            "A boss you have beaten before comes back with a twist. Its name says which one.",
            "After a boss you can go back up by the light, or deeper through the open gate.",
            "Your best run is kept. If you fall, you wake at the stone and lose nothing.",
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

return table.freeze(Guide)
