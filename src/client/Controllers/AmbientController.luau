--!strict

-- Small client-side ambience: turns parts that have a "SpinSecondsPerTurn" attribute (the Camp waterwheel).

local RunService = game:GetService("RunService")

local AmbientController = {}

function AmbientController.start()
    local spinners: { [BasePart]: { origin: CFrame, seconds: number } } = {}

    local function track(instance: Instance)
        if instance:IsA("BasePart") then
            local seconds = instance:GetAttribute("SpinSecondsPerTurn")
            if type(seconds) == "number" and seconds > 0 and spinners[instance] == nil then
                spinners[instance] = { origin = instance.CFrame, seconds = seconds }
            end
        end
    end

    for _, descendant in workspace:GetDescendants() do
        track(descendant)
    end
    workspace.DescendantAdded:Connect(track)

    RunService.RenderStepped:Connect(function()
        local now = os.clock()
        for part, spin in spinners do
            if part.Parent == nil then
                spinners[part] = nil
            else
                part.CFrame = spin.origin * CFrame.Angles((now / spin.seconds) * math.pi * 2, 0, 0)
            end
        end
    end)
end

return AmbientController
