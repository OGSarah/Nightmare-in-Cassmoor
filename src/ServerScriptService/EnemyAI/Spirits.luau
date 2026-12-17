-- Spirits: the restless dead of Cassmoor, and the lost spirits of Santa's elves.
--
-- Evil spirits (five, tagged "EvilSpirit", from ServerStorage.Spirit_Template)
-- haunt Town Square, the school, Cassmoor Woods, the log cabin and Holly Berry
-- Lane once the nightmare has started (workspace attribute NightmareStarted).
-- Each one drifts about its haunt and, when a player comes within SENSE studs,
-- floats straight at them, through walls and all, but never strays more than
-- LEASH studs from home. A spirit that touches you chills you: the player
-- attribute ChilledUntil is set (Spirits.client frosts the screen and plays an
-- icy crackle) and you're slowed for CHILL_TIME seconds. Spirits never catch
-- you. After a touch the spirit fades (its Faded attribute) and drifts home.
-- They're gone once Christmas is saved (ChristmasSaved).
--
-- Elf spirits (three, tagged "ElfSpirit", from ServerStorage.Elf_Spirit_Template)
-- float sadly outside the Santa's Village gate. Come close and they say "Help
-- us... we can't get home...". Once the ritual is done (RitualDone) they're
-- set free (their Freed attribute): they fade away in sparkles and the real
-- elves come home (NorthPole).
--
-- Everything here moves on the server (anchored, a new CFrame each Heartbeat)
-- and every spirit whispers through an AudioEmitter. Spirits.client fades them
-- in as you get near and out as you go, so they seem to come out of nowhere.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Catch = require(ServerScriptService.EnemyAI.Catch)
local Story = require(ServerScriptService.Story)

local Spirits = {}

local SENSE = 60 -- how far a spirit notices you
local LEASH = 110 -- how far from its haunt a spirit will follow
local WANDER = 65 -- how far from its haunt a spirit drifts on its own
local DRIFT_SPEED = 4.5
local CHASE_SPEED = 9
local TOUCH = 3.5
local CHILL_TIME = 3
local CHILL_SPEED = 7
local FADED_TIME = 8
local HOVER = 4.5 -- height of a spirit's middle above the ground
local ELF_HOVER = 3
local ELF_TALK_RANGE = 22
local ELF_TALK_EVERY = 25

local WHISPER = "rbxassetid://9125440141"
local ELF_COLOR = Color3.fromRGB(190, 255, 215)

local HAUNTS = {
	Vector3.new(0, 0, 250), -- Town Square
	Vector3.new(-69, 0, 595), -- the school
	Vector3.new(-118, 0, 170), -- Cassmoor Woods
	Vector3.new(60, 0, 810), -- the log cabin
	Vector3.new(-200, 0, 490), -- Holly Berry Lane
}

-- outside the Santa's Village gate, by the end of the bridge
local ELF_SPOTS = {
	Vector3.new(427, 0, -1410),
	Vector3.new(419, 0, -1420),
	Vector3.new(427, 0, -1430),
}

type Spirit = {
	model: Model,
	body: BasePart,
	home: Vector3,
	position: Vector3,
	facing: Vector3,
	goal: Vector3,
	nextGoal: number,
	target: Player?,
	fadedUntil: number,
	phase: number,
}

type ElfSpirit = {
	model: Model,
	body: BasePart,
	position: Vector3,
	facing: Vector3,
	phase: number,
}

local spirits: { Spirit } = {}
local elves: { ElfSpirit } = {}
local lastTalk: { [Player]: number } = {}
local chillToken: { [Player]: number } = {}
local folder: Folder

local FLAT = Vector3.new(1, 0, 1)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = false

local function updateFilters()
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = characters
end

-- The ground (or floor, or water) under a spot, looking down from just above it.
local function groundY(position: Vector3, fallback: number): number
	local result = workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -60, 0), groundParams)
	return if result then result.Position.Y else fallback
end

local function whisper(body: BasePart, volume: number, speed: number)
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "WhisperEmitter"
	emitter:SetDistanceAttenuation({ [0] = 1, [25] = 0.5, [45] = 0 })
	emitter.Parent = body
	local audio = Instance.new("AudioPlayer")
	audio.Name = "Whisper"
	audio.Asset = WHISPER
	audio.Looping = true
	audio.Volume = volume
	audio.PlaybackSpeed = speed
	audio.TimePosition = math.random() * 15
	audio.Parent = body
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	audio:Play()
end

local function sparkles(position: Vector3, color: Color3)
	local holder = Instance.new("Part")
	holder.Name = "SpiritSparkles"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(3, 4, 3)
	holder.Position = position
	local particles = Instance.new("ParticleEmitter")
	particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	particles.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	particles.LightEmission = 1
	particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	particles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	particles.Lifetime = NumberRange.new(1.5, 2.5)
	particles.Speed = NumberRange.new(1, 4)
	particles.Acceleration = Vector3.new(0, 3, 0)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Shape = Enum.ParticleEmitterShape.Box
	particles.Rate = 0
	particles.Parent = holder
	holder.Parent = folder
	particles:Emit(40)
	task.delay(3, holder.Destroy, holder)
end

local function clone(templateName: string, tag: string, name: string): (Model?, BasePart?)
	local template = ServerStorage:FindFirstChild(templateName)
	if not template then
		warn("[Spirits] ServerStorage." .. templateName .. " is missing")
		return nil, nil
	end
	local model = template:Clone() :: Model
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, tag)
	return model, model.PrimaryPart
end

---------------------------------------------------------------------------
-- The chill
---------------------------------------------------------------------------

local function chill(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	player:SetAttribute("ChilledUntil", workspace:GetServerTimeNow() + CHILL_TIME)
	local token = (chillToken[player] or 0) + 1
	chillToken[player] = token
	local before = humanoid:GetAttribute("SpeedBeforeChill") or humanoid.WalkSpeed
	if humanoid.WalkSpeed > CHILL_SPEED then
		humanoid:SetAttribute("SpeedBeforeChill", humanoid.WalkSpeed)
		humanoid.WalkSpeed = CHILL_SPEED
	end
	Story.Notice(player, "An icy chill runs right through you...")
	task.delay(CHILL_TIME, function()
		if chillToken[player] ~= token then
			return -- chilled again since; that one will warm you up
		end
		chillToken[player] = nil
		if humanoid.Parent and humanoid.WalkSpeed == CHILL_SPEED then
			humanoid.WalkSpeed = before
		end
		humanoid:SetAttribute("SpeedBeforeChill", nil)
	end)
end

local function chilled(player: Player): boolean
	local untilTime = player:GetAttribute("ChilledUntil")
	return typeof(untilTime) == "number" and untilTime > workspace:GetServerTimeNow()
end

---------------------------------------------------------------------------
-- Evil spirits
---------------------------------------------------------------------------

local function newGoal(spirit: Spirit, now: number)
	local angle = math.random() * math.pi * 2
	local distance = math.random() * WANDER
	spirit.goal = spirit.home + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	spirit.nextGoal = now + 6 + math.random() * 8
end

-- The nearest player this spirit could go after.
local function prey(spirit: Spirit): (Player?, BasePart?)
	local best, bestRoot, bestDistance = nil, nil, SENSE
	for _, player in Players:GetPlayers() do
		local root = Catch.Root(player)
		if root and not chilled(player) and not Catch.JustRespawned(player) then
			local distance = ((root.Position - spirit.position) * FLAT).Magnitude
			local fromHome = ((root.Position - spirit.home) * FLAT).Magnitude
			if distance < bestDistance and fromHome < LEASH then
				best, bestRoot, bestDistance = player, root, distance
			end
		end
	end
	return best, bestRoot
end

local function stepSpirit(spirit: Spirit, now: number, dt: number)
	local faded = now < spirit.fadedUntil
	if spirit.model:GetAttribute("Faded") and not faded then
		spirit.model:SetAttribute("Faded", nil)
	end

	local target, root = nil, nil
	if not faded then
		target, root = prey(spirit)
	end
	spirit.target = target

	local goal, speed, hoverY
	if root then
		goal, speed = root.Position, CHASE_SPEED
		hoverY = root.Position.Y + 0.5
	else
		if now >= spirit.nextGoal or ((spirit.goal - spirit.position) * FLAT).Magnitude < 2 then
			newGoal(spirit, now)
		end
		goal = spirit.goal
		speed = if faded then CHASE_SPEED else DRIFT_SPEED
		hoverY = groundY(spirit.position, spirit.position.Y - HOVER) + HOVER
	end

	local toward = (goal - spirit.position) * FLAT
	if toward.Magnitude > 0.05 then
		local stepLength = math.min(speed * dt, toward.Magnitude)
		spirit.position += toward.Unit * stepLength
		spirit.facing = spirit.facing:Lerp(toward.Unit, math.min(dt * 3, 1))
		if spirit.facing.Magnitude < 0.01 then
			spirit.facing = toward.Unit
		end
		spirit.facing = spirit.facing.Unit
	end
	local y = spirit.position.Y + (hoverY - spirit.position.Y) * math.min(dt * 2.5, 1)
	spirit.position = Vector3.new(spirit.position.X, y, spirit.position.Z)

	spirit.phase += dt
	local bob = math.sin(spirit.phase * 1.7) * 0.6
	local sway = math.sin(spirit.phase * 1.1) * 0.12
	spirit.body.CFrame = CFrame.lookAt(spirit.position, spirit.position + spirit.facing)
		* CFrame.new(0, bob, 0)
		* CFrame.Angles(0, 0, sway)

	-- a touch chills
	if target and root then
		local offset = root.Position - spirit.position
		if (offset * FLAT).Magnitude < TOUCH and math.abs(offset.Y) < 6 then
			chill(target)
			spirit.fadedUntil = now + FADED_TIME
			spirit.model:SetAttribute("Faded", true)
			spirit.goal = spirit.home
			spirit.nextGoal = now + FADED_TIME
		end
	end
end

local function spawnSpirits()
	for index, home in HAUNTS do
		local model, body = clone("Spirit_Template", "EvilSpirit", "Spirit_" .. index)
		if model and body then
			local y = groundY(home + Vector3.new(0, 6, 0), 0) + HOVER
			local spirit: Spirit = {
				model = model,
				body = body,
				home = home,
				position = Vector3.new(home.X, y, home.Z),
				facing = Vector3.new(0, 0, -1),
				goal = home,
				nextGoal = 0,
				target = nil,
				fadedUntil = 0,
				phase = math.random() * 10,
			}
			body.CFrame = CFrame.new(spirit.position)
			model.Parent = folder
			whisper(body, 0.7, 0.9 + math.random() * 0.2)
			table.insert(spirits, spirit)
		end
	end
end

---------------------------------------------------------------------------
-- Elf spirits
---------------------------------------------------------------------------

local function stepElf(elf: ElfSpirit, dt: number)
	elf.phase += dt
	local bob = math.sin(elf.phase * 1.3) * 0.4
	local drift = Vector3.new(math.sin(elf.phase * 0.4) * 0.8, bob, math.cos(elf.phase * 0.33) * 0.8)
	-- they turn to look at the nearest player
	local nearest, nearestDistance = nil, 40
	for _, player in Players:GetPlayers() do
		local root = Catch.Root(player)
		if root then
			local distance = (root.Position - elf.position).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = root, distance
			end
		end
	end
	if nearest then
		local toward = (nearest.Position - elf.position) * FLAT
		if toward.Magnitude > 0.1 then
			elf.facing = elf.facing:Lerp(toward.Unit, math.min(dt * 2, 1)).Unit
		end
	end
	local spot = elf.position + drift
	-- heads bowed, sadly
	elf.body.CFrame = CFrame.lookAt(spot, spot + elf.facing) * CFrame.Angles(math.rad(-12), 0, 0)
end

local function elvesTalk(now: number)
	for _, player in Players:GetPlayers() do
		local root = Catch.Root(player)
		if root and now >= (lastTalk[player] or 0) then
			for _, elf in elves do
				if (root.Position - elf.position).Magnitude < ELF_TALK_RANGE then
					lastTalk[player] = now + ELF_TALK_EVERY
					Story.Caption(player, "Help us... we can't get home...", 4, ELF_COLOR)
					break
				end
			end
		end
	end
end

local function spawnElves()
	for index, spot in ELF_SPOTS do
		local model, body = clone("Elf_Spirit_Template", "ElfSpirit", "Elf_Spirit_" .. index)
		if model and body then
			local y = groundY(spot + Vector3.new(0, 8, 0), 3.6) + ELF_HOVER
			local elf: ElfSpirit = {
				model = model,
				body = body,
				position = Vector3.new(spot.X, y, spot.Z),
				facing = Vector3.new(-1, 0, 0), -- looking out over the bridge
				phase = index * 2.1,
			}
			body.CFrame = CFrame.lookAt(elf.position, elf.position + elf.facing)
			model.Parent = folder
			whisper(body, 0.35, 1.35)
			table.insert(elves, elf)
		end
	end
end

local function freeElves()
	local leaving = table.clone(elves)
	table.clear(elves)
	for i, elf in leaving do
		task.delay((i - 1) * 0.5, function()
			elf.model:SetAttribute("Freed", true)
			sparkles(elf.position, ELF_COLOR)
			task.delay(2.5, function()
				sparkles(elf.position + Vector3.new(0, 2, 0), ELF_COLOR)
				elf.model:Destroy()
			end)
		end)
	end
end

local function banishSpirits()
	for _, spirit in spirits do
		spirit.model:SetAttribute("Faded", true)
		sparkles(spirit.position, Color3.fromRGB(255, 225, 140))
		task.delay(2, spirit.model.Destroy, spirit.model)
	end
	table.clear(spirits)
end

---------------------------------------------------------------------------
-- Set up
---------------------------------------------------------------------------

function Spirits.Init()
	folder = workspace:FindFirstChild("Enemies") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Enemies"
		folder.Parent = workspace
	end

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(updateFilters)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(updateFilters)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastTalk[player] = nil
		chillToken[player] = nil
		task.defer(updateFilters)
	end)
	updateFilters()

	task.spawn(function()
		while not workspace:GetAttribute("NightmareStarted") do
			workspace:GetAttributeChangedSignal("NightmareStarted"):Wait()
		end
		if not workspace:GetAttribute("ChristmasSaved") then
			spawnSpirits()
		end
		if not workspace:GetAttribute("RitualDone") then
			spawnElves()
		end

		local nextTalkCheck = 0
		RunService.Heartbeat:Connect(function(dt)
			dt = math.min(dt, 0.1)
			local now = os.clock()
			if #spirits > 0 then
				if workspace:GetAttribute("ChristmasSaved") then
					banishSpirits()
				else
					for _, spirit in spirits do
						stepSpirit(spirit, now, dt)
					end
				end
			end
			if #elves > 0 then
				if workspace:GetAttribute("RitualDone") then
					freeElves()
				else
					for _, elf in elves do
						stepElf(elf, dt)
					end
					if now >= nextTalkCheck then
						nextTalkCheck = now + 0.5
						elvesTalk(now)
					end
				end
			end
		end)
	end)
end

return Spirits
