--!strict

--[[
    The notice board in the Camp (any part tagged "GuideBoard"): reading it opens the Journal
    on its Guide page. Purely local, so the server isn't involved.
]]

local CollectionService = game:GetService("CollectionService")

local JournalController = require(script.Parent.JournalController)

local TAG = "GuideBoard"
local PROMPT_DISTANCE = 12

local GuideController = {}

local function setUpBoard(instance: Instance)
    if not instance:IsA("BasePart") or instance:FindFirstChild("GuidePrompt") ~= nil then
        return
    end
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "GuidePrompt"
    prompt.ActionText = "Read"
    prompt.ObjectText = "Restorer's Guide"
    prompt.HoldDuration = 0
    prompt.MaxActivationDistance = PROMPT_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.Parent = instance
    prompt.Triggered:Connect(function()
        JournalController.open("Guide")
    end)
end

function GuideController.start()
    for _, instance in CollectionService:GetTagged(TAG) do
        setUpBoard(instance)
    end
    CollectionService:GetInstanceAddedSignal(TAG):Connect(setUpBoard)
end

return GuideController
