--!strict

--[[
    What Echo is on this screen, whichever way it is made: from the art (EchoArt) or from
    blocks while the art isn't in the place (EchoBlocks). EchoBody uses either.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EchoScenes = require(Shared:WaitForChild("Config"):WaitForChild("EchoScenes"))

export type Body = {
    folder: Folder,
    parts: { BasePart },
    -- What is lit: the light in its chest, and its eyes with how bright each can be.
    core: BasePart,
    eyes: { { part: BasePart, share: number, isLeft: boolean } },
    lamp: PointLight,
    -- How much of it can be seen, and how much of a piece that hides by itself (its lids).
    shown: number,
    seen: { [BasePart]: number },
    -- Where its head is (its neck, looking the way it looks).
    looks: CFrame,
    -- Puts every piece in its place: its feet at a point, in a pose, `beats` into its wings'
    -- beating and that much of it. Returns where its neck is.
    move: (feet: CFrame, pose: EchoScenes.Pose, beats: number, much: number) -> CFrame,
    -- The hole for the key while it sleeps with its feet there, looking into its back.
    keyhole: (feet: CFrame) -> CFrame,
}

local EchoParts = {}

EchoParts.Light, EchoParts.Unlit = Color3.fromHex("#7CF5DC"), Color3.fromHex("#1C2F30")

-- Only looked at: nothing hits it, and it hits nothing.
function EchoParts.quiet(part: BasePart)
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
end

function EchoParts.glowing(part: BasePart)
    part.Material = Enum.Material.Neon
    part.Color = EchoParts.Unlit
    part.CastShadow = false
end

function EchoParts.lampOn(core: BasePart): PointLight
    local lamp = Instance.new("PointLight")
    lamp.Color = EchoParts.Light
    lamp.Range = 9
    lamp.Brightness = 0
    lamp.Shadows = false
    lamp.Parent = core
    return lamp
end

-- It trembles about its feet.
function EchoParts.shaken(feet: CFrame, shake: number): CFrame
    local clock = os.clock()
    return feet
        * CFrame.new(0.02 * shake * math.sin(clock * 71), 0, 0)
        * CFrame.Angles(0, 0, math.rad(3.2) * shake * math.sin(clock * 58))
end

return EchoParts
