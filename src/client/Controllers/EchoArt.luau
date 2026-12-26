--!strict

--[[
    Echo from its art: ReplicatedStorage.Art.Echo (made in Blender, Kevin's pick of 26 Dec 2026,
    the broken one), moved by the joints and poses in Config/EchoRig.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoRig = require(Shared:WaitForChild("Config"):WaitForChild("EchoRig"))
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))

local EchoParts = require(script.Parent.EchoParts)

local ART_NAME = "Echo"
local PREFIX = EchoRig.Prefix
local PERCH = "Perch"
-- An eyelid is drawn up like a blind: open this far it is out of sight.
local LID_GONE = 0.96

local EchoArt = {}

type Found = { [string]: BasePart? }
-- The pieces by their names, how much bigger it is than it was imported at, and which way it
-- faces there.
type Source = { found: Found, scale: number, facing: CFrame }
type Piece = { part: BasePart, joint: EchoRig.Joint, rest: CFrame, size: Vector3 }

local function vector(at: { number }): Vector3
    return Vector3.new(at[1], at[2], at[3])
end

local function pivotOf(part: BasePart): Vector3
    -- The importer can bake a tilt into pivots: only where they are matters.
    return (part.CFrame * CFrame.new(part.PivotOffset.Position)).Position
end

-- What is in the place. The shoulders of its wings give its size, and the way it faces: the
-- importer turns some kits half round.
local function read(): Source?
    local folder = ReplicatedStorage:FindFirstChild("Art")
    local art = if folder ~= nil then folder:FindFirstChild(ART_NAME) else nil
    if art == nil then
        return nil
    end
    local found: Found = {}
    for _, descendant in art:GetDescendants() do
        if descendant:IsA("BasePart") and string.sub(descendant.Name, 1, #PREFIX) == PREFIX then
            found[string.sub(descendant.Name, #PREFIX + 1)] = descendant
        end
    end
    for _, joint in EchoRig.joints do
        if found[joint.name] == nil then
            warn(`Echo's art has no {PREFIX}{joint.name}: import it again. It is made of blocks until then.`)
            return nil
        end
    end
    local right, left = found.WingR_1, found.WingL_1
    if right == nil or left == nil then
        return nil
    end
    local across = pivotOf(right) - pivotOf(left)
    local apart = 0
    for _, joint in EchoRig.joints do
        if joint.name == "WingR_1" then
            apart = 2 * joint.at[1]
        end
    end
    local scale = apart / math.max(across.Magnitude, 0.001)
    if math.abs(scale - 1) < 0.02 then
        scale = 1
    end
    return {
        found = found,
        scale = scale,
        facing = if across.X < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity,
    }
end

-- A copy of a piece, and where it sits from its joint.
local function copy(from: Source, original: BasePart, name: string, parent: Instance): (BasePart, CFrame)
    local rest = (CFrame.new(pivotOf(original)) * from.facing):ToObjectSpace(original.CFrame)
    local part = original:Clone()
    part.Size *= from.scale
    EchoParts.quiet(part)
    part.Name = name
    part.Parent = parent
    return part, CFrame.new(rest.Position * from.scale) * rest.Rotation
end

-- The perch, `floor` being the floor under it. False without the art.
function EchoArt.perch(floor: CFrame, parent: Instance): boolean
    local source = read()
    local original = if source ~= nil then source.found[PERCH] else nil
    if source == nil or original == nil then
        return false
    end
    local part, rest = copy(source, original, PERCH, parent)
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
    local source = read()
    if source == nil then
        return nil
    end
    local parts: { BasePart } = {}
    local pieces: { Piece } = {}
    local made: { [string]: BasePart } = {}
    for _, joint in EchoRig.joints do
        local original: BasePart? = source.found[joint.name]
        if original ~= nil then
            local part, rest = copy(source, original, joint.name, folder)
            made[joint.name] = part
            table.insert(parts, part)
            local piece: Piece = { part = part, joint = joint, rest = rest, size = part.Size }
            table.insert(pieces, piece)
        end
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
