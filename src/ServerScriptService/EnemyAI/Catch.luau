-- Catch: what happens when an enemy catches a player, shared by Santa and
-- Rudolph (LairGiants) and the elves' ghosts (ElfGhosts).
-- The player stops, their CaughtBy attribute is set (GiantChase.client fades
-- the screen to black with "<CaughtBy> caught you!"), and after a moment they
-- respawn as their boy (CharacterSelect.Respawn) at the last checkpoint they
-- reached (Checkpoints), keeping their items.
-- Nobody can be caught twice at once, while riding a snowmobile, while
-- carrying the Pillow, or for SAFE_AFTER_RESPAWN seconds after respawning (so
-- an enemy standing by your checkpoint can't catch you again straight away).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterSelect = require(ServerScriptService.CharacterSelect)
local StoryTools = require(ServerScriptService.StoryTools)

local Catch = {}

local RESPAWN_DELAY = 1.6 -- seconds of black screen before a caught player respawns
local SAFE_AFTER_RESPAWN = 6 -- seconds no enemy can see or catch you after respawning
local SNOWMOBILE_TAG = "Snowmobile"

local caught: { [Player]: boolean } = {}
local safeUntil: { [Player]: number } = {}

-- The player's HumanoidRootPart, if they're alive and not already caught.
function Catch.Root(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") and not caught[player] then
		return root
	end
	return nil
end

function Catch.IsCaught(player: Player): boolean
	return caught[player] == true
end

-- Players riding a snowmobile can never be caught.
function Catch.OnSnowmobile(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local vehicle = seat and seat:FindFirstAncestorWhichIsA("Model")
	return vehicle ~= nil and CollectionService:HasTag(vehicle, SNOWMOBILE_TAG)
end

-- Is this player just back from being caught, and safe for a moment?
function Catch.JustRespawned(player: Player): boolean
	return os.clock() < (safeUntil[player] or 0)
end

-- Could an enemy catch (or go after) this player right now?
function Catch.CanCatch(player: Player): boolean
	return Catch.Root(player) ~= nil
		and not Catch.JustRespawned(player)
		and not Catch.OnSnowmobile(player)
		and not StoryTools.Has(player, "Pillow")
		and not player:GetAttribute("OnSleigh")
end

-- Catches the player (byName is shown on their screen: "<byName> caught you!").
-- Returns false if they can't be caught right now.
function Catch.Player(player: Player, byName: string): boolean
	if not Catch.CanCatch(player) then
		return false
	end
	caught[player] = true
	player:SetAttribute("CaughtBy", byName)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		humanoid.JumpPower = 0
	end
	task.delay(RESPAWN_DELAY, function()
		if player.Parent then
			safeUntil[player] = math.huge
			CharacterSelect.Respawn(player)
			safeUntil[player] = os.clock() + SAFE_AFTER_RESPAWN
			task.wait(0.5)
			player:SetAttribute("CaughtBy", nil)
		end
		caught[player] = nil
	end)
	return true
end

Players.PlayerRemoving:Connect(function(player)
	caught[player] = nil
	safeUntil[player] = nil
end)

return Catch
