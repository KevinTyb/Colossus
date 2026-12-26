--!strict

--[[
    Echo, the small brass owl (M4, docs 18-Echo.md), on this screen: how it stands, sleeps,
    opens its wings and flies (the numbers come from Config/EchoScenes and World/EchoMoves).
    EchoAwakening wakes it, and EchoFollow has it follow you.

    It is made from the art in ReplicatedStorage.Art.Echo (EchoArt), or from blocks while that
    isn't in the place (EchoBlocks).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoMoves = require(Shared:WaitForChild("World"):WaitForChild("EchoMoves"))
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))

local EchoArt = require(script.Parent.EchoArt)
local EchoBlocks = require(script.Parent.EchoBlocks)
local EchoParts = require(script.Parent.EchoParts)

export type Body = EchoParts.Body

-- What a pose does not say: how many times its wings have beaten, and how much of a beat it
-- makes (0 to 1).
export type Extra = { beats: number, much: number }

local EchoBody = {}

-- The perch it sleeps on, `floor` being the floor under it. Returns where its feet go.
function EchoBody.perch(floor: CFrame, parent: Instance): CFrame
    if not EchoArt.perch(floor, parent) then
        EchoBlocks.perch(floor, parent)
    end
    return floor * CFrame.new(0, EchoScenes.PerchHigh, 0)
end

function EchoBody.build(parent: Instance): Body
    local folder = Instance.new("Folder")
    folder.Name = "Echo"
    folder.Parent = parent
    return EchoArt.build(folder) or EchoBlocks.build(folder)
end

-- The hole for the key, when it sleeps with its feet at `feet`: looking into its back.
function EchoBody.keyhole(echo: Body, feet: CFrame): CFrame
    return echo.keyhole(feet)
end

local function fade(echo: Body)
    for _, part in echo.parts do
        local seen: number? = echo.seen[part]
        part.Transparency = 1 - echo.shown * (seen or 1)
    end
end

-- Puts it with its feet at `feet`, upright and facing the way it goes; the pose does the rest.
function EchoBody.place(echo: Body, feet: CFrame, pose: EchoScenes.Pose, extra: Extra?)
    local beats, much = 0, 0
    if extra ~= nil then
        beats, much = extra.beats, extra.much
    end
    echo.looks = echo.move(feet, pose, beats, much)
    local lit = pose.core
    echo.core.Color = EchoParts.Unlit:Lerp(EchoParts.Light, math.min(lit, 1))
    echo.lamp.Brightness = 1.6 * lit * echo.shown
    for _, eye in echo.eyes do
        local open = if eye.isLeft then pose.lidL else pose.lidR
        eye.part.Color = EchoParts.Unlit:Lerp(EchoParts.Light, math.min(lit, open) * eye.share)
    end
    if next(echo.seen) ~= nil then
        fade(echo)
    end
end

-- How much of it can be seen (0 to 1).
function EchoBody.show(echo: Body, share: number)
    if echo.shown == share then
        return
    end
    echo.shown = share
    fade(echo)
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
