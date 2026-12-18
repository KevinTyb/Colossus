--!strict

--[[
    Place names floating over the world (Build.label, tagged "PlaceLabel"). They are
    drawn smaller on phones and shrink with distance, so a far-off name never covers
    the view, and they are hidden while a cutscene plays.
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
    for _, instance in CollectionService:GetTagged("PlaceLabel") do
        if not instance:IsA("BillboardGui") then
            continue
        end
        instance.Enabled = not hidden
        local adornee = instance.Adornee or instance.Parent
        if hidden or adornee == nil or not adornee:IsA("BasePart") then
            continue
        end
        local distance = (adornee.Position - eye).Magnitude
        local fade = math.clamp((distance - NEAR) / (FAR - NEAR), 0, 1)
        local scale = base * (1 - fade * (1 - FAR_SCALE))
        local width = instance:GetAttribute("BaseWidth")
        local height = instance:GetAttribute("BaseHeight")
        if type(width) == "number" and type(height) == "number" then
            instance.Size = UDim2.fromOffset(math.floor(width * scale), math.floor(height * scale))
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
