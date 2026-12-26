--!strict

--[[
    Echo from its art: ReplicatedStorage.Art.Echo (made in Blender, Kevin's pick of 26 Dec 2026,
    the broken one), moved by the joints and poses in Config/EchoRig.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoRig = require(Shared:WaitForChild("Config"):WaitForChild("EchoRig"))
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))

local ArtKit = require(script.Parent.ArtKit)
local EchoParts = require(script.Parent.EchoParts)

local ART_NAME = "Echo"
local PERCH = "Perch"
-- An eyelid is drawn up like a blind: open this far it is out of sight.
local LID_GONE = 0.96

local EchoArt = {}

type Piece = { part: BasePart, joint: EchoRig.Joint, rest: CFrame, size: Vector3 }

local function vector(at: { number }): Vector3
    return Vector3.new(at[1], at[2], at[3])
end

-- What is in the place. The shoulders of its wings give its size, and the way it faces.
local function read(): ArtKit.Kit?
    local wanted: { string } = {}
    local apart = 0
    for _, joint in EchoRig.joints do
        table.insert(wanted, joint.name)
        if joint.name == "WingR_1" then
            apart = 2 * joint.at[1]
        end
    end
    return ArtKit.read(ART_NAME, EchoRig.Prefix, wanted, { right = "WingR_1", left = "WingL_1", apart = apart })
end

-- The perch, `floor` being the floor under it. False without the art.
function EchoArt.perch(floor: CFrame, parent: Instance): boolean
    local kit = read()
    if kit == nil or kit.pieces[PERCH] == nil then
        return false
    end
    local part, rest = ArtKit.copy(kit, PERCH, parent)
    part.CFrame = floor * rest
    -- You can't walk through its post.
    local post = Instance.new("Part")
    post.Name = "PerchPost"
    post.Size = Vector3.new(0.7, EchoScenes.PerchHigh, 0.7)
    post.CFrame = floor * CFrame.new(0, EchoScenes.PerchHigh / 2, 0)
    post.Transparency = 1
    post.Anchored = true
    post.CastShadow = false
    post.Parent = parent
    return true
end

function EchoArt.build(folder: Folder): EchoParts.Body?
    local kit = read()
    if kit == nil then
        return nil
    end
    local parts: { BasePart } = {}
    local pieces: { Piece } = {}
    local made: { [string]: BasePart } = {}
    for _, joint in EchoRig.joints do
        local part, rest = ArtKit.copy(kit, joint.name, folder)
        made[joint.name] = part
        table.insert(parts, part)
        local piece: Piece = { part = part, joint = joint, rest = rest, size = part.Size }
        table.insert(pieces, piece)
    end
    local core, eyeL, eyeR = made.Core_Glow, made.EyeL_Glow, made.EyeR_Glow
    for _, part in { core, eyeL, eyeR } do
        EchoParts.glowing(part)
    end
    local seen: { [BasePart]: number } = {}
    local rad = math.rad
    local sinks = EchoRig.sinks

    local function move(feet: CFrame, pose: EchoScenes.Pose, beats: number, much: number): CFrame
        local sag, flight = pose.sag, pose.flight
        local leans, tail, tucked, neckBack = EchoRig.lean(sag, flight)
        local frames: { [string]: CFrame } = { Root = EchoParts.shaken(feet, pose.shake) }
        for _, piece in pieces do
            local joint = piece.joint
            local name = joint.name
            local at = frames[joint.parent] * CFrame.new(vector(joint.at)) * CFrame.Angles(0, rad(joint.yaw), 0)
            if name == "Body" then
                at *= CFrame.new(0, -sinks.body * sag, 0) * CFrame.Angles(rad(leans), 0, 0)
            elseif name == "Head" then
                -- Sunk on its chest; or turned, tipped, and held up against its lean.
                local look = pose.head
                at *= CFrame.new(0, -sinks.head * sag, 0) * CFrame.Angles(rad(neckBack), 0, 0) * CFrame.Angles(
                    0,
                    rad(look.yaw),
                    0
                ) * CFrame.Angles(rad(look.pitch - sinks.nods * sag), 0, 0) * CFrame.Angles(
                    0,
                    0,
                    rad(-look.roll)
                )
            elseif name == "Tail" then
                at *= CFrame.Angles(rad(tail), 0, 0)
            elseif name == "FootL" or name == "FootR" then
                at *= CFrame.Angles(rad(tucked), 0, 0)
            elseif string.sub(name, 1, 4) == "Wing" then
                local isLeft = string.sub(name, 5, 5) == "L"
                local x, y, z = EchoRig.wing(
                    tonumber(string.sub(name, -1)) or 1,
                    isLeft,
                    if isLeft then pose.openL else pose.openR,
                    sag,
                    flight,
                    beats,
                    much
                )
                at *= CFrame.Angles(rad(x), rad(y), rad(z))
            end
            frames[name] = at
            if name == "LidL" or name == "LidR" then
                -- Drawn up to the top of its eye, and a little narrower there.
                local open = if name == "LidL" then pose.lidL else pose.lidR
                local size = piece.size
                piece.part.Size = Vector3.new(size.X * (1 - 0.45 * open), size.Y * math.max(1 - open, 0.03), size.Z)
                seen[piece.part] = if open > LID_GONE then 0 else 1
                at *= CFrame.new(0, size.Y / 2 * open, 0)
            end
            piece.part.CFrame = at * piece.rest
        end
        return frames.Head
    end

    return {
        folder = folder,
        parts = parts,
        core = core,
        eyes = {
            { part = eyeL, share = 1, isLeft = true },
            { part = eyeR, share = 1, isLeft = false },
        },
        lamp = EchoParts.lampOn(core),
        shown = 1,
        seen = seen,
        looks = CFrame.identity,
        move = move,
        keyhole = function(feet: CFrame): CFrame
            local leans = EchoRig.lean(1, 0)
            local hole = EchoRig.keyhole
            return feet
                * CFrame.new(vector(EchoRig.joints[1].at) - Vector3.yAxis * sinks.body)
                * CFrame.Angles(rad(leans), 0, 0)
                * CFrame.new(0, hole.y, hole.z)
        end,
    }
end

return EchoArt
