-- OpeningScene: what happens when someone finds the strange black book.
-- Once per server, the first time the BlackBook is picked up:
--   * the workspace attribute NightmareStarted is set. From then on night
--     falls (RitualAtmosphere), the candles and the lighter can be picked up
--     (Inventory), Santa and Rudolph can be woken in their lair (LairGiants)
--     and the black book can be opened with B or its HUD button (QuestLog);
--   * everyone sees the opening scene (Story "Nightmare", played by
--     Story.client): the lights flicker, sleigh bells ring far away, Evil
--     Santa laughs, the screen flashes red and the captions tell what happened;
--   * when it's over, the black book opens for the player who found it, and
--     the other player is told where to find it.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterSelect = require(ServerScriptService.CharacterSelect)
local Inventory = require(ServerScriptService.Inventory)
local Story = require(ServerScriptService.Story)

local OpeningScene = {}

local SCENE_SECONDS = 13 -- how long the scene runs on the clients before the book opens

local started = false

local function start(finder: Player)
	if started or workspace:GetAttribute("NightmareStarted") then
		return
	end
	started = true
	workspace:SetAttribute("NightmareStarted", true)
	Story.Nightmare(nil, CharacterSelect.NameOf(finder))
	task.delay(SCENE_SECONDS, function()
		for _, player in Players:GetPlayers() do
			if player == finder then
				Story.OpenBook(player)
			else
				Story.Notice(player, CharacterSelect.NameOf(finder) .. " found the black book. Open it with the Book button to see what must be done.")
			end
		end
	end)
end

function OpeningScene.Init()
	Inventory.OnCollected(function(itemId: string, player: Player)
		if itemId == "BlackBook" then
			start(player)
		end
	end)
end

return OpeningScene
