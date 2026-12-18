--!strict

--[[
    Builds the M1 greybox at server start, unless the place already has a
    Workspace.Greybox (for example once geometry is built in Studio instead).
    Also removes the template Baseplate so it doesn't cover the valley.
]]

local Lighting = game:GetService("Lighting")

local CollisionGroups = require(script.Parent.Parent.World.CollisionGroups)
local Greybox = require(script.Parent.Parent.World.Greybox)

local WorldService = {}

local function setUpLighting()
    Lighting.ClockTime = 14.5
    Lighting.Brightness = 2.5
    if Lighting:FindFirstChildOfClass("Atmosphere") == nil then
        local atmosphere = Instance.new("Atmosphere")
        atmosphere.Density = 0.28
        atmosphere.Haze = 1.2
        atmosphere.Color = Color3.fromHex("#8FD3F0")
        atmosphere.Decay = Color3.fromHex("#FFE6A8")
        atmosphere.Parent = Lighting
    end
end

function WorldService.start()
    -- Before anything is built: the world and the enemies put parts in these groups.
    CollisionGroups.setUp()
    if workspace:FindFirstChild(Greybox.FolderName) ~= nil then
        return
    end
    local baseplate = workspace:FindFirstChild("Baseplate")
    if baseplate ~= nil and baseplate:IsA("BasePart") then
        baseplate:Destroy()
    end
    local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
    if spawn ~= nil then
        spawn:Destroy()
    end
    setUpLighting()
    Greybox.build(workspace)
end

return WorldService
