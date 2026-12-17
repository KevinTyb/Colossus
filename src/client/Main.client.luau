--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Controllers = script.Parent:WaitForChild("Controllers")
local AmbientController = require(Controllers:WaitForChild("AmbientController"))
local ColossusController = require(Controllers:WaitForChild("ColossusController"))
local CombatController = require(Controllers:WaitForChild("CombatController"))
local CraftingController = require(Controllers:WaitForChild("CraftingController"))
local FirstSightController = require(Controllers:WaitForChild("FirstSightController"))
local GuideController = require(Controllers:WaitForChild("GuideController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local ScannerController = require(Controllers:WaitForChild("ScannerController"))
local SprintController = require(Controllers:WaitForChild("SprintController"))
local StateController = require(Controllers:WaitForChild("StateController"))

local remotes = ReplicatedStorage:WaitForChild(Remotes.FolderName) :: Folder

StateController.start(remotes)
HudController.start(remotes)
ColossusController.start(remotes)
CraftingController.start(remotes)
ScannerController.start(remotes)
CombatController.start(remotes)
FirstSightController.start(remotes)
AmbientController.start()
GuideController.start()
SprintController.start()

-- Tell the server we're listening, so it sends our state.
local clientReady = remotes:WaitForChild(Remotes.ClientReady) :: RemoteEvent
clientReady:FireServer()

print(`[Client] {GameConfig.Name} {GameConfig.Version} ready`)
