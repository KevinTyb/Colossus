--!strict

--[[
    Names of the RemoteEvents the server creates in ReplicatedStorage.Remotes,
    and the shapes of what they carry.

    Players act through ProximityPrompts, whose Triggered event fires on the server,
    so the client never sends item ids or amounts. The one exception is CraftRequest,
    which names a recipe: the server checks the id, the player's level, their inventory
    and that they stand at a workbench.
]]

local Armour = require("../Dungeon/Armour")
local Dialogue = require("../Config/Dialogue")
local Dungeon = require("../Dungeon/Dungeon")
local ExpeditionBoard = require("../Expeditions/ExpeditionBoard")
local GuardianGift = require("../Restoration/GuardianGift")
local Inventory = require("../Inventory/Inventory")
local Journal = require("../Discoveries/Journal")
local PlayerFlags = require("../Config/PlayerFlags")
local QuestItemSet = require("../QuestItems/QuestItemSet")
local Restoration = require("../Restoration/Restoration")
local Wearing = require("../PlayerData/Wearing")
local WeeklyGoods = require("../Expeditions/WeeklyGoods")

export type StateSnapshot = {
    inventory: Inventory.Items,
    questItems: QuestItemSet.QuestItemSet,
    restoration: Restoration.RestorationState,
    capacity: number,
    gauntletTier: number,
    xp: number,
    flags: PlayerFlags.Flags,
    discoveries: Journal.Found,
    asked: Dialogue.Asked,
    wearing: Wearing.Wearing,
    expeditions: ExpeditionBoard.State,
    guardianGift: GuardianGift.State,
    dungeon: Dungeon.Best,
    goods: WeeklyGoods.State,
    armour: Armour.State,
}

-- One XP orb as the server sends it to its owner's client.
export type XpOrbPayload = { id: number, value: number, x: number, y: number, z: number }

export type NoticeKind = "Info" | "Success" | "Warning"

local Remotes = {
    FolderName = "Remotes",

    -- Server -> client: the player's full state (StateSnapshot).
    StateChanged = "StateChanged",
    -- Server -> client: a short message for the HUD (text: string, kind: NoticeKind).
    Notice = "Notice",
    -- Server -> client: play the awakening for a Colossus (colossusId: string).
    Awakened = "Awakened",
    -- Server -> client: the player reached a new level (level: number).
    LevelUp = "LevelUp",
    -- Client -> server: the client is ready to receive state. No arguments.
    ClientReady = "ClientReady",
    -- Client -> server: craft one batch of a recipe (recipeId: string).
    CraftRequest = "CraftRequest",
    -- Client -> server: the player used the scanner. No arguments; the server uses their position.
    Scan = "Scan",
    -- Client -> server: the player has seen a one-time moment (flagId: string).
    -- Only flags in PlayerFlags.isClientSettable are accepted.
    MarkSeen = "MarkSeen",
    -- Client -> server: the player asked a speaker a question (speakerId: string,
    -- topicId: string). Saved so a moment's questions lead the list only once.
    DialogueAsked = "DialogueAsked",
    -- Client -> server: put this tool in the hand ("Weapon" or "Pick"; ToolConfig).
    SwapTool = "SwapTool",
    -- Server -> client: a node this player just mined is recharging for them
    -- (node: BasePart, seconds: number); the client counts it down on the prompt.
    NodeCooldown = "NodeCooldown",
    -- Client -> server: the player struck with their weapon (charged: boolean? or "Dive"
    -- when the awakened blade's dive lands; then aim: the id of the enemy the
    -- client's lock-on aimed at, or for "Dive" the Vector3 it landed on). The
    -- server picks the target from the player's own position and facing, counts the
    -- combo itself, and times a charged strike from the player's Charge start.
    Strike = "Strike",
    -- Server -> other clients: a player struck, so their arm can swing on every screen
    -- (player: Player, comboStep: number, charge: number, kind: "Dive"?; charge is 0 for a plain swing).
    PlayerStruck = "PlayerStruck",
    -- Client -> server: the player began (true) or stopped (false) charging a strike, or
    -- leapt into the awakened blade's dive ("Leap"; the charge keeps counting to the landing).
    Charge = "Charge",
    -- Server -> other clients: a player began or stopped charging, or leapt
    -- (player: Player, charging: boolean | "Leap").
    PlayerCharging = "PlayerCharging",
    -- Server -> client: XP orbs dropped for this player ({ XpOrbPayload }).
    XpOrbsDropped = "XpOrbsDropped",
    -- Client -> server: collect one of this player's orbs (orbId: number).
    CollectXpOrb = "CollectXpOrb",
    -- Client -> server: the player dashed. No arguments; the server checks level and
    -- cooldown, then guards the player from enemy hits for a moment.
    Dash = "Dash",
    -- Server -> client: the player found a discovery for the first time
    -- (discoveryId: string, xp: number, completed: boolean).
    Discovered = "Discovered",
    -- Server -> all clients: a one-off enemy effect for sounds and visuals
    -- (model: Model, kind: string, position: Vector3?, seconds: number?, radius: number?).
    -- Kinds: "SpecialWindup" (seconds), "Charge" (seconds), "SlamLeap" (landing, seconds,
    -- radius), "Slam" (ground, radius).
    EnemyFx = "EnemyFx",
    -- Server -> client: the boss fight, for this player (kind: string, ...). Kinds:
    --   "Start" (model: Model)   the player is in the fight: the bar shows, the gate drops
    --   "End" (model: Model, won: boolean)   the fight is over for them: the gate lifts
    --   "Knock" (velocity: Vector3)   a boss hit throws them
    --   "Pulled" ()   they slipped out of the arena and were put back
    --   "Voice" (text: string, speaker: "Warden" | "Gatekeeper" | "Lion", seconds: number)
    --   a line spoken in the fight, shown as a subtitle
    --   "Ending" (model, "Execute" | "Spare", chooser: Player, startedAt: number) whoever beat
    --   it chose its fate: the ending's cutscene plays
    BossEvent = "BossEvent",
    -- Server -> all clients: a boss move's sound and look (model: Model, kind: string,
    -- position: Vector3?, seconds: number?, radius: number?). Kinds: "Roar", "Growl",
    -- "Tell" (seconds), "Strike", "ChargeHit", "Skid", "Throw" (target, seconds),
    -- "Return" (seconds), "Felled", "Evade", "Block", "Whirlwind" (seconds), "Leap"
    -- (landing, seconds, radius), "Slam" (radius), "Smash" (radius), "Embers" (where,
    -- seconds until it bursts, radius), "EmberBurst" (radius), "Plea", "Behead".
    BossFx = "BossFx",
    -- Client -> server: the player skipped the boss's intro or phase change cutscene.
    -- Once every fighter has, the fight goes on at once.
    SkipBossScene = "SkipBossScene",
    -- Server -> client: going through the Vault door (kind: string). Kinds: "Enter" and
    -- "Leave" (the screen fades to black, then the server moves them), "Arrived" (they
    -- stand in the Warden's field: the intro plays) and "Left" (the screen comes back).
    WardenVault = "WardenVault",
    -- Server -> clients on the Warden's field: a flash of the storm is about to come
    -- (flash: WardenArena.Flash, at: number, the server time it starts).
    WardenFlash = "WardenFlash",
    -- Client -> server: this player has seen (or skipped) the Warden's arrival and can
    -- move again, so he may fight them.
    WardenReady = "WardenReady",
    -- Server -> client: to the sanctuary and back (kind: string). Kinds: "Enter" and "Leave"
    -- (the screen fades to black, then the server moves them), "Arrived" (they stand in the
    -- sanctuary) and "Left" (they are somewhere else: the screen comes back).
    Sanctuary = "Sanctuary",
    -- Client -> server: the player played one of the crystal's songs back (song: number,
    -- notes: { number }). The server checks where they stand, which song is next, and the notes.
    SanctuarySong = "SanctuarySong",
    -- Client -> server: the player read one of the pieces of old writing that only Echo can
    -- read (writingId: string). The server checks that they have Echo and where they stand.
    ReadWriting = "ReadWriting",
    -- Client -> server: the player chose the title they wear (choice: string, Titles.Choice).
    WearTitle = "WearTitle",
    -- Client -> server: the player chose the look of their sword (id: string, SwordLooks).
    WearBlade = "WearBlade",
    -- Client -> server: the expedition board (action: "Take" | "Hand" | "Spot", template: string,
    -- spot: number?). "Take" and "Hand" are done at the Salvager's counter; "Spot" is a piece picked up or a
    -- pylon mended. The server checks where they stand, the job, and what it costs.
    Expedition = "Expedition",
    -- Client -> server: the light of the Guardian's daily gift has fallen into the bowl, and the
    -- player takes what is in it. No arguments; the server checks where they stand and the day.
    GuardianGift = "GuardianGift",
    -- The dungeon (server DungeonService). Client to server: "In" at the door, "Up" at the light
    -- after a boss, "Take" (which of the blessings), "Gate" (which of the two gates), or "Help"
    -- (the UserId of a friend who lies there). Server to client: "Enter" and "Leave" (black
    -- screen), "Arrived" and "Left"; "Double" (this run pays double); "Room" (its number, seconds
    -- so far, where the gate falls, what waits in it), "Wave" (where they come out, in how many
    -- seconds), "Count" (machines left), "Boss" (name, title, where it calls for help, what it
    -- says), "BossHealth" (share left), "Found" (what lay in a quiet room), "Cleared" (number,
    -- seconds), "Light" (where), "Open" (where the gate lifts); "Ways" (what waits behind the two
    -- gates, and where they are), "Way" (the one that was opened); "Bless" (three blessings and
    -- where they stand), "Blessed" (which), "Fx" and "Twist" (what a blessing or the boss's twist
    -- just did, and where); "Armour" (what the boss left, as in server ArmourService, and where);
    -- of friends, by name: "Coming" (you go along with whoever waits), "Down", "Helped" (whom,
    -- by whom), "Follow" (whom, in how many seconds), "Waits" (for whom), "Parted" (who, how); and "Over" (rooms,
    -- seconds, whether it is their best).
    Dungeon = "Dungeon",
    -- Client -> server: the Salvager's weekly goods (action: "Buy" | "Wear", colour: string,
    -- BladeColours.Choice, or WeeklyGoods.MendingId to buy). "Buy" is done at his counter, "Wear"
    -- anywhere.
    Goods = "Goods",
    -- Client -> server: the dungeon's armour (action: "Wear" and a piece's key, or "Off" and its
    -- place; Dungeon/Armour).
    Armour = "Armour",
}

return table.freeze(Remotes)
