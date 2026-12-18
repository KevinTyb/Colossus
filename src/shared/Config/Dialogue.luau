--!strict

--[[
    What the valley's people (and giants) say when you talk to them.

    Each speaker has a greeting and two to four questions you can ask. Picking a
    question shows its answer; asked questions are greyed but can be asked again.
    `firstGreeting` replaces the greeting the first time you ever talk to them (the
    Groundskeeper's waking words). `requiresAwakened` hides the Talk prompt until that
    Colossus is awake for you.
]]

export type DialogueId = "Tinker" | "Groundskeeper"

export type Topic = {
    id: string,
    question: string,
    -- Shown one after another; tap to go on.
    answer: { string },
}

export type Speaker = {
    id: DialogueId,
    name: string,
    greeting: string,
    firstGreeting: { string }?,
    topics: { Topic },
    requiresAwakened: string?,
}

local Dialogue = {}

local speakers: { [DialogueId]: Speaker } = {
    Tinker = {
        id = "Tinker",
        name = "The Tinker",
        greeting = "Ah. A traveller who isn't a Scavenger. Rare, these days.",
        topics = {
            {
                id = "Place",
                question = "What happened to this place?",
                answer = {
                    "The Stilling, the old folk called it. One night every giant in the valley simply... stopped. Some of them mid-stride.",
                    "The Restorers spent a hundred years trying to wake them. Then, one morning, the Restorers stopped too.",
                },
            },
            {
                id = "Restorers",
                question = "Who were the Restorers?",
                answer = {
                    "Menders. Stone, brass and the old light. This camp was theirs, and the tools you'll find lying about.",
                    "They left their notes, their beds, their supper on the table. Not one word of where they went.",
                },
            },
            {
                id = "Shop",
                question = "What do you sell?",
                answer = {
                    "Nothing yet, friend. The road's been empty a long while.",
                    "Come back when the valley's breathing again. I'll have wares worth your ore.",
                },
            },
        },
    },
    Groundskeeper = {
        id = "Groundskeeper",
        name = "The Groundskeeper",
        greeting = "The garden remembers you, small mender.",
        firstGreeting = {
            "...The lantern. Someone has lit the lantern.",
            "How long was I gone? The roots have grown over my feet. The seedlings I planted are old trees.",
            "And you... you are no Restorer. Where are the others?",
        },
        requiresAwakened = "Groundskeeper",
        topics = {
            {
                id = "WhatHappened",
                question = "What happened to you?",
                answer = {
                    "I was tending the roots when the light went out of me. Not torn. Not broken. Taken.",
                    "As if one hand reached into every giant at once... and closed.",
                },
            },
            {
                id = "WhoDidThis",
                question = "Who did this?",
                answer = {
                    "I do not know. At the end the Restorers quarrelled over it. Some looked to the Archive. Some looked to the sky.",
                    "Then they stopped looking at all. Ask the stones, small mender. Stones remember longer than I do.",
                },
            },
            {
                id = "WhatNow",
                question = "What should I do now?",
                answer = {
                    "The Guardian sleeps in the Basin. He was the first of us, and the strongest.",
                    "If anything in this valley remembers what happened, it is him. Wake him, if you can.",
                },
            },
        },
    },
}

-- Every speaker id, in a fixed order.
local order: { DialogueId } = { "Tinker", "Groundskeeper" }
Dialogue.order = order

function Dialogue.isDialogueId(value: unknown): boolean
    return type(value) == "string" and speakers[value :: DialogueId] ~= nil
end

function Dialogue.get(id: DialogueId): Speaker
    local speaker = speakers[id]
    assert(speaker ~= nil, `Unknown dialogue id: {id}`)
    return speaker
end

return Dialogue
