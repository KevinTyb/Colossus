--!strict

--[[
    The Ancient Access Key, a brass feather, in your left hand as you wind Echo up with it (M4,
    docs 18-Echo.md). You are stood behind the owl with your arm held out so that your hand is
    at the keyhole; the key goes in and turns, and your hand turns with it.

    R15 only: with any other body the key turns by itself.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ArmPose = require(script.Parent.ArmPose)

local hex = Color3.fromHex
local BRASS, BRASS_PALE, BRASS_DARK = hex("#C9953F"), hex("#EBC77A"), hex("#7D5A2A")
-- How far behind the hole your hand is, once the key is in, and how far the key is drawn back
-- before that (studs).
local HAND, DRAWN = 0.62, 0.7
-- Your hand turns a key this far, and then takes hold of it again (degrees).
local WRIST = 80

type Piece = { part: BasePart, at: CFrame }

export type Key = {
    folder: Folder,
    pieces: { Piece },
    hole: CFrame,
    character: Model?,
    shoulder: ArmPose.Joint?,
    wrist: ArmPose.Joint?,
    -- How your arm is held (degrees forward from hanging down).
    pitch: number,
    -- Set by `update`, for the arm.
    raised: number,
    turned: number,
    connection: RBXScriptConnection?,
}

local EchoKey = {}

local function partIn(character: Model, name: string): BasePart?
    local found = character:FindFirstChild(name)
    if found ~= nil and found:IsA("BasePart") then
        return found
    end
    return nil
end

--[[
    `hole` is the keyhole, facing the way the key goes in (-Z). Stands you behind it, on the
    floor you are on, and gives you the key.
]]
function EchoKey.take(hole: CFrame, parent: Instance): Key
    local folder = Instance.new("Folder")
    folder.Name = "EchoKey"
    folder.Parent = parent
    local pieces: { Piece } = {}
    local function add(size: Vector3, color: Color3, at: CFrame)
        local part = Instance.new("Part")
        part.Name = "Key"
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        part.Material = Enum.Material.SmoothPlastic
        part.Size = size
        part.Color = color
        part.Parent = folder
        local piece: Piece = { part = part, at = at }
        table.insert(pieces, piece)
    end
    -- Its tip is in the hole, and the feather stands out behind.
    add(Vector3.new(0.05, 0.05, 0.6), BRASS, CFrame.new(0, 0, 0.18))
    add(Vector3.new(0.05, 0.12, 0.05), BRASS_DARK, CFrame.new(0, -0.05, -0.06))
    add(Vector3.new(0.11, 0.11, 0.06), BRASS_DARK, CFrame.new(0, 0, 0.36))
    for i, long in { 0.2, 0.27, 0.27, 0.2 } do
        for _, side in { -1, 1 } do
            add(
                Vector3.new(0.035, long, 0.075),
                if i % 2 == 0 then BRASS_PALE else BRASS,
                CFrame.new(0, 0, 0.4 + 0.075 * i)
                    * CFrame.Angles(math.rad(side * 38), 0, 0)
                    * CFrame.new(0, side * long / 2, 0)
            )
        end
    end

    local key: Key = {
        folder = folder,
        pieces = pieces,
        hole = hole,
        character = nil,
        shoulder = nil,
        wrist = nil,
        pitch = 90,
        raised = 0,
        turned = 0,
        connection = nil,
    }
    local character = Players.LocalPlayer.Character
    local root = if character ~= nil then partIn(character, "HumanoidRootPart") else nil
    if character == nil or root == nil then
        return key
    end
    local torso = partIn(character, "UpperTorso")
    local upper, lower = partIn(character, "LeftUpperArm"), partIn(character, "LeftLowerArm")
    local hand = partIn(character, "LeftHand")
    local out, down, back = 0, 0, 2.2
    if torso ~= nil and upper ~= nil and lower ~= nil and hand ~= nil then
        -- From your middle to your shoulder, and how long your arm is.
        out = torso.Size.X / 2 + upper.Size.X / 2
        local shoulder = root.CFrame:PointToObjectSpace(torso.CFrame * Vector3.new(0, torso.Size.Y / 2, 0)).Y - 0.25
        local long = (upper.Size.Y + lower.Size.Y + hand.Size.Y) * 0.86
        -- Held out straight, so that your hand comes to the height of the hole.
        down = math.clamp(hole.Position.Y - (root.Position.Y + shoulder), -long * 0.8, long * 0.8)
        back = math.sqrt(long * long - down * down)
        key.pitch = 90 + math.deg(math.asin(down / long))
        key.character = character
        key.shoulder = ArmPose.joint(character, "LeftUpperArm", "LeftShoulder")
        key.wrist = ArmPose.joint(character, "LeftHand", "LeftWrist")
    end
    local at = hole * Vector3.new(out, 0, HAND + back)
    local look = hole.LookVector
    root.CFrame = CFrame.lookAlong(Vector3.new(at.X, root.Position.Y, at.Z), Vector3.new(look.X, 0, look.Z).Unit)
    key.connection = RunService.Stepped:Connect(function()
        ArmPose.add(key.shoulder, CFrame.Angles(math.rad(key.pitch) * key.raised, 0, 0))
        ArmPose.add(key.wrist, CFrame.Angles(0, math.rad(key.turned), 0))
    end)
    return key
end

-- How far your arm is up (0 to 1), how far the key is in (0 to 1), how far it has turned
-- (degrees), and how far into this turn your hand is (0 to 1, and back to 0 as it lets go).
function EchoKey.update(key: Key, raised: number, inLock: number, turned: number, hand: number)
    key.raised = raised
    key.turned = WRIST * (hand - 0.5) * raised
    local at = key.hole
        * CFrame.new(0, -1.6 * (1 - raised), DRAWN * (1 - inLock) + 0.5 * (1 - raised))
        * CFrame.Angles(0, 0, math.rad(-turned))
    for _, piece in key.pieces do
        piece.part.CFrame = at * piece.at
        piece.part.Transparency = 1 - math.clamp(raised * 3 - 1, 0, 1)
    end
end

-- Lets go of it: your arm comes down, and the key stays in the lock until its folder goes.
function EchoKey.letGo(key: Key)
    local connection = key.connection
    if connection ~= nil then
        connection:Disconnect()
        key.connection = nil
        ArmPose.add(key.shoulder, CFrame.new())
        ArmPose.add(key.wrist, CFrame.new())
    end
end

return EchoKey
