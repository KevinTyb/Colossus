--!strict

--[[
    What the valley's people (and giants) say when you talk to them.

    Each speaker has a greeting and two to four questions you can ask. Picking a
    question shows its answer; asked questions are greyed but can be asked again.
    `firstGreeting` replaces the greeting the first time you ever talk to them (the
    Groundskeeper's waking words). `requiresAwakened` hides the Talk prompt until that
    Colossus is awake for you.

    A topic with `requires` only shows once the player meets it: a weapon tier
    (`minTier`, 2 = they carry the Restorer's Blade) and/or a flag (`flag`). A speaker's
    `laterGreetings` replace the greeting once their `requires` is met (the last met wins).
]]

local PlayerFlags = require("./PlayerFlags")
local QuestItems = require("./QuestItems")

export type DialogueId = "Tinker" | "Groundskeeper" | "Salvager"

export type Requirement = { minTier: number?, flag: PlayerFlags.FlagId? }

export type Topic = {
    id: string,
    question: string,
    -- Shown one after another; tap to go on.
    answer: { string },
    requires: Requirement?,
    -- Not asked any more once this has happened.
    ends: PlayerFlags.FlagId?,
    -- What you hold up to them while they answer.
    shows: QuestItems.QuestItemId?,
}

export type LaterGreeting = { requires: Requirement, text: string }

export type Speaker = {
    id: DialogueId,
    name: string,
    greeting: string,
    firstGreeting: { string }?,
    laterGreetings: { LaterGreeting }?,
    topics: { Topic },
    requiresAwakened: string?,
}

local Dialogue = {}

local speakers: { [DialogueId]: Speaker } = {
    Tinker = {
        id = "Tinker",
        name = "The Tinker",
        greeting = "Ah. A traveller who isn't a Scavenger. Rare, these days.",
        laterGreetings = {
            {
                requires = { minTier = 2 } :: Requirement,
                text = "Back again, and still carrying that blade. I can't stop looking at it.",
            },
            {
                requires = { flag = "SeenBladeAwakening" } :: Requirement,
                text = "...Stand there a moment. Let me look at you. No. Let me look at it.",
            },
            {
                requires = { flag = "GuardianAwakened" } :: Requirement,
                text = "You felt that? The whole valley did. Every lamp in the Camp lit itself at once.",
            },
            {
                requires = { flag = "WardenHeadTaken" } :: Requirement,
                text = "The storm over the temple has gone. First clear sky I've seen up there. What's that you're carrying?",
            },
            {
                requires = { flag = "EchoAwake" } :: Requirement,
                text = "Morning. There's an owl on your shoulder, friend. It's ticking.",
            },
        },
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
            {
                id = "Relic",
                question = "The Groundskeeper gave me this blade.",
                requires = { minTier = 2 } :: Requirement,
                -- (By then they have read who left it there.)
                ends = "WritingLetter" :: PlayerFlags.FlagId,
                answer = {
                    "Gave it to you? Put it in your hand, of his own will? Let me see. Gently, now.",
                    "That's a Restorer's Blade. A real one. I've only ever seen them drawn in the margins of their notes.",
                    "They say the Restorers made the blades from the giants' own light. Mind where you point it, friend.",
                },
            },
            {
                id = "Chosen",
                question = "Why are you staring at me?",
                requires = { flag = "SeenBladeAwakening" } :: Requirement,
                answer = {
                    "Because the old songs had a verse nobody liked to sing. About the dark that closed the hand.",
                    '"And the dark shall go into the blade, and the blade shall not break, and the one who holds it shall mend what was stilled."',
                    "I always took it for a drinking song. Your blade is black at the heart now, and it hasn't broken.",
                    "I don't know what you are. But I'd stand a little straighter, if I were you.",
                },
            },
            {
                id = "Gate",
                question = "The Guardian pointed at your gate.",
                requires = { flag = "GuardianAwakened" } :: Requirement,
                answer = {
                    "A hundred years I've kept my stall beside that ring, and it never so much as hummed. Now it shows sand.",
                    "Sand, and something buried in it. Bigger than he is.",
                    "The Restorers' notes speak of a desert past the gate. The Shattered Desert, they called it. Not one of them wrote down why.",
                    "It won't let anyone through yet. I tried. I'd thank you not to tell anyone that I tried.",
                },
            },
            {
                id = "WardensHead",
                question = "This was the Warden.",
                requires = { flag = "WardenHeadTaken" } :: Requirement,
                shows = "WardensHead",
                answer = {
                    "Put that down. No. Hold it up. Turn it to the light. ...Oh.",
                    "See the stitching, along the hem of the hood? Three over, one under. That's a Restorer's robe. They sewed their own.",
                    "All my life he was the thing at the top of the stair. And there's only a man in here. He looks tired.",
                    "Nobody wakes up a Warden, friend. Somebody told him to stand at that door. I'd like to know who never came back to tell him he could stop.",
                },
            },
            {
                id = "Echo",
                question = "This is Echo.",
                requires = { flag = "EchoAwake" } :: Requirement,
                answer = {
                    "Well. Hello, little one. Who mended you? That's a spoon handle in your wing. That's half a kettle.",
                    "Somebody loved you very much, and wasn't much of a smith.",
                    "There's a bird drawn on the last page of every notebook they left. I always thought somebody was bored.",
                    "...It's humming. I know that one. My grandmother sang it to the pots. She never would say where she had it from.",
                },
            },
            {
                id = "Letter",
                question = "The last Restorer left a letter.",
                requires = { flag = "WritingLetter" } :: Requirement,
                answer = {
                    "Read it to me. Slowly, now. My eyes aren't what they were.",
                    "...\"I am sorry about the spoon.\" Ha. All my life I've wondered who they were, and she's sorry about the spoon.",
                    "When my people first came down this road, there was soup on the stove. My grandmother always swore that it was warm.",
                    "North, then. I'll oil the hinges on that gate. If it has hinges. You never know who might want to come home.",
                },
            },
        },
    },
    Groundskeeper = {
        id = "Groundskeeper",
        name = "The Groundskeeper",
        greeting = "The garden remembers you, small mender.",
        laterGreetings = {
            {
                requires = { flag = "SeenBladeAwakening" } :: Requirement,
                text = "...So. It chose you. I felt it in the roots, the moment it happened.",
            },
            {
                requires = { flag = "GuardianAwakened" } :: Requirement,
                text = "He is awake. I heard him in the roots, like thunder a long way under the ground.",
            },
            {
                requires = { flag = "WardenHeadTaken" } :: Requirement,
                text = "You smell of rain and old stone, small mender. You have been to the top of the temple.",
            },
            {
                requires = { flag = "EchoAwake" } :: Requirement,
                text = "Hush. ...There. Those are the wings I heard.",
            },
        },
        firstGreeting = {
            "...The lantern. Someone has lit the lantern.",
            "How long was I gone? The roots have grown over my feet. The seedlings I planted are old trees.",
            "And you... you are no Restorer. Where are the others?",
            "No matter. Your hands woke me, and they should not be empty. Take this. It was left in my keeping.",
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
                ends = "GuardianAwakened" :: PlayerFlags.FlagId,
                answer = {
                    "The Guardian sleeps in the Basin. He was the first of us, and the strongest.",
                    "If anything in this valley remembers what happened, it is him. Wake him, if you can.",
                },
            },
            {
                id = "Blade",
                question = "Why give me this blade?",
                requires = { minTier = 2 } :: Requirement,
                answer = {
                    "It was the last Restorer's. She left it at my feet the night before she went, and told me to keep it for whoever came.",
                    "It drinks the old light. The more you mend, the more it remembers how to shine.",
                },
            },
            {
                id = "Darkness",
                question = "My blade has turned dark.",
                requires = { flag = "SeenBladeAwakening" } :: Requirement,
                answer = {
                    "Not turned. Filled. That darkness is what closed the hand round our hearts. A sliver of it, at least.",
                    "Every blade before yours broke when the dark touched it. Yours drank it in, and still burns.",
                    "The Restorers waited a hundred years for one who could carry both. They stopped waiting too soon.",
                    "Go to the Guardian, chosen one. He will know you now.",
                },
            },
            {
                id = "GuardianAwake",
                question = "The Guardian is awake.",
                requires = { flag = "GuardianAwakened" } :: Requirement,
                answer = {
                    "He was the first of us to fall still. And the last to stop fighting it.",
                    "If he points north, then north is where the hand that closed came from. Or where it went.",
                    "Go carefully, small mender. Something at the top of the temple felt him wake as well.",
                },
            },
            {
                id = "WardensHead",
                question = "Do you know this face?",
                requires = { flag = "WardenHeadTaken" } :: Requirement,
                shows = "WardensHead",
                answer = {
                    "...I know him. He used to sit with me in the evenings, when the lanterns were lit.",
                    "He asked me once if a light is afraid of going out. I had no answer. I had never thought to be afraid.",
                    "They set him to watch the hand, so that the rest of them could sleep. When it closed, it closed on him first.",
                    "What you fought was only what it left. Let him rest now. He has been awake for so very long.",
                    "And listen, small mender. Something little got out when he fell. I heard wings, up by the temple. They were not his.",
                },
            },
            {
                id = "Echo",
                question = "This is Echo.",
                requires = { flag = "EchoAwake" } :: Requirement,
                answer = {
                    "I know it. It used to ride on her shoulder. The last of them, whose blade you carry.",
                    "The night she left the blade at my feet, her shoulder was empty. I saw that. I did not ask.",
                    "She wound it every evening, and it sang, and she hummed along. Never quite the right notes.",
                    "See how it tips its head at you. It did that with her. It is waiting for you to say something kind.",
                },
            },
            {
                id = "Letter",
                question = "I found her letter.",
                requires = { flag = "WritingLetter" } :: Requirement,
                answer = {
                    "So she did go after them. I thought as much. She never could leave a thing half mended.",
                    "She told me about the weather, that last night. All of it, the wind and the clouds. She thought that I could not hear.",
                    "I heard every word, small mender. I could not lift so much as a leaf to say so.",
                    "If she went north, then somewhere past that gate there was once somebody who knew how to mend an owl. I would like to believe that there still is.",
                },
            },
        },
    },
    -- He hands out the expeditions, under his boat in the Camp. (What he calls out as you come
    -- and go is in Config/Salvager.)
    Salvager = {
        id = "Salvager",
        name = "The Salvager",
        greeting = "Mind the anchor. There's no work today. I send nobody out while the Grove's asleep.",
        laterGreetings = {
            {
                -- (The Groundskeeper gave them the blade: he is awake.)
                requires = { minTier = 2 } :: Requirement,
                text = "There you are. The Grove's awake, the paths are open, and I've three jobs and two bad knees.",
            },
            {
                requires = { flag = "GuardianAwakened" } :: Requirement,
                text = "Put your hand on the hull. Go on. Feel that? She's humming. She hasn't stopped since he woke.",
            },
            {
                requires = { flag = "EchoAwake" } :: Requirement,
                text = "That bird's been at my shelves again. I don't mind. It put everything back in order of size.",
            },
        },
        topics = {
            {
                id = "Jobs",
                question = "How do the expeditions work?",
                answer = {
                    "Three jobs a day. Somewhere there's salvage lying about, somewhere the machines are making trouble, and somewhere a pylon's gone dark.",
                    "Take what you like, do it, and come back here for your pay. Tomorrow there's three more. This valley never runs out of broken.",
                },
            },
            {
                id = "Boat",
                question = "Why is your boat upside down?",
                answer = {
                    "My great-grandfather was out on the river, the night of the Stilling. The water stopped. Just stopped, under him, like a held breath.",
                    "By morning it had sunk to what you see now. A child could jump over it.",
                    "So he turned her over, hung up a lamp, and said he'd wait for the river to come back. We've been waiting ever since. She makes a good roof.",
                },
            },
            {
                id = "Arm",
                question = "What happened to your arm?",
                answer = {
                    "The river kept the first one. Fair trade. It let me keep the boat.",
                    "This one I built from what washed up. Knuckles off a Sentinel, spring out of a clock. There isn't a jar in this valley it can't open.",
                },
            },
            {
                id = "Tinker",
                question = "Do you know the Tinker?",
                answer = {
                    "My cousin. I find things, he sells them. We don't talk.",
                    "There was a kettle, in our grandmothers' day. His side says my side lost it. I've looked for that kettle for forty years, and I am good at finding things.",
                },
            },
            {
                id = "Bell",
                question = "Where is your bell from?",
                requires = { minTier = 2 } :: Requirement,
                answer = {
                    "Out of the deep pool, down by the Guardian's feet. It had no tongue. Somebody had taken it out, and very carefully.",
                    "I made it a new one from a door handle. She rings well enough when somebody comes for their pay.",
                    "Some nights she rings when nobody has. I've stopped getting up to look.",
                },
            },
            {
                id = "River",
                question = "The Guardian is awake.",
                requires = { flag = "GuardianAwakened" } :: Requirement,
                answer = {
                    "I know. The water rose that night. Two fingers. I put a mark on the hull, so I couldn't argue with myself about it.",
                    "A hundred years my family's sat under this boat, waiting. You get used to waiting. Now I'm looking for my oars.",
                },
            },
            {
                id = "Echo",
                question = "This is Echo.",
                requires = { flag = "EchoAwake" } :: Requirement,
                answer = {
                    "Hold still, little one. Let me see that wing. That's a spoon handle. That's... that's half a kettle.",
                    "That's THE kettle. A hundred years, my family's been blamed for that kettle.",
                    "Don't tell my cousin. No. Do tell him. Tell him slowly, and remember his face for me.",
                },
            },
        },
    },
}

-- Every speaker id, in a fixed order.
local order: { DialogueId } = { "Tinker", "Groundskeeper", "Salvager" }
Dialogue.order = order

function Dialogue.isDialogueId(value: unknown): boolean
    return type(value) == "string" and speakers[value :: DialogueId] ~= nil
end

-- True if a player with this weapon tier and these flags meets `requirement`.
function Dialogue.meets(requirement: Requirement?, tier: number, flags: PlayerFlags.Flags): boolean
    if requirement == nil then
        return true
    end
    if requirement.minTier ~= nil and tier < requirement.minTier then
        return false
    end
    if requirement.flag ~= nil and flags[requirement.flag] ~= true then
        return false
    end
    return true
end

-- The questions this player can ask the speaker, in order.
function Dialogue.topicsFor(speaker: Speaker, tier: number, flags: PlayerFlags.Flags): { Topic }
    local shown = {}
    for _, topic in speaker.topics do
        local ends: PlayerFlags.FlagId? = topic.ends
        local over = ends ~= nil and flags[ends] == true
        if Dialogue.meets(topic.requires, tier, flags) and not over then
            table.insert(shown, topic)
        end
    end
    return shown
end

--[[
    The questions to offer now. While any question unlocked by a flag (a moment such as
    the blade awakening) hasn't been asked yet, only those are offered, so the speaker
    reacts to it first; once all are asked, the full list comes back. `asked` holds the
    ids already asked.
]]
function Dialogue.offered(
    speaker: Speaker,
    tier: number,
    flags: PlayerFlags.Flags,
    asked: { [string]: boolean }
): { Topic }
    local all = Dialogue.topicsFor(speaker, tier, flags)
    local fresh = {}
    local waiting = false
    for _, topic in all do
        local requires = topic.requires
        if requires ~= nil and requires.flag ~= nil then
            table.insert(fresh, topic)
            if asked[topic.id] ~= true then
                waiting = true
            end
        end
    end
    return if waiting then fresh else all
end

-- Whether everyone who could be shown this quest item has been, by what has been `asked`
-- (saved, see askedKey), and who hasn't: their names, in order.
function Dialogue.unshown(item: QuestItems.QuestItemId, asked: Asked): { string }
    local names: { string } = {}
    for _, id: DialogueId in order do
        local speaker = speakers[id]
        for _, topic in speaker.topics do
            if topic.shows == item and asked[Dialogue.askedKey(id, topic.id)] ~= true then
                table.insert(names, speaker.name)
            end
        end
    end
    return names
end

-- What the speaker says first, for this player.
function Dialogue.greetingFor(speaker: Speaker, tier: number, flags: PlayerFlags.Flags): string
    local text = speaker.greeting
    local later: { LaterGreeting } = speaker.laterGreetings or {}
    for _, entry in later do
        if Dialogue.meets(entry.requires, tier, flags) then
            text = entry.text
        end
    end
    return text
end

-- Saved questions asked: keys "<speaker>/<topic id>", e.g. "Tinker/Relic".
export type Asked = { [string]: boolean }

function Dialogue.askedKey(id: DialogueId, topicId: string): string
    return `{id}/{topicId}`
end

-- True if `topicId` is one of the speaker's questions.
function Dialogue.hasTopic(id: unknown, topicId: unknown): boolean
    if not Dialogue.isDialogueId(id) or type(topicId) ~= "string" then
        return false
    end
    for _, topic in speakers[id :: DialogueId].topics do
        if topic.id == topicId then
            return true
        end
    end
    return false
end

-- A clean copy of saved asked questions: only real speaker/topic keys survive.
function Dialogue.sanitizeAsked(raw: unknown): Asked
    local clean: Asked = {}
    if type(raw) ~= "table" then
        return clean
    end
    for key, value in raw :: { [any]: any } do
        if value == true and type(key) == "string" then
            local id, topicId = string.match(key, "^([^/]+)/(.+)$")
            if Dialogue.hasTopic(id, topicId) then
                clean[key] = true
            end
        end
    end
    return clean
end

-- The topic ids asked of one speaker, from the saved set.
function Dialogue.askedOf(asked: Asked, id: DialogueId): { [string]: boolean }
    local memory: { [string]: boolean } = {}
    for _, topic in speakers[id].topics do
        if asked[Dialogue.askedKey(id, topic.id)] == true then
            memory[topic.id] = true
        end
    end
    return memory
end

function Dialogue.get(id: DialogueId): Speaker
    local speaker = speakers[id]
    assert(speaker ~= nil, `Unknown dialogue id: {id}`)
    return speaker
end

return Dialogue
