-- Checkpoints: where you come back after you're caught.
-- The checkpoint parts are built in Studio in Workspace.Cassmoor.Greybox.Checkpoints
-- (named Checkpoint_<Place>): each is an invisible pad holding a Lantern_Post model
-- (a stone pad with a snowflake, a lamp post with a wreath and a hanging lantern;
-- Checkpoints.client lights your own lantern). Walk within REACH studs of one and it becomes your
-- checkpoint: the player attribute "Checkpoint" is set to its name and a small
-- "Checkpoint reached" note shows with a chime (Story.Notice).
-- Whenever your character spawns (after being caught, or choosing Logan or
-- Declan) you're moved to your checkpoint, facing the way the part faces.
-- You keep everything you're carrying: story tools are in StarterGear and the
-- items you've collected are counted for the whole server.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Story = require(ServerScriptService.Story)

local Checkpoints = {}

local REACH = 14 -- studs
local CHECK_EVERY = 0.5 -- seconds

local folder: Instance?

local function checkpointParts(): { BasePart }
	local list = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(list, child)
			end
		end
	end
	return list
end

-- The CFrame a character should stand at for this checkpoint.
local function standAt(part: BasePart): CFrame
	local look = part.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local position = part.Position + Vector3.new(0, part.Size.Y / 2 + 3.5, 0)
	return CFrame.lookAt(position, position + flat.Unit)
end

-- The name of a player's checkpoint, or nil.
function Checkpoints.Get(player: Player): string?
	local name = player:GetAttribute("Checkpoint")
	return if typeof(name) == "string" then name else nil
end

-- Moves a character to its player's checkpoint, if they have one.
function Checkpoints.PlaceCharacter(player: Player, character: Model)
	local name = Checkpoints.Get(player)
	local part = name and folder and folder:FindFirstChild(name)
	if not (part and part:IsA("BasePart")) then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	-- let the default spawn finish first, then move
	task.wait()
	if character.Parent then
		character:PivotTo(standAt(part))
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		Checkpoints.PlaceCharacter(player, character)
	end)
end

function Checkpoints.Init()
	folder = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Checkpoints", 30)
	if not folder then
		warn("[Checkpoints] Workspace.Cassmoor.Greybox.Checkpoints is missing")
		return
	end
	for _, part in checkpointParts() do
		part.CanTouch = false
		part.CanQuery = false
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	task.spawn(function()
		while true do
			task.wait(CHECK_EVERY)
			local parts = checkpointParts()
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("CaughtBy") then
					for _, part in parts do
						if (part.Position - root.Position).Magnitude < REACH then
							local current = Checkpoints.Get(player)
							if current ~= part.Name then
								player:SetAttribute("Checkpoint", part.Name)
								-- the first one (usually by the Main House where you start) is quiet
								if current then
									Story.Notice(player, "Checkpoint reached")
								end
							end
							break
						end
					end
				end
			end
		end
	end)
end

return Checkpoints
