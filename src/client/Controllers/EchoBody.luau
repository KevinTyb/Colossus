--!strict

--[[
    Echo, the small brass owl (M4, docs 18-Echo.md), on this screen: what it is made of, and
    how it stands, sleeps, opens its wings and flies (the numbers come from Config/EchoScenes
    and World/EchoMoves). EchoAwakening wakes it, and EchoFollow has it follow you.

    Plain blocks for now: Kevin picked the broken one (26 Dec 2026), and it is being built in
    Blender. Its right side is the mended one: a cracked eye, an iron leg, and feathers of
    whatever metal somebody had.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoMoves = require(Shared:WaitForChild("World"):WaitForChild("EchoMoves"))
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))

local hex = Color3.fromHex
local BRASS, BRASS_DARK, BRASS_PALE = hex("#C08A3E"), hex("#7D5A2A"), hex("#E0B469")
local TEAL, TEAL_PALE = hex("#1F6F6B"), hex("#9ED6CC")
local IRON, COPPER, LEAD = hex("#5A5C66"), hex("#9C5B3C"), hex("#8A8F9C")
local STONE, DARK = hex("#CFC4B8"), hex("#1B1A20")
local LIGHT, UNLIT = hex("#7CF5DC"), hex("#1C2F30")

-- Studs from between its feet.
local MIDDLE = 0.52
local NECK = CFrame.new(0, 0.97, -0.03)
local SHOULDER_X, SHOULDER_Y, SHOULDER_Z = 0.4, 0.88, 0.06
local EYE_X, EYE_Y, EYE_Z = 0.21, 0.27, -0.33
-- The hole in its back that the key fits.
local KEYHOLE = CFrame.new(0, 0.62, 0.35)
-- Degrees: how far it leans forward to fly, and how far its head sinks when it sleeps.
local LEANS, SINKS = 44, 24
-- Its feathers, from the one next to its body to the outermost: how long each is, and what
-- the mended side has in its place.
local FEATHERS = {
    { long = 0.62, color = TEAL, mended = TEAL },
    { long = 0.7, color = TEAL_PALE, mended = COPPER },
    { long = 0.78, color = TEAL, mended = IRON },
    { long = 0.84, color = TEAL, mended = TEAL },
    { long = 0.86, color = TEAL_PALE, mended = LEAD },
    { long = 0.84, color = BRASS_PALE, mended = COPPER },
}

type Piece = { part: BasePart, at: CFrame }
type Feather = { part: BasePart, side: number, index: number, long: number }
type Lid = { part: BasePart, side: number }

export type Body = {
    folder: Folder,
    -- What moves with its body, its head, and its feet.
    body: { Piece },
    head: { Piece },
    feet: { Piece },
    tail: { Piece },
    feathers: { Feather },
    lids: { Lid },
    -- What is lit, and by how much the cracked eye is less.
    core: BasePart,
    eyes: { { part: BasePart, share: number } },
    lamp: PointLight,
    parts: { BasePart },
    shown: number,
    -- Where its head is (its neck, looking the way it looks).
    looks: CFrame,
}

-- What a pose does not say: where its wings are in a beat (degrees).
export type Extra = { flap: number? }

local EchoBody = {}

local function block(name: string, size: Vector3, color: Color3, parent: Instance): Part
    local made = Instance.new("Part")
    made.Name = name
    made.Anchored = true
    made.CanCollide = false
    made.CanTouch = false
    made.CanQuery = false
    made.Size = size
    made.Color = color
    made.Material = Enum.Material.SmoothPlastic
    made.Parent = parent
    return made
end

-- The perch it sleeps on, `floor` being the floor under it. Returns where its feet go.
function EchoBody.perch(floor: CFrame, parent: Instance): CFrame
    local high = EchoScenes.PerchHigh
    for _, piece in
        {
            { Vector3.new(1.8, 0.4, 1.8), 0.2, STONE },
            { Vector3.new(0.5, high - 0.4, 0.5), high / 2, STONE },
            { Vector3.new(2.2, 0.3, 0.45), high - 0.15, BRASS_DARK },
        } :: { { any } }
    do
        local size: Vector3, y: number, color: Color3 = piece[1], piece[2], piece[3]
        local part = block("Perch", size, color, parent)
        part.CFrame = floor * CFrame.new(0, y, 0)
        if color == STONE then
            part.Material = Enum.Material.Marble
            part.CanCollide = true
        end
    end
    return floor * CFrame.new(0, high, 0)
end

function EchoBody.build(parent: Instance): Body
    local folder = Instance.new("Folder")
    folder.Name = "Echo"
    folder.Parent = parent
    local parts: { BasePart } = {}
    local function part(name: string, size: Vector3, color: Color3): Part
        local made = block(name, size, color, folder)
        table.insert(parts, made)
        return made
    end
    local function neon(name: string, size: Vector3): Part
        local made = part(name, size, UNLIT)
        made.Material = Enum.Material.Neon
        made.CastShadow = false
        return made
    end
    local body: { Piece }, head: { Piece }, feet: { Piece }, tail: { Piece } = {}, {}, {}, {}
    local function add(list: { Piece }, made: BasePart, at: CFrame)
        local piece: Piece = { part = made, at = at }
        table.insert(list, piece)
    end

    -- Its body, its feet at 0.
    add(body, part("Body", Vector3.new(0.74, 0.8, 0.64), BRASS), CFrame.new(0, 0.56, 0))
    add(body, part("Collar", Vector3.new(0.62, 0.14, 0.56), BRASS_DARK), CFrame.new(0, 0.94, 0))
    add(body, part("Breast", Vector3.new(0.54, 0.44, 0.06), TEAL), CFrame.new(0, 0.42, -0.33))
    add(body, part("Rim", Vector3.new(0.3, 0.3, 0.06), BRASS_PALE), CFrame.new(0, 0.62, -0.34))
    local core = neon("Core_Glow", Vector3.new(0.2, 0.2, 0.08))
    add(body, core, CFrame.new(0, 0.62, -0.36))
    -- The keyhole, in its plate, between its wings.
    add(body, part("Plate", Vector3.new(0.24, 0.3, 0.04), BRASS_PALE), KEYHOLE * CFrame.new(0, 0, -0.02))
    add(body, part("Keyhole", Vector3.new(0.05, 0.13, 0.05), DARK), KEYHOLE)
    -- A patch, with its stitches.
    add(body, part("Patch", Vector3.new(0.05, 0.3, 0.26), COPPER), CFrame.new(0.37, 0.34, 0.1))
    local lamp = Instance.new("PointLight")
    lamp.Color = LIGHT
    lamp.Range = 9
    lamp.Brightness = 0
    lamp.Shadows = false
    lamp.Parent = core
    for _, side in { -1, 1 } do
        add(
            feet,
            part("Foot", Vector3.new(0.14, 0.12, 0.3), if side > 0 then IRON else BRASS_DARK),
            CFrame.new(side * 0.18, 0.06, -0.08)
        )
        add(
            feet,
            part("Leg", Vector3.new(0.1, 0.16, 0.1), if side > 0 then IRON else BRASS_DARK),
            CFrame.new(side * 0.18, 0.16, 0)
        )
    end
    for i = -1, 1 do
        add(
            tail,
            part("Tail", Vector3.new(0.2, 0.5, 0.05), if i == 1 then IRON else TEAL),
            CFrame.Angles(0, 0, math.rad(12 * i)) * CFrame.new(0, -0.2, 0.01 * i)
        )
    end

    -- Its head, from its neck.
    add(head, part("Head", Vector3.new(0.84, 0.54, 0.62), BRASS), CFrame.new(0, 0.26, 0))
    add(head, part("Brow", Vector3.new(0.88, 0.1, 0.2), BRASS_DARK), CFrame.new(0, 0.48, -0.26))
    add(head, part("Beak", Vector3.new(0.12, 0.2, 0.14), BRASS_DARK), CFrame.new(0, 0.12, -0.38))
    local eyes: { { part: BasePart, share: number } } = {}
    local lids: { Lid } = {}
    for _, side in { -1, 1 } do
        local cracked = side > 0
        add(head, part("Socket", Vector3.new(0.34, 0.34, 0.06), DARK), CFrame.new(side * EYE_X, EYE_Y, EYE_Z + 0.02))
        local eye = neon(
            if cracked then "EyeR_Glow" else "EyeL_Glow",
            if cracked then Vector3.new(0.12, 0.24, 0.06) else Vector3.new(0.25, 0.25, 0.06)
        )
        add(
            head,
            eye,
            CFrame.new(side * EYE_X, EYE_Y, EYE_Z) * CFrame.Angles(0, 0, if cracked then math.rad(-28) else 0)
        )
        table.insert(eyes, { part = eye :: BasePart, share = if cracked then 0.75 else 1 })
        table.insert(lids, { part = part("Lid", Vector3.new(0.36, 0.34, 0.05), BRASS_PALE) :: BasePart, side = side })
        -- One of the tufts has snapped off short.
        add(
            head,
            part("Tuft", Vector3.new(0.09, if cracked then 0.18 else 0.42, 0.14), TEAL_PALE),
            CFrame.new(side * 0.34, if cracked then 0.56 else 0.66, 0) * CFrame.Angles(0, 0, math.rad(side * -24))
        )
    end

    local feathers: { Feather } = {}
    for _, side in { -1, 1 } do
        for i, feather in FEATHERS do
            local color = if side > 0 then feather.mended else feather.color
            -- (The mended ones are cut a little short.)
            local long = feather.long * (if side > 0 and color ~= feather.color then 0.86 else 1)
            local made: Feather = {
                part = part("Feather", Vector3.new(0.22, long, 0.05), color),
                side = side,
                index = i,
                long = long,
            }
            table.insert(feathers, made)
        end
    end
    return {
        folder = folder,
        body = body,
        head = head,
        feet = feet,
        tail = tail,
        feathers = feathers,
        lids = lids,
        core = core,
        eyes = eyes,
        lamp = lamp,
        parts = parts,
        shown = 1,
        looks = CFrame.new(),
    }
end

-- The hole for the key, when it stands with its feet at `feet`: looking into its back.
function EchoBody.keyhole(feet: CFrame): CFrame
    return feet * KEYHOLE
end

--[[
    Puts it with its feet at `feet`, upright and facing the way it goes; the pose does the
    rest. Its own left is -X, so its good wing is the one there.
]]
function EchoBody.place(echo: Body, feet: CFrame, pose: EchoScenes.Pose, extra: Extra?)
    local clock = os.clock()
    local rad = math.rad
    local flight = pose.flight
    local tremble = pose.shake
    local shaken = feet
        * CFrame.new(0.02 * tremble * math.sin(clock * 71), 0, 0)
        * CFrame.Angles(0, 0, rad(3.2) * tremble * math.sin(clock * 58))
    -- Leaning into its flight, about its middle.
    local body = shaken
        * CFrame.new(0, MIDDLE, 0)
        * CFrame.Angles(rad(-LEANS) * flight, 0, 0)
        * CFrame.new(0, -MIDDLE, 0)
    for _, piece in echo.body do
        piece.part.CFrame = body * piece.at
    end
    -- Its feet are drawn up under it.
    local tucked = body * CFrame.new(0, 0.2, 0.05) * CFrame.Angles(rad(62) * flight, 0, 0) * CFrame.new(0, -0.2, -0.05)
    for _, piece in echo.feet do
        piece.part.CFrame = tucked * piece.at
    end
    local tail = body * CFrame.new(0, 0.3, 0.34) * CFrame.Angles(rad(-24 - 20 * flight), 0, 0)
    for _, piece in echo.tail do
        piece.part.CFrame = tail * piece.at
    end

    -- Its head: sunk on its chest, or turned, tipped and held up against its lean.
    local look = pose.head
    local neck = body
        * NECK
        * CFrame.new(0, -0.05 * pose.sag, -0.05 * pose.sag)
        * CFrame.Angles(rad(LEANS * 0.92) * flight, 0, 0)
        * CFrame.Angles(0, rad(look.yaw), 0)
        * CFrame.Angles(rad(look.pitch - SINKS * pose.sag), 0, 0)
        * CFrame.Angles(0, 0, rad(-look.roll))
    echo.looks = neck
    for _, piece in echo.head do
        piece.part.CFrame = neck * piece.at
    end
    for _, lid in echo.lids do
        local open = if lid.side < 0 then pose.lidL else pose.lidR
        -- Up, and back in under its brow.
        lid.part.CFrame = neck
            * CFrame.new(lid.side * EYE_X, EYE_Y + 0.02 + 0.13 * open, EYE_Z - 0.05 + 0.24 * open)
            * CFrame.Angles(rad(-24) * open, 0, 0)
    end

    -- Its wings: folded back along its sides, or fanned out; and laid flat to fly, beating.
    local flap = if extra ~= nil then extra.flap or 0 else 0
    for _, feather in echo.feathers do
        local side = feather.side
        local open = if side < 0 then pose.openL else pose.openR
        local at = body * Vector3.new(side * SHOULDER_X, SHOULDER_Y, SHOULDER_Z)
        local wing = CFrame.new(at)
            * shaken.Rotation
            * CFrame.Angles(0, 0, rad(side * flap) * flight)
            * CFrame.Angles(rad(-86) * flight, 0, 0)
            * CFrame.Angles(0, rad(-side * 82) * (1 - open), 0)
        local i = feather.index
        local way = 3 + 3 * i + (4 + 14 * i) * open
        feather.part.CFrame = wing
            * CFrame.new(side * (0.02 + 0.075 * i * open), 0.06 * open, 0.03 * (i - 3))
            * CFrame.Angles(0, 0, rad(side * way))
            * CFrame.new(0, -feather.long / 2, 0)
    end

    -- Its light.
    local lit = pose.core
    echo.core.Color = UNLIT:Lerp(LIGHT, lit)
    echo.lamp.Brightness = 1.6 * lit * echo.shown
    for i, eye in echo.eyes do
        local open = if i == 1 then pose.lidL else pose.lidR
        eye.part.Color = UNLIT:Lerp(LIGHT, math.min(lit, open) * eye.share)
    end
end

-- How much of it can be seen (0 to 1).
function EchoBody.show(echo: Body, share: number)
    if echo.shown == share then
        return
    end
    echo.shown = share
    for _, part in echo.parts do
        part.Transparency = 1 - share
    end
    if share <= 0 then
        echo.lamp.Brightness = 0
    end
end

-- Awake, and looking about it by itself. `seed` is this owl's own number.
function EchoBody.idle(clock: number, seed: number): EchoScenes.Pose
    local lids = EchoMoves.blink(clock, seed)
    return {
        head = EchoMoves.idle(clock, seed),
        sag = 0,
        lidL = lids,
        lidR = lids,
        openL = 0,
        openR = 0,
        flight = 0,
        core = 0.85 + 0.15 * math.sin(clock * 2.1),
        shake = 0,
    }
end

function EchoBody.destroy(echo: Body)
    echo.folder:Destroy()
end

return EchoBody
