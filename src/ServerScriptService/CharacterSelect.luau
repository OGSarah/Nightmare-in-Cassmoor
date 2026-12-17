-- CharacterSelect: who plays Logan and who plays Declan.
-- The game is for 1 or 2 players. Each player picks one of the boys from the
-- menu (MenuController); a boy someone else has taken can't be picked, and when
-- a player leaves, their boy is free again. The pick is kept in the player
-- attribute "Character" ("Logan" or "Declan").
--
-- Talks to the menu through ReplicatedStorage.Remotes.ChooseCharacter:
--   client -> server  ("Hello")         send me who has picked whom
--                     ("Pick", name)    I want to be Logan / Declan
--   server -> client  ("Picks", picks)  picks = { Logan = { UserId, Name }?, Declan = ... }
--                     ("Taken", name, byName)  someone else got that boy first
--                     ("Chosen", name)  you are now that boy (your character is reloaded)
--
-- Respawns keep the look: CharacterSelect.Respawn (used when the giants catch
-- you) loads the character already dressed, and any other respawn (falling
-- off the map, say) is dressed as it spawns. Your name over your head is the
-- boy's name.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterLooks = require(ReplicatedStorage.Modules.CharacterLooks)
local Story = require(ServerScriptService.Story)

local remote = ReplicatedStorage.Remotes.ChooseCharacter

local CharacterSelect = {}

local picks: { [string]: Player } = {}

local function snapshot()
	local list = {}
	for name, player in picks do
		list[name] = { UserId = player.UserId, Name = player.DisplayName }
	end
	return list
end

local function broadcast()
	remote:FireAllClients("Picks", snapshot())
end

-- "Logan", "Declan" or nil (not picked yet).
function CharacterSelect.Get(player: Player): string?
	local name = player:GetAttribute("Character")
	return if typeof(name) == "string" and CharacterLooks.Looks[name] then name else nil
end

-- The name to use for a player in captions: their boy's name once they've picked.
function CharacterSelect.NameOf(player: Player): string
	return CharacterSelect.Get(player) or player.DisplayName
end

-- Reloads a player's character, dressed as their boy if they've picked one.
-- Yields until the new character has spawned.
function CharacterSelect.Respawn(player: Player)
	local name = CharacterSelect.Get(player)
	if name then
		local ok, problem = pcall(function()
			player:LoadCharacterWithHumanoidDescriptionAsync(CharacterLooks.Describe(name))
		end)
		if ok then
			return
		end
		warn("[CharacterSelect] couldn't dress " .. player.Name .. " as " .. name .. ": " .. tostring(problem))
	end
	player:LoadCharacter()
end

-- Every new character gets its boy's name over its head, and is dressed if it
-- spawned some other way than Respawn.
local function onCharacterAdded(player: Player, character: Model)
	local name = CharacterSelect.Get(player)
	if not name then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or character.Parent == nil then
		return
	end
	humanoid.DisplayName = name
	if not CharacterLooks.IsWearing(humanoid, name) then
		local ok, problem = pcall(function()
			humanoid:ApplyDescriptionResetAsync(CharacterLooks.Describe(name))
		end)
		if not ok then
			warn("[CharacterSelect] couldn't dress " .. player.Name .. ": " .. tostring(problem))
		end
	end
end

local function pick(player: Player, name: string)
	if CharacterSelect.Get(player) then
		return -- already playing
	end
	local holder = picks[name]
	if holder and holder ~= player and holder.Parent then
		remote:FireClient(player, "Taken", name, holder.DisplayName)
		remote:FireClient(player, "Picks", snapshot())
		return
	end
	picks[name] = player
	player:SetAttribute("Character", name)
	broadcast()
	remote:FireClient(player, "Chosen", name)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Story.Notice(other, player.DisplayName .. " is playing as " .. name)
		end
	end
	CharacterSelect.Respawn(player)
end

function CharacterSelect.Init()
	remote.OnServerEvent:Connect(function(player: Player, action: unknown, name: unknown)
		if action == "Hello" then
			remote:FireClient(player, "Picks", snapshot())
		elseif action == "Pick" and typeof(name) == "string" and CharacterLooks.Looks[name] then
			pick(player, name)
		end
	end)

	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local freed = false
		for name, holder in picks do
			if holder == player then
				picks[name] = nil
				freed = true
			end
		end
		if freed then
			broadcast()
		end
	end)

end

return CharacterSelect
