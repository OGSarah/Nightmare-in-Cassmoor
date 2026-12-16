-- GameManager: entry point for the server. Starts each game system in order.
local ServerScriptService = game:GetService("ServerScriptService")

local CowSystem = require(ServerScriptService.CowSystem)
local Inventory = require(ServerScriptService.Inventory)
local LureSystem = require(ServerScriptService.LureSystem)
local RitualSystem = require(ServerScriptService.RitualSystem)

Inventory.Init()
LureSystem.Init()
RitualSystem.Init()
CowSystem.Init()

print("[GameManager] Nightmare in Cassmoor server started")
