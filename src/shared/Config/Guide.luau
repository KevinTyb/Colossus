--!strict

--[[
    The Restorer's Guide shown at the Camp notice board: controls and the basics,
    for players who forget. Plain data so it can be tested and edited easily.
]]

export type Control = { action: string, keyboard: string, gamepad: string, touch: string }
export type Section = { title: string, lines: { string } }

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
    table.freeze({ action = "Use / mine / pick up", keyboard = "E", gamepad = "X", touch = "Tap the prompt" }),
    table.freeze({ action = "Scan", keyboard = "Q", gamepad = "Y", touch = "Scan button" }),
    table.freeze({ action = "Strike", keyboard = "Click or F", gamepad = "R2", touch = "Strike button" }),
    table.freeze({ action = "Close a panel", keyboard = "Esc", gamepad = "B", touch = "X button" }),
}) :: { Control }

Guide.Sections = table.freeze({
    table.freeze({
        title = "How restoring works",
        lines = table.freeze({
            "Mine iron, copper and scrap with your gauntlet. Scan to find hidden energy crystals.",
            "Craft parts at the workbench in the Camp.",
            "Repair each part of a sleeping Colossus, then awaken it.",
            "Follow the objective in the top-right corner if you're unsure what's next.",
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

return table.freeze(Guide)
