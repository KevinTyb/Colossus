--!strict

--[[
    Swapping between the weapon and the Restorer's Pick (ToolConfig). Key 1 draws the
    weapon, key 2 takes out the pick, and the Swap button (touch) or D-pad right
    (gamepad) switches between them. The server builds both and hangs the one not in
    use on the back; mining and striking also swap by themselves.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ToolConfig = require(Shared:WaitForChild("Config"):WaitForChild("ToolConfig"))

local Cinematic = require(script.Parent.Cinematic)
local TouchButtons = require(script.Parent.TouchButtons)

local ACTION_WEAPON = "ColossusDrawWeapon"
local ACTION_PICK = "ColossusDrawPick"
local ACTION_SWAP = "ColossusSwapTool"

local ToolController = {}

local swapRemote: RemoteEvent? = nil

-- What the local character holds now.
function ToolController.held(): ToolConfig.HeldTool
    local character = Players.LocalPlayer.Character
    return ToolConfig.held(if character ~= nil then character:GetAttribute(ToolConfig.Attribute) else nil)
end

-- Asks for `tool` in the hand.
function ToolController.hold(tool: ToolConfig.HeldTool)
    local remote = swapRemote
    if remote ~= nil and ToolController.held() ~= tool then
        remote:FireServer(tool)
    end
end

--[[
    Draws the weapon and waits (up to half a second) until the server has put it in the
    hand. Returns at once if it's already there.
]]
function ToolController.drawWeapon()
    if ToolController.held() == "Weapon" then
        return
    end
    ToolController.hold("Weapon")
    local deadline = os.clock() + 0.5
    while ToolController.held() ~= "Weapon" and os.clock() < deadline do
        task.wait()
    end
    -- One more frame, so the rebuilt sword has arrived with the attribute.
    task.wait()
end

local function onAction(name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
    if state ~= Enum.UserInputState.Begin or Cinematic.isPlaying() then
        return Enum.ContextActionResult.Pass
    end
    if name == ACTION_WEAPON then
        ToolController.hold("Weapon")
    elseif name == ACTION_PICK then
        ToolController.hold("Pick")
    else
        ToolController.hold(if ToolController.held() == "Pick" then "Weapon" else "Pick")
    end
    return Enum.ContextActionResult.Pass
end

function ToolController.start(remotes: Folder)
    swapRemote = remotes:WaitForChild(Remotes.SwapTool) :: RemoteEvent
    ContextActionService:BindAction(ACTION_WEAPON, onAction, false, Enum.KeyCode.One)
    ContextActionService:BindAction(ACTION_PICK, onAction, false, Enum.KeyCode.Two)
    ContextActionService:BindAction(ACTION_SWAP, onAction, false, Enum.KeyCode.DPadRight)
    TouchButtons.add("Swap", "IconPick", function(_name: string, state: Enum.UserInputState, input: InputObject)
        return onAction(ACTION_SWAP, state, input)
    end)
end

return ToolController
