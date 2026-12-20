--!strict

--[[
    Place names floating over the world (Build.label, tagged "PlaceLabel"). They are
    drawn smaller on phones and shrink with distance, so a far-off name never covers
    the view, and they are hidden while a cutscene plays. When names overlap on screen,
    only the nearest one shows; names past SHOW_DISTANCE stay hidden.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"):WaitForChild("HudLayout"))

-- Names start shrinking past NEAR studs and reach FAR_SCALE of their size by FAR.
local NEAR = 50
local FAR = 220
local FAR_SCALE = 0.45
-- Phones draw them a bit smaller again than the HUD scale alone.
local PHONE_EXTRA = 0.8
local UPDATE_EVERY = 0.25
-- Names further than this are not drawn at all (a label's own MaxDistance can be shorter).
local SHOW_DISTANCE = 140
-- Extra gap in pixels kept between two names before the further one hides.
local OVERLAP_PAD = 6

type Rect = { left: number, top: number, right: number, bottom: number }

local function overlaps(a: Rect, b: Rect): boolean
    return a.left < b.right + OVERLAP_PAD
        and b.left < a.right + OVERLAP_PAD
        and a.top < b.bottom + OVERLAP_PAD
        and b.top < a.bottom + OVERLAP_PAD
end

local PlaceLabels = {}

local hidden = false

local function screenScale(camera: Camera): number
    local viewport = camera.ViewportSize
    local layout = HudLayout.compute(viewport.X, viewport.Y)
    return layout.scale * (if layout.compact then PHONE_EXTRA else 1)
end

local function update()
    local camera = workspace.CurrentCamera
    if camera == nil then
        return
    end
    local base = screenScale(camera)
    local eye = camera.CFrame.Position
    type Entry = { gui: BillboardGui, part: BasePart, distance: number }
    local entries: { Entry } = {}
    for _, instance in CollectionService:GetTagged("PlaceLabel") do
        if not instance:IsA("BillboardGui") then
            continue
        end
        local adornee = instance.Adornee or instance.Parent
        if hidden or adornee == nil or not adornee:IsA("BasePart") then
            instance.Enabled = false
            continue
        end
        local distance = (adornee.Position - eye).Magnitude
        if distance > math.min(SHOW_DISTANCE, instance.MaxDistance) then
            instance.Enabled = false
            continue
        end
        table.insert(entries, { gui = instance, part = adornee, distance = distance })
    end
    -- Nearest first, so a nearer name always wins the space on screen.
    table.sort(entries, function(a: Entry, b: Entry): boolean
        return a.distance < b.distance
    end)
    local taken: { Rect } = {}
    for _, entry in entries do
        local gui = entry.gui
        local fade = math.clamp((entry.distance - NEAR) / (FAR - NEAR), 0, 1)
        local scale = base * (1 - fade * (1 - FAR_SCALE))
        local width = gui:GetAttribute("BaseWidth")
        local height = gui:GetAttribute("BaseHeight")
        local w, h = gui.Size.X.Offset, gui.Size.Y.Offset
        if type(width) == "number" and type(height) == "number" then
            w, h = math.floor(width * scale), math.floor(height * scale)
            gui.Size = UDim2.fromOffset(w, h)
        end
        local point, onScreen = camera:WorldToViewportPoint(entry.part.Position + gui.StudsOffset)
        if not onScreen then
            gui.Enabled = false
            continue
        end
        local rect: Rect =
            { left = point.X - w / 2, right = point.X + w / 2, top = point.Y - h / 2, bottom = point.Y + h / 2 }
        local clear = true
        for _, other in taken do
            if overlaps(rect, other) then
                clear = false
                break
            end
        end
        gui.Enabled = clear
        if clear then
            table.insert(taken, rect)
        end
    end
end

-- Hides every place name (cutscenes), or shows them again.
function PlaceLabels.setHidden(value: boolean)
    hidden = value
    update()
end

function PlaceLabels.start()
    local elapsed = 0
    RunService.Heartbeat:Connect(function(dt: number)
        elapsed += dt
        if elapsed >= UPDATE_EVERY then
            elapsed = 0
            update()
        end
    end)
    return nil
end

return PlaceLabels
