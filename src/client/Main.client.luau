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
local AreaController = require(Controllers:WaitForChild("AreaController"))
local BladeAwakening = require(Controllers:WaitForChild("BladeAwakening"))
local ColossusController = require(Controllers:WaitForChild("ColossusController"))
local CombatController = require(Controllers:WaitForChild("CombatController"))
local CraftingController = require(Controllers:WaitForChild("CraftingController"))
local DialogueController = require(Controllers:WaitForChild("DialogueController"))
local EnemyAnimator = require(Controllers:WaitForChild("EnemyAnimator"))
local EnemyFxController = require(Controllers:WaitForChild("EnemyFxController"))
local FirstSightController = require(Controllers:WaitForChild("FirstSightController"))
local GuideController = require(Controllers:WaitForChild("GuideController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local JournalController = require(Controllers:WaitForChild("JournalController"))
local LockOnController = require(Controllers:WaitForChild("LockOnController"))
local MusicController = require(Controllers:WaitForChild("MusicController"))
local PlaceLabels = require(Controllers:WaitForChild("PlaceLabels"))
local JumpController = require(Controllers:WaitForChild("JumpController"))
local ScannerController = require(Controllers:WaitForChild("ScannerController"))
local ShaftController = require(Controllers:WaitForChild("ShaftController"))
local SprintController = require(Controllers:WaitForChild("SprintController"))
local SwordAnimation = require(Controllers:WaitForChild("SwordAnimation"))
local SwordAuraController = require(Controllers:WaitForChild("SwordAuraController"))
local StateController = require(Controllers:WaitForChild("StateController"))
local TouchPromptController = require(Controllers:WaitForChild("TouchPromptController"))
local WeatherController = require(Controllers:WaitForChild("WeatherController"))
local XpOrbController = require(Controllers:WaitForChild("XpOrbController"))

local remotes = ReplicatedStorage:WaitForChild(Remotes.FolderName) :: Folder

StateController.start(remotes)
HudController.start(remotes)
ColossusController.start(remotes)
CraftingController.start(remotes)
ScannerController.start(remotes)
JournalController.start(remotes)
CombatController.start(remotes)
LockOnController.start()
EnemyAnimator.start()
EnemyFxController.start(remotes)
XpOrbController.start(remotes)
FirstSightController.start(remotes)
AmbientController.start()
WeatherController.start()
MusicController.start()
AreaController.start()
ShaftController.start()
GuideController.start()
SprintController.start()
JumpController.start()
TouchPromptController.start()
PlaceLabels.start()
DialogueController.start(remotes)
SwordAnimation.start()
SwordAuraController.start()
BladeAwakening.start(remotes)

-- Tell the server we're listening, so it sends our state.
local clientReady = remotes:WaitForChild(Remotes.ClientReady) :: RemoteEvent
clientReady:FireServer()

print(`[Client] {GameConfig.Name} {GameConfig.Version} ready`)
