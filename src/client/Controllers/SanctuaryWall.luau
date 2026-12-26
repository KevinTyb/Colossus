--!strict

--[[
    The wall that shifts, on this screen (M4, docs 18-Echo.md): each player has their own,
    because each has played their own songs. Shared/World/FeatherWall says where every feather
    is; this builds them, moves them, lights the shafts in them, and makes the noise of it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatherWall = require(Shared:WaitForChild("World"):WaitForChild("FeatherWall"))
local Sanctuary = require(Shared:WaitForChild("World"):WaitForChild("Sanctuary"))
local Sfx = require(Shared:WaitForChild("Config"):WaitForChild("Sfx"))

local ArtKit = require(script.Parent.ArtKit)
local SanctuaryKit = require(script.Parent.SanctuaryKit)
local SkyParts = require(script.Parent.SkyParts)
local SoundPlayer = require(script.Parent.SoundPlayer)

local hex = Color3.fromHex
local STONES = { hex("#EFE4D6"), hex("#E6D8CA"), hex("#F3EADD") }
local BARB = hex("#D2C2B4")
-- A shaft before its song has been played, and after.
local DULL, LIT = hex("#8E7A55"), hex("#FFE3A0")
-- The stone in the middle of the lock is the only thing here with the colour of the valley.
local LOCK_DULL, LOCK_LIT = hex("#2B5F5A"), hex("#3EF2D0")
-- How much dust comes off the wall while it moves (a second), and where from.
local DUST_RATE = 9
local WING_HIGH = { 24, 20, 14 }

type Moving = {
    piece: FeatherWall.Piece,
    -- Everything it is made of, and where each part sits from its joint.
    parts: { { part: BasePart, rest: CFrame } },
    shafts: { BasePart },
    -- Whether it is on its way.
    moves: boolean,
}

export type Wall = {
    folder: Folder,
    -- The foot of the wall's middle, on the front of it, facing out (+Z).
    origin: CFrame,
    pieces: { Moving },
    -- The dust for each song's part of it.
    dust: { ParticleEmitter },
    -- What stops you walking through it, until the doorway opens.
    door: BasePart,
}

local SanctuaryWall = {}

local function block(name: string, size: Vector3, color: Color3, parent: Instance): Part
    local made = SkyParts.quiet(name, size, CFrame.identity, parent)
    made.Transparency = 0
    made.CastShadow = true
    made.Color = color
    made.Material = Enum.Material.Marble
    return made
end

-- A feather out of blocks: a blade that narrows to its tip, with barbs across it and a shaft of
-- light down the middle. The lock is a square stone set on its corner.
local function fromBlocks(moving: Moving, index: number, folder: Folder)
    local kind = moving.piece.kind
    local size, thick = FeatherWall.sizes[kind], FeatherWall.Thick
    local color = STONES[index % #STONES + 1]
    local function add(part: BasePart, rest: CFrame)
        table.insert(moving.parts, { part = part, rest = rest })
    end
    local function shaft(wide: number, high: number, y: number)
        local part = block("WallShaft", Vector3.new(wide, high, 0.2), DULL, folder)
        SanctuaryKit.glowing(part, DULL)
        table.insert(moving.shafts, part)
        add(part, CFrame.new(0, y, thick / 2))
    end
    if kind == "Lock" then
        local across = size.wide * 0.8
        local turned = CFrame.Angles(0, 0, math.pi / 4)
        add(block("WallLock", Vector3.new(across, across, thick), color, folder), turned)
        add(block("WallLock", Vector3.new(across * 0.7, across * 0.7, thick + 0.3), BARB, folder), turned)
        shaft(0.35, size.wide * 0.9, 0)
        return
    end
    local long = size.up + size.down
    local blade, tip = long * 0.82, long * 0.18
    add(
        block("WallFeather", Vector3.new(size.wide, blade, thick), color, folder),
        CFrame.new(0, size.up - blade / 2, 0)
    )
    add(
        block("WallFeather", Vector3.new(size.wide * 0.6, tip, thick), color, folder),
        CFrame.new(0, size.up - blade - tip / 2, 0)
    )
    local barbs = math.floor(blade / 2.4)
    for i = 1, barbs do
        for _, side in { -1, 1 } do
            local lean = CFrame.Angles(0, 0, side * math.rad(28))
            local barb = block("WallBarb", Vector3.new(size.wide * 0.44, 0.22, 0.16), BARB, folder)
            barb.CastShadow = false
            add(barb, CFrame.new(side * size.wide * 0.23, size.up - i * 2.4 + 0.8, thick / 2) * lean)
        end
    end
    shaft(0.34, long * 0.9, size.up - long * 0.48)
end

local function fromArt(kit: ArtKit.Kit, moving: Moving, folder: Folder)
    local name = SanctuaryKit.WallPrefix .. moving.piece.name
    local stone, rest = ArtKit.copy(kit, name, folder)
    local shaft, shaftRest = ArtKit.copy(kit, name .. SanctuaryKit.Glow, folder)
    SanctuaryKit.glowing(shaft, DULL)
    table.insert(moving.parts, { part = stone, rest = rest })
    table.insert(moving.parts, { part = shaft, rest = shaftRest })
    table.insert(moving.shafts, shaft)
end

local function dustOver(at: CFrame, folder: Folder): ParticleEmitter
    local part = SkyParts.quiet("WallDust", Vector3.new(FeatherWall.Half * 1.8, 1, 2), at, folder)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SkyParts.Smoke
    emitter.Color = ColorSequence.new(hex("#EADCCB"))
    emitter.LightInfluence = 0.7
    emitter.Size = NumberSequence.new(0.8, 4)
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.15, 0.6),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Lifetime = NumberRange.new(1.6, 2.8)
    emitter.Speed = NumberRange.new(0.5, 2)
    emitter.SpreadAngle = Vector2.new(180, 40)
    emitter.Acceleration = Vector3.new(0, -5, 0)
    emitter.Drag = 1
    emitter.Rate = DUST_RATE * SkyParts.share()
    emitter.Enabled = false
    emitter.Parent = part
    return emitter
end

-- `floor` is the crystal's place on the floor.
function SanctuaryWall.build(floor: CFrame, parent: Instance): Wall
    local folder = Instance.new("Folder")
    folder.Name = "SanctuaryWall"
    folder.Parent = parent
    local wanted: { string } = {}
    for _, piece in FeatherWall.pieces do
        table.insert(wanted, SanctuaryKit.WallPrefix .. piece.name)
        table.insert(wanted, SanctuaryKit.WallPrefix .. piece.name .. SanctuaryKit.Glow)
    end
    local kit = SanctuaryKit.read(wanted)
    local pieces: { Moving } = {}
    for i, piece in FeatherWall.pieces do
        local moving: Moving = { piece = piece, parts = {}, shafts = {}, moves = false }
        if kit ~= nil then
            fromArt(kit, moving, folder)
        else
            fromBlocks(moving, i, folder)
        end
        table.insert(pieces, moving)
    end
    local origin = floor * CFrame.new(0, 0, Sanctuary.WallZ)
    local dust: { ParticleEmitter } = {}
    for song in FeatherWall.seconds do
        dust[song] = dustOver(origin * CFrame.new(0, WING_HIGH[song], 2), folder)
    end
    -- (The stone beside it is the server's, the same for everybody.)
    local way = FeatherWall.Door
    local door = SkyParts.quiet("WallDoor", Vector3.new(way.wide, way.point, 3), origin, folder)
    door.CFrame = origin * CFrame.new(0, way.point / 2, -1.2)
    door.CanCollide = true
    -- (The camera must not go in among the feathers.)
    for _, moving in pieces do
        for _, held in moving.parts do
            held.part.CanCollide = table.find(moving.shafts, held.part) == nil
        end
    end
    return { folder = folder, origin = origin, pieces = pieces, dust = dust, door = door }
end

-- Shows it with each song's part of it this far along (0 to 1). `quietly`: it is simply so, and
-- nothing is heard.
function SanctuaryWall.update(wall: Wall, played: { number }, quietly: boolean?)
    for _, moving in wall.pieces do
        local piece = moving.piece
        local share = played[piece.song]
        local pose = FeatherWall.pose(piece, share)
        local at = wall.origin * CFrame.new(pose.x, pose.y, pose.z) * CFrame.Angles(0, 0, pose.roll)
        for _, held in moving.parts do
            held.part.CFrame = at * held.rest
        end
        local dull, lit = DULL, LIT
        if piece.kind == "Lock" then
            dull, lit = LOCK_DULL, LOCK_LIT
        end
        for _, shaft in moving.shafts do
            shaft.Color = dull:Lerp(lit, math.min(share * 3, 1))
        end
        local moves = pose.gone > 0.01 and pose.gone < 0.97
        if moves ~= moving.moves then
            moving.moves = moves
            if not quietly then
                SoundPlayer.play(if moves then Sfx.sanctuary.loosen else Sfx.sanctuary.settle, at.Position, 0.7)
            end
        end
    end
    for song, emitter in wall.dust do
        emitter.Enabled = played[song] > 0.02 and played[song] < 0.9
    end
    wall.door.CanCollide = played[#played] < FeatherWall.OpenAt
end

return SanctuaryWall
