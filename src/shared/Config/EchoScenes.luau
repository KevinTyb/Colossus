--!strict

--[[
    How Echo wakes (M4, docs 18-Echo.md): when each thing happens, what its body does, the way
    it flies, and the message it has kept. Pure: tested in Lune. The scene itself is client
    EchoAwakening.

    You put the feather key in its back and wind it: three turns, and then nothing. Then it
    ticks. It opens one eye, and the cracked one after it, looks you over, and opens its wings a
    third at a time; the mended one sticks. It flies out to the crystal and sings the old song,
    and the crystal shows what it has carried since before the Stilling. Then it comes to you.

    Kevin's picks (26 Dec 2026): the owl is the broken one; it tilts its head; and it only makes
    owl noises, so the message is pictures of light with the lines written under them.
]]

local EchoMoves = require("../World/EchoMoves")
local LightPictures = require("../World/LightPictures")
local Sanctuary = require("../World/Sanctuary")
local SanctuarySongs = require("./SanctuarySongs")

local EchoScenes = {}

-- The top of its perch, and of the crystal's tallest blade (studs over the floor).
EchoScenes.PerchHigh = 4.4
EchoScenes.CrystalHigh = Sanctuary.CrystalHigh

-- Seconds into the scene.
local marks = {
    -- Your hand comes up, and the key is in the lock.
    reach = 0.6,
    inLock = 2.2,
    -- Each turn of it, and how long a turn takes.
    turns = table.freeze({ 3, 4, 5 }),
    turn = 0.55,
    -- The camera goes round to its face. Nothing. Then the first tick.
    face = 6.2,
    ticks = 8.6,
    stirs = 10.2,
    goodEye = 11.6,
    -- The cracked one, its own left, sticks halfway.
    crackedEye = 12.7,
    crackedFree = 13.6,
    -- It sees you.
    tilts = table.freeze({ 14.7, 16.6 }),
    -- The good wing, its right, a third at a time; the mended one, which sticks; and then
    -- it doesn't.
    wings = table.freeze({ 19, 19.7, 20.4 }),
    mended = table.freeze({ 21.5, 22.1 }),
    tugs = table.freeze({ 22.8, 23.3 }),
    free = 24.1,
    flies = 25.6,
    lands = 30.4,
    song = 31.6,
    message = 37,
}
EchoScenes.marks = table.freeze(marks)

export type Line = {
    text: string,
    -- How long it stays (seconds), and what the light draws.
    seconds: number,
    picture: LightPictures.PictureId,
}

local function said(picture: LightPictures.PictureId, seconds: number, text: string): Line
    return table.freeze({ picture = picture, seconds = seconds, text = text })
end

-- What it has kept all this time.
local message: { Line } = {
    said("Keeper", 4, "If this bird is awake, then somebody came back."),
    said("Hands", 3.8, "There were two hands."),
    said("Left", 5, "The left one closed over this valley. You have walked across its palm."),
    said("Right", 4.8, "The right one took the light and went north, over the sand."),
    said("Desert", 4.2, "It was still open when we lost sight of it."),
    said("Owl", 4.8, "Take Echo with you. It was there. It remembers."),
}
EchoScenes.message = table.freeze(message)

-- When line `index` of the message begins (one past the last is when it is over).
function EchoScenes.lineAt(index: number): number
    local at = marks.message
    for i = 1, index - 1 do
        at += message[i].seconds
    end
    return at
end

-- It leaves the crystal, sits down on your shoulder, and the scene is over.
EchoScenes.toYou = EchoScenes.lineAt(#message + 1) + 0.8
EchoScenes.onYou = EchoScenes.toYou + 1.8
EchoScenes.seconds = EchoScenes.onYou + 2.6

-- The old song: the crystal's third.
local SONG = SanctuarySongs.songs[#SanctuarySongs.songs]
function EchoScenes.noteAt(index: number): number
    return marks.song + (index - 1) * SONG.beat
end
EchoScenes.songNotes = SONG.notes

export type Pose = {
    head: EchoMoves.Look,
    -- How far its head has sunk on its chest (1: fast asleep).
    sag: number,
    -- How far its eyes are open (0 to 1).
    lidL: number,
    lidR: number,
    -- How far its wings are open (0 to 1), and how far it has laid them flat to fly.
    openL: number,
    openR: number,
    flight: number,
    -- Its light (0 to 1), and how hard it trembles (0 to 1).
    core: number,
    shake: number,
}

local function smooth(from: number, to: number, x: number): number
    local k = math.clamp((x - from) / (to - from), 0, 1)
    return k * k * (3 - 2 * k)
end

-- Where its head turns to, and when it gets going. It snaps there and holds.
type Turn = { at: number, yaw: number, pitch: number, roll: number }
local SNAP = 0.24
local turns: { Turn } = {
    { at = 0, yaw = 0, pitch = 0, roll = 0 },
    { at = marks.tilts[1], yaw = -6, pitch = 4, roll = -36 },
    { at = marks.tilts[2], yaw = 8, pitch = 4, roll = 45 },
    { at = marks.wings[1] - 0.7, yaw = 0, pitch = 0, roll = 0 },
    -- At one wing, and at the other.
    { at = marks.wings[2] - 0.2, yaw = -58, pitch = -4, roll = 0 },
    { at = marks.mended[1] - 0.3, yaw = 62, pitch = -6, roll = 0 },
    { at = marks.tugs[1] - 0.25, yaw = 58, pitch = -10, roll = -24 },
    { at = marks.free + 0.5, yaw = 0, pitch = 2, roll = 0 },
    -- On the crystal: down at the blades, and at you.
    { at = marks.lands + 0.5, yaw = 0, pitch = -16, roll = 0 },
    { at = marks.song + #SONG.notes * SONG.beat, yaw = 0, pitch = 0, roll = 26 },
    { at = marks.message, yaw = 0, pitch = 16, roll = 0 },
    { at = EchoScenes.lineAt(3), yaw = 34, pitch = 8, roll = 0 },
    { at = EchoScenes.lineAt(4), yaw = -34, pitch = 8, roll = 0 },
    { at = EchoScenes.lineAt(5), yaw = -46, pitch = 12, roll = -14 },
    { at = EchoScenes.lineAt(6), yaw = 0, pitch = -10, roll = 0 },
    { at = EchoScenes.lineAt(6) + 2.4, yaw = 0, pitch = -8, roll = -38 },
    { at = EchoScenes.toYou - 0.3, yaw = 0, pitch = 0, roll = 0 },
    -- On your shoulder: at your face; and then out at the world, with its head over.
    { at = EchoScenes.onYou + 0.4, yaw = -62, pitch = 2, roll = 0 },
    { at = EchoScenes.onYou + 1.3, yaw = 20, pitch = 4, roll = -36 },
}

local function headAt(t: number): EchoMoves.Look
    local look: EchoMoves.Look = { yaw = 0, pitch = 0, roll = 0 }
    for _, turn in turns do
        if t < turn.at then
            break
        end
        look = EchoMoves.blend(look, turn, smooth(turn.at, turn.at + SNAP, t))
    end
    return look
end

-- A third at a time: how much of it has gone, once each of these has come.
local function steps(list: { number }, t: number, each: number): number
    local sum = 0
    for _, at in list do
        sum += each * smooth(at, at + 0.18, t)
    end
    return sum
end

-- Its body, `t` seconds into the scene.
function EchoScenes.pose(t: number): Pose
    local flying = smooth(marks.flies, marks.flies + 0.4, t) * (1 - smooth(marks.lands - 0.5, marks.lands, t))
    local over = smooth(EchoScenes.toYou, EchoScenes.toYou + 0.3, t)
        * (1 - smooth(EchoScenes.onYou - 0.4, EchoScenes.onYou, t))
    -- Tugging at the wing that sticks: out a little, and back.
    local tug = 0
    for _, at in marks.tugs do
        tug += smooth(at, at + 0.12, t) * (1 - smooth(at + 0.16, at + 0.4, t))
    end
    local folded = smooth(marks.lands + 0.1, marks.lands + 0.6, t)
    -- Open for the last picture, which is of itself.
    local again = smooth(EchoScenes.lineAt(6) + 0.9, EchoScenes.lineAt(6) + 1.4, t)
        * (1 - smooth(EchoScenes.onYou, EchoScenes.onYou + 0.5, t))
    local openR = steps(marks.wings, t, 1 / 3) * (1 - folded) + again
    local openL = (steps(marks.mended, t, 0.24) + 0.12 * tug + 0.52 * smooth(marks.free, marks.free + 0.14, t))
            * (1 - folded)
        + again
    -- Its light: one blink as the key goes home, and then really.
    local blink = smooth(marks.turns[3] + marks.turn, marks.turns[3] + marks.turn + 0.15, t)
        * (1 - smooth(marks.turns[3] + marks.turn + 0.3, marks.turns[3] + marks.turn + 0.7, t))
    local core = math.max(0.5 * blink, 0.35 * smooth(marks.ticks, marks.stirs, t))
        + 0.65 * smooth(marks.goodEye, marks.goodEye + 1, t)
    -- It trembles as it starts, shakes the dust off, and pulls.
    local shake = 0.45 * smooth(marks.ticks, marks.ticks + 0.6, t) * (1 - smooth(marks.goodEye, marks.goodEye + 0.5, t))
        + 0.55 * smooth(marks.stirs, marks.stirs + 0.1, t) * (1 - smooth(marks.stirs + 0.5, marks.stirs + 0.9, t))
        + 0.6 * tug
    for _, at in marks.turns do
        shake += 0.35 * smooth(at + marks.turn - 0.05, at + marks.turn, t) * (1 - smooth(
            at + marks.turn,
            at + marks.turn + 0.3,
            t
        ))
    end
    return {
        head = headAt(t),
        -- Its head comes up in three jerks, as if on a ratchet.
        sag = 1 - steps({ marks.stirs, marks.goodEye + 0.35, marks.crackedFree + 0.3 }, t, 1 / 3),
        lidL = 0.42 * smooth(marks.crackedEye, marks.crackedEye + 0.3, t)
            + 0.58 * smooth(marks.crackedFree, marks.crackedFree + 0.1, t),
        lidR = smooth(marks.goodEye, marks.goodEye + 0.35, t),
        openL = math.clamp(openL, 0, 1),
        openR = math.clamp(openR, 0, 1),
        flight = math.max(flying, over),
        core = math.clamp(core, 0, 1),
        shake = math.clamp(shake, 0, 1),
    }
end

-- Fast asleep: its breath, and a light so low you have to look for it.
function EchoScenes.asleep(clock: number): Pose
    local breath = math.sin(clock * 1.37)
    return {
        head = { yaw = 0, pitch = -1.5 * breath, roll = 6 },
        sag = 1,
        lidL = 0,
        lidR = 0,
        openL = 0.02 + 0.015 * breath,
        openR = 0.02 + 0.015 * breath,
        flight = 0,
        core = 0.07 + 0.05 * breath,
        shake = 0,
    }
end

--[[
    The way it flies from its perch to the crystal, in the sanctuary's own frame: out through
    the doorway, wide round the court, and down onto the tallest blade.
]]
type Point = { x: number, y: number, z: number }
local WAY: { Point } = {
    { x = 0, y = EchoScenes.PerchHigh, z = Sanctuary.EchoZ },
    { x = 0, y = 5.4, z = -46 },
    { x = 1, y = 6.4, z = -37 },
    { x = 11, y = 10, z = -24 },
    { x = 19, y = 15, z = -5 },
    { x = 11, y = 18.5, z = 13 },
    { x = -4, y = 17.5, z = 12 },
    { x = -4, y = 15.4, z = 4 },
    { x = 0, y = EchoScenes.CrystalHigh, z = 0 },
}

local function along(share: number): Point
    local spans = #WAY - 1
    local at = math.clamp(share, 0, 1) * spans
    local i = math.min(math.floor(at), spans - 1)
    local k = at - i
    local a, b, c, d = WAY[math.max(i, 1)], WAY[i + 1], WAY[i + 2], WAY[math.min(i + 3, #WAY)]
    local function curve(p: number, q: number, r: number, s: number): number
        return 0.5 * (2 * q + (r - p) * k + (2 * p - 5 * q + 4 * r - s) * k * k + (3 * q - p - 3 * r + s) * k * k * k)
    end
    return { x = curve(a.x, b.x, c.x, d.x), y = curve(a.y, b.y, c.y, d.y), z = curve(a.z, b.z, c.z, d.z) }
end

-- How far along the curve each equal piece of the way is, so that it flies at an even speed.
local PIECES = 64
local lengths: { number } = { 0 }
do
    local last = along(0)
    for i = 1, PIECES do
        local now = along(i / PIECES)
        local dx, dy, dz = now.x - last.x, now.y - last.y, now.z - last.z
        lengths[i + 1] = lengths[i] + math.sqrt(dx * dx + dy * dy + dz * dz)
        last = now
    end
end
EchoScenes.flightLength = lengths[PIECES + 1]

-- Where it is on its way to the crystal, `k` of the time gone (0 to 1).
function EchoScenes.flight(k: number): (number, number, number)
    -- Off the perch with a push, and gently down.
    local share = math.clamp(k, 0, 1)
    local wanted = EchoScenes.flightLength * (share + math.sin(share * math.pi * 2) * -0.1)
    for i = 1, PIECES do
        if lengths[i + 1] >= wanted then
            local span = lengths[i + 1] - lengths[i]
            local at = along((i - 1 + (wanted - lengths[i]) / span) / PIECES)
            return at.x, at.y, at.z
        end
    end
    local at = along(1)
    return at.x, at.y, at.z
end

return table.freeze(EchoScenes)
