--!strict

--[[
    The message Echo has kept (M4, docs 18-Echo.md), as pictures drawn in light over the
    crystal: each is drawn line by line, moves while its words are on the screen, and goes out
    again. The pictures are World/LightPictures.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LightPictures = require(Shared:WaitForChild("World"):WaitForChild("LightPictures"))

local PALE, GOLD = Color3.fromHex("#9FF5E6"), Color3.fromHex("#FFC75E")
-- Studs for 1 across a picture, and how thick its lines are.
local BIG, THICK = 9, 0.2
-- The share of its time a picture takes to be drawn, and to go out.
local DRAWN, GONE = 0.3, 0.12
-- How many lines are being drawn at once.
local AT_ONCE = 5

export type Message = {
    folder: Folder,
    -- The middle of the pictures, facing whoever reads them (+Z).
    middle: CFrame,
    lines: { BasePart },
}

local EchoMessage = {}

function EchoMessage.build(middle: CFrame, parent: Instance): Message
    local folder = Instance.new("Folder")
    folder.Name = "EchoMessage"
    folder.Parent = parent
    local most = 0
    for _, id: LightPictures.PictureId in LightPictures.ids do
        most = math.max(most, #LightPictures.draw(id, 0))
    end
    local lines: { BasePart } = {}
    for _ = 1, most do
        local part = Instance.new("Part")
        part.Name = "MessageLight"
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        part.CastShadow = false
        part.Material = Enum.Material.Neon
        part.Transparency = 1
        part.Size = Vector3.new(THICK, THICK, THICK)
        part.CFrame = middle
        part.Parent = folder
        table.insert(lines, part)
    end
    return { folder = folder, middle = middle, lines = lines }
end

-- `share` of this picture's time has gone (0 to 1).
function EchoMessage.show(message: Message, id: LightPictures.PictureId, share: number)
    local strokes = LightPictures.draw(id, share)
    local drawn = math.clamp(share / DRAWN, 0, 1) * (#strokes + AT_ONCE)
    local out = math.clamp((share - 1 + GONE) / GONE, 0, 1)
    local flicker = 0.04 * math.sin(os.clock() * 13)
    for i, part in message.lines do
        local stroke = strokes[i]
        local k = if stroke ~= nil then math.clamp((drawn - i) / AT_ONCE, 0, 1) else 0
        if stroke == nil or k <= 0 or out >= 1 then
            part.Transparency = 1
            continue
        end
        local dx, dy = (stroke.x2 - stroke.x1) * k, (stroke.y2 - stroke.y1) * k
        local long = math.sqrt(dx * dx + dy * dy) * BIG
        part.Size = Vector3.new(long + THICK * 0.7, THICK, THICK)
        part.CFrame = message.middle
            * CFrame.new((stroke.x1 + dx / 2) * BIG, (stroke.y1 + dy / 2) * BIG, 0)
            * CFrame.Angles(0, 0, math.atan2(dy, dx))
        part.Color = if stroke.gold then GOLD else PALE
        part.Transparency = math.clamp(0.06 + flicker + out, 0, 1)
    end
end

function EchoMessage.clear(message: Message)
    for _, part in message.lines do
        part.Transparency = 1
    end
end

function EchoMessage.destroy(message: Message)
    message.folder:Destroy()
end

return EchoMessage
