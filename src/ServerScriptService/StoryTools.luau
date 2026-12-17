-- StoryTools: the story's carried items: the Magic Key, the Pillow, the magic
-- wand and the lighter. They are Tools in ReplicatedStorage.Assets (Magic_Key,
-- Pillow_Tool, Magic_Wand, Lighter_Tool, built in Studio) with a StoryItem
-- attribute ("MagicKey", "Pillow", "MagicWand" or "Lighter"). Whoever gets one
-- keeps it in their Backpack and in StarterGear, so it comes back if they respawn.
-- Tools can't be dropped. Only one of each is ever out at a time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryTools = {}

local function find(container: Instance?, storyItem: string): Tool?
	if not container then
		return nil
	end
	for _, child in container:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("StoryItem") == storyItem then
			return child
		end
	end
	return nil
end

-- The tool in the player's hand or backpack, if they have it.
function StoryTools.Find(player: Player, storyItem: string): Tool?
	return find(player.Character, storyItem) or find(player:FindFirstChildOfClass("Backpack"), storyItem)
end

function StoryTools.Has(player: Player, storyItem: string): boolean
	return StoryTools.Find(player, storyItem) ~= nil or find(player:FindFirstChildOfClass("StarterGear"), storyItem) ~= nil
end

-- The player carrying it, if anyone.
function StoryTools.Holder(storyItem: string): Player?
	for _, player in Players:GetPlayers() do
		if StoryTools.Has(player, storyItem) then
			return player
		end
	end
	return nil
end

function StoryTools.Give(player: Player, assetName: string)
	local template = ReplicatedStorage.Assets:FindFirstChild(assetName)
	if not (template and template:IsA("Tool")) then
		warn("[StoryTools] ReplicatedStorage.Assets." .. assetName .. " is missing")
		return
	end
	local starterGear = player:FindFirstChildOfClass("StarterGear")
	if starterGear then
		template:Clone().Parent = starterGear
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = template:Clone()
	tool.Parent = backpack or player.Character
	-- put it straight in their hand
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid:EquipTool(tool)
	end
end

function StoryTools.Take(player: Player, storyItem: string)
	for _, container in { player.Character, player:FindFirstChildOfClass("Backpack"), player:FindFirstChildOfClass("StarterGear") } do
		local tool = find(container, storyItem)
		while tool do
			tool:Destroy()
			tool = find(container, storyItem)
		end
	end
end

return StoryTools
