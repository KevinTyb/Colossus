--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local Services = script.Parent.Services
local ArchiveService = require(Services.ArchiveService)
local AreaService = require(Services.AreaService)
local BossService = require(Services.BossService)
local CombatService = require(Services.CombatService)
local CraftingService = require(Services.CraftingService)
local DiscoveryService = require(Services.DiscoveryService)
local EnemyService = require(Services.EnemyService)
local GauntletService = require(Services.GauntletService)
local Net = require(Services.Net)
local PlayerDataService = require(Services.PlayerDataService)
local ResourceNodeService = require(Services.ResourceNodeService)
local RestorationService = require(Services.RestorationService)
local ScannerService = require(Services.ScannerService)
local ShaftService = require(Services.ShaftService)
local WorldService = require(Services.WorldService)
local XpOrbService = require(Services.XpOrbService)

-- Order matters: remotes first, then the world, then the services that use both.
Net.start()
WorldService.start()
PlayerDataService.start()
ResourceNodeService.start()
RestorationService.start()
CraftingService.start()
GauntletService.start()
ScannerService.start()
DiscoveryService.start()
XpOrbService.start()
EnemyService.start()
BossService.start()
ShaftService.start()
ArchiveService.start()
CombatService.start()
AreaService.start()

print(`[Server] {GameConfig.Name} {GameConfig.Version} started in {GameConfig.StartingRegion}`)
