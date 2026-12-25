--!strict

-- What the Warden's sky and wind are both drawn with (WardenSky, WardenWind).

local UserInputService = game:GetService("UserInputService")

-- Big soft particles are heavy on a phone: it gets this share of them.
local TOUCH_SHARE = 0.5

local SkyParts = {}

SkyParts.Smoke = "rbxasset://textures/particles/smoke_main.dds"

-- 1, or less on a touch screen: how much of the weather this device draws.
function SkyParts.share(): number
    return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then TOUCH_SHARE else 1
end

-- An unseen, untouchable part to hang weather on.
function SkyParts.quiet(name: string, size: Vector3, at: CFrame, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Transparency = 1
    part.Size = size
    part.CFrame = at
    part.Parent = parent
    return part
end

return SkyParts
