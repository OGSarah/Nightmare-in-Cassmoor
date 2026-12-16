-- GameManager: entry point for the server. Starts each game system in order.
local ServerScriptService = game:GetService("ServerScriptService")

local CowSystem = require(ServerScriptService.CowSystem)
local GhostDeerHerd = require(ServerScriptService.GhostDeerHerd)
local Inventory = require(ServerScriptService.Inventory)
local LairDoor = require(ServerScriptService.LairDoor)
local LairGiants = require(ServerScriptService.LairGiants)
local LureSystem = require(ServerScriptService.LureSystem)
local OwlSystem = require(ServerScriptService.OwlSystem)
local PetSystem = require(ServerScriptService.PetSystem)
local RitualSystem = require(ServerScriptService.RitualSystem)

Inventory.Init()
LureSystem.Init()
RitualSystem.Init()
CowSystem.Init()
PetSystem.Init()
LairDoor.Init()
LairGiants.Init()
OwlSystem.Init()
GhostDeerHerd.Init()

print("[GameManager] Nightmare in Cassmoor server started")
