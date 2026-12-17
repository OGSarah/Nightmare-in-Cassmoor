-- Underworld: the Gate of the Underworld and everything beyond it (server).
-- Built in Studio under Workspace.Underworld. The creek runs up through Frostbite
-- Hollow and Frostbite Pass to a pool at the foot of the mountains, where two great
-- doors are set in the cliff over the water (Underworld_Gate). Behind them the
-- River Acheron tumbles down three waterfalls through a tunnel into a huge cavern:
--   the River Styx, crossed by Charon's ferry (or by canoe), guarded on the far
--   shore by Cerberus; the grey Asphodel Meadows with the pool of Lethe; the
--   fire river Phlegethon with its bronze bridge; the pit of Tartarus behind
--   its bronze wall; the Palace of Hades with the three judges; and the bright
--   Elysian Fields, where the Pillow rests in a marble shrine.
--
-- The gate: the doors only open with the Magic Key from the ritual (RitualSystem).
-- Hold E at the lock (it can be reached from a canoe) and the key flies out of
-- your hand into the lock, turns, and the doors swing open. Until then an
-- invisible wall tagged CanoeBarrier stops canoes (VehicleDriver), and the doors
-- stop everyone else. Opening sets the workspace attribute UnderworldOpen and
-- turns on the portal beside the pool, which links to the one in Elysium so
-- nobody has to paddle back up the waterfalls.
--
-- Also here:
--   * Hazards (parts tagged UnderworldHazard, Hazard = "Fire" or "Pit"): touching
--     the fire river or falling into Tartarus throws you back to safety.
--   * The ferry: Charon rows back and forth across the Styx. "Ride" sits you on
--     one of his benches.
--   * Lethe: drinking from the font makes you forget (Story "Forget").
--   * Cerberus can be petted.
--   * The Pillow: picking it up (Inventory) puts it in your hand (StoryTools,
--     Pillow_Tool). If its carrier leaves the game, it goes back to the shrine.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local Inventory = require(ServerScriptService.Inventory)
local Story = require(ServerScriptService.Story)
local StoryTools = require(ServerScriptService.StoryTools)

local Underworld = {}

local DOOR_SWING = math.rad(84)
local DOOR_TIME = 5
local FERRY_CROSS_TIME = 16
local FERRY_WAIT = 10
local HAZARD_COOLDOWN = 2

local CREAK = "rbxassetid://9120838740" -- "Wood Door Creak Squeak 1 (SFX)"
local RUMBLE = "rbxassetid://9125879362" -- "Rock Scrape Deep Clunky Slides Rumbling Thunks 14 (SFX)"
local CHIME = "rbxassetid://138277374585498" -- "pickup"
local SIZZLE = "rbxassetid://9119466852" -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"

local GOLD = Color3.fromRGB(255, 210, 110)
local GHOST = Color3.fromRGB(150, 230, 220)

local root: Instance? = nil
local opening = false
local pillowTemplate: Instance? = nil
local pillowParent: Instance? = nil
local lastHazard: { [Player]: number } = {}
local safeSpots: { Fire: { Vector3 }, Pit: { Vector3 } } = { Fire = {}, Pit = {} }

local function playSound(part: BasePart, asset: string, volume: number, speed: number?)
	local emitter = part:FindFirstChild("UnderworldEmitter") :: AudioEmitter?
	if not emitter then
		local newEmitter = Instance.new("AudioEmitter")
		newEmitter.Name = "UnderworldEmitter"
		newEmitter:SetDistanceAttenuation({ [0] = 1, [80] = 0.5, [240] = 0 })
		newEmitter.Parent = part
		emitter = newEmitter
	end
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.PlaybackSpeed = speed or 1
	audio.Parent = part
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = emitter
	wire.Parent = audio
	audio:Play()
	task.delay(12, audio.Destroy, audio)
end

local function characterParts(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and hrp and hrp:IsA("BasePart") then
		return humanoid, hrp
	end
	return nil, nil
end

local function ground(x: number, z: number, fromY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else Vector3.new(x, fromY - 20, z)
end

---------------------------------------------------------------------------
-- The gate
---------------------------------------------------------------------------

local function setPortalEnabled(enabled: boolean)
	local gate = root and root:FindFirstChild("Underworld_Gate")
	local portal = gate and gate:FindFirstChild("Portal_UnderworldGate")
	if portal then
		portal:SetAttribute("Enabled", enabled)
	end
end

local function swingDoors()
	local gate = root and root:FindFirstChild("Underworld_Gate")
	if not gate then
		return
	end
	local doors = {}
	for name, sign in { Door_Left = -1, Door_Right = 1 } do
		local door = gate:FindFirstChild(name)
		if door and door:IsA("Model") then
			table.insert(doors, { model = door, start = door:GetPivot(), sign = sign })
			for _, part in door:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		end
	end
	local value = Instance.new("NumberValue")
	local connection = value.Changed:Connect(function(t)
		for _, door in doors do
			door.model:PivotTo(door.start * CFrame.Angles(0, door.sign * DOOR_SWING * t, 0))
		end
	end)
	local tween = TweenService:Create(value, TweenInfo.new(DOOR_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = 1 })
	tween:Play()
	tween.Completed:Wait()
	connection:Disconnect()
	value:Destroy()
end

-- The key leaves the player's hand, flies into the lock and turns.
local function keyIntoLock(player: Player, keyhole: BasePart)
	local tool = StoryTools.Find(player, "MagicKey")
	local from = if tool and tool:FindFirstChild("Handle") then (tool.Handle :: BasePart).CFrame else keyhole.CFrame * CFrame.new(0, 0, -10)
	StoryTools.Take(player, "MagicKey")
	workspace:SetAttribute("KeyCarried", false)

	local template = game:GetService("ReplicatedStorage").Assets:FindFirstChild("Magic_Key")
	if not template then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Magic_Key_In_Lock"
	local handle: BasePart? = nil
	for _, part in template:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			for _, child in copy:GetChildren() do
				if child:IsA("WeldConstraint") then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.CanCollide = false
			copy.Parent = model
			if part.Name == "Handle" then
				handle = copy
			end
		end
	end
	model.PrimaryPart = handle
	model:ScaleTo(1.4)
	model:PivotTo(from)
	model.Parent = keyhole.Parent
	-- the key points into the lock (its bit is along -Z), toward the doors (+Z)
	local inLock = CFrame.lookAt(keyhole.Position - Vector3.new(0, 0, 4.5), keyhole.Position + Vector3.new(0, 0, 10))
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(t)
		model:PivotTo(from:Lerp(inLock, t))
	end)
	local tween = TweenService:Create(value, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Value = 1 })
	tween:Play()
	tween.Completed:Wait()
	value:Destroy()
	playSound(keyhole, CHIME, 1.2, 0.5)
	-- turn it
	local turn = Instance.new("NumberValue")
	turn.Changed:Connect(function(t)
		model:PivotTo(inLock * CFrame.Angles(0, 0, math.rad(90) * t))
	end)
	local turnTween = TweenService:Create(turn, TweenInfo.new(1, Enum.EasingStyle.Back), { Value = 1 })
	turnTween:Play()
	turnTween.Completed:Wait()
	turn:Destroy()
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 30
	light.Brightness = 5
	light.Parent = handle
end

local function openGate(player: Player)
	opening = true
	local gate = root and root:FindFirstChild("Underworld_Gate")
	local keyhole = gate and gate:FindFirstChild("Keyhole", true) :: BasePart?
	local spot = gate and gate:FindFirstChild("Prompt_Spot") :: BasePart?
	if keyhole and keyhole:IsA("BasePart") then
		keyIntoLock(player, keyhole)
	end
	Story.Caption(nil, "The Gate of the Underworld is opening...", 4, GHOST)
	for _, other in Players:GetPlayers() do
		local _, hrp = characterParts(other)
		if hrp and spot and (hrp.Position - spot.Position).Magnitude < 200 then
			Story.Shake(other, 0.6, DOOR_TIME)
			Story.Flash(other, GHOST, 1)
		end
	end
	if spot then
		playSound(spot, RUMBLE, 1.8, 0.45)
		playSound(spot, CREAK, 1.6, 0.4)
	end
	swingDoors()
	local barrier = gate and gate:FindFirstChild("Canoe_Barrier")
	if barrier then
		barrier:Destroy()
	end
	workspace:SetAttribute("UnderworldOpen", true)
	setPortalEnabled(true)
	Story.Caption(nil, "The Underworld is open! Paddle down the River Acheron and find the Pillow.", 6, GHOST)
end

local function setUpGate()
	local gate = root and root:FindFirstChild("Underworld_Gate")
	local spot = gate and gate:FindFirstChild("Prompt_Spot")
	if not (spot and spot:IsA("BasePart")) then
		warn("[Underworld] Underworld_Gate.Prompt_Spot is missing")
		return
	end
	setPortalEnabled(false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GatePrompt"
	prompt.ActionText = "Unlock"
	prompt.ObjectText = "Gate of the Underworld"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 24
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player)
		if opening then
			return
		end
		if StoryTools.Has(player, "MagicKey") then
			prompt.Enabled = false
			openGate(player)
		elseif workspace:GetAttribute("KeyCarried") then
			Story.Caption(player, "The doors are locked tight. Someone else is carrying the Magic Key.", 5, GHOST)
		elseif workspace:GetAttribute("RitualDone") then
			Story.Caption(player, "The doors are locked tight. The Magic Key is waiting at the ritual site.", 5, GHOST)
		else
			Story.Caption(player, "The doors are sealed by old magic. Words in the stone say: \"Perform the ritual, and a key shall open the way.\"", 7, GHOST)
		end
	end)
end

---------------------------------------------------------------------------
-- Hazards
---------------------------------------------------------------------------

local function throwBack(player: Player, kind: string)
	local now = os.clock()
	if lastHazard[player] and now - lastHazard[player] < HAZARD_COOLDOWN then
		return
	end
	local humanoid, hrp = characterParts(player)
	if not (humanoid and hrp) or humanoid.SeatPart then
		return
	end
	lastHazard[player] = now
	local best, bestDistance = nil, math.huge
	for _, spot in safeSpots[kind] or {} do
		local distance = (spot - hrp.Position).Magnitude
		if distance < bestDistance then
			best, bestDistance = spot, distance
		end
	end
	if not best then
		return
	end
	Story.Flash(player, if kind == "Fire" then Color3.fromRGB(255, 110, 30) else Color3.fromRGB(120, 10, 10), 1.2)
	hrp.AssemblyLinearVelocity = Vector3.zero
	player.Character:PivotTo(CFrame.new(best + Vector3.new(0, 4, 0)))
	playSound(hrp, SIZZLE, 0.8, 0.7)
	Story.Caption(player, if kind == "Fire" then "The fire river throws you back to the bank! Use the bronze bridge." else "The pit of Tartarus spits you back out!", 4, Color3.fromRGB(255, 140, 80))
end

local function setUpHazards()
	local fire = root and root:FindFirstChild("Phlegethon")
	local bridge = fire and fire:FindFirstChild("Bronze_Bridge")
	if bridge then
		-- both ends of the bridge
		local zs = {}
		for _, part in bridge:GetChildren() do
			if part.Name == "Torch_Post" and part:IsA("BasePart") then
				zs[math.floor(part.Position.Z + 0.5)] = true
			end
		end
		for z in zs do
			local outward = if z < 4608 then -5 else 3
			table.insert(safeSpots.Fire, ground(0, z + outward, 60))
		end
	end
	local tartarus = root and root:FindFirstChild("Tartarus")
	local balcony = tartarus and tartarus:FindFirstChild("Balcony")
	local floor = balcony and balcony:FindFirstChild("Balcony_Floor")
	if floor and floor:IsA("BasePart") then
		table.insert(safeSpots.Pit, (floor.CFrame * CFrame.new(0, 0.5, 6)).Position)
	end

	local function watch(part: Instance)
		if not part:IsA("BasePart") then
			return
		end
		local kind = part:GetAttribute("Hazard") or "Fire"
		part.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				throwBack(player, kind)
			end
		end)
	end
	for _, part in game:GetService("CollectionService"):GetTagged("UnderworldHazard") do
		watch(part)
	end
end

---------------------------------------------------------------------------
-- Charon's ferry
---------------------------------------------------------------------------

local function setUpFerry()
	local styx = root and root:FindFirstChild("Styx")
	local ferry = styx and styx:FindFirstChild("Ferry")
	if not (ferry and ferry:IsA("Model") and ferry.PrimaryPart) then
		return
	end
	local north = ferry:GetPivot()
	local x, northZ, southZ = ferry:GetAttribute("X"), ferry:GetAttribute("NorthZ"), ferry:GetAttribute("SouthZ")
	if not (x and northZ and southZ) then
		return
	end
	local south = north + Vector3.new(0, 0, southZ - northZ)

	local seats = {}
	for _, seat in ferry:GetDescendants() do
		if seat:IsA("Seat") then
			table.insert(seats, seat)
		end
	end
	local man = ferry:FindFirstChild("Ferryman")
	local robe = man and man:FindFirstChild("Robe")
	if robe and robe:IsA("BasePart") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RidePrompt"
		prompt.ActionText = "Ride"
		prompt.ObjectText = "Charon's Ferry"
		prompt.MaxActivationDistance = 18
		prompt.RequiresLineOfSight = false
		prompt.Parent = robe
		prompt.Triggered:Connect(function(player)
			local humanoid = characterParts(player)
			if not humanoid or humanoid.SeatPart then
				return
			end
			for _, seat in seats do
				if not seat.Occupant then
					seat:Sit(humanoid)
					Story.Caption(player, "Charon will row you across the River Styx.", 3, GHOST)
					return
				end
			end
		end)
	end

	-- back and forth for ever, with a gentle rock
	task.spawn(function()
		local from, to = north, south
		while ferry.Parent do
			task.wait(FERRY_WAIT)
			local started = os.clock()
			while ferry.Parent do
				local t = math.min((os.clock() - started) / FERRY_CROSS_TIME, 1)
				local eased = t * t * (3 - 2 * t)
				local rock = CFrame.Angles(math.sin(os.clock() * 1.3) * 0.02, 0, math.sin(os.clock() * 0.9) * 0.025)
				ferry:PivotTo(from:Lerp(to, eased) * rock)
				if t >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
			from, to = to, from
		end
	end)
end

---------------------------------------------------------------------------
-- Lethe and Cerberus
---------------------------------------------------------------------------

local function setUpLetheAndCerberus()
	for _, water in game:GetService("CollectionService"):GetTagged("LetheFont") do
		local prompt = water:FindFirstChild("Drink")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player)
				Story.Forget(player)
			end)
		end
	end
	local gate = root and root:FindFirstChild("Cerberus_Gate")
	local dog = gate and gate:FindFirstChild("Cerberus")
	local prompt = dog and dog:FindFirstChildWhichIsA("ProximityPrompt", true)
	if dog and prompt then
		prompt.Triggered:Connect(function(player)
			dog:SetAttribute("PettedAt", workspace:GetServerTimeNow())
			Story.Caption(player, "Cerberus sniffs you with all three noses... and one head licks your face. Good boy!", 4, Color3.fromRGB(255, 200, 170))
		end)
	end
end

---------------------------------------------------------------------------
-- The Pillow
---------------------------------------------------------------------------

local function respawnPillow()
	if pillowTemplate and pillowParent then
		pillowTemplate:Clone().Parent = pillowParent
	end
end

local function setUpPillow()
	for _, item in game:GetService("CollectionService"):GetTagged("Pickup") do
		if item:GetAttribute("ItemId") == "Pillow" then
			pillowTemplate = item:Clone()
			pillowParent = item.Parent
			break
		end
	end
	Inventory.OnCollected(function(itemId, player)
		if itemId ~= "Pillow" then
			return
		end
		StoryTools.Give(player, "Pillow_Tool")
		Story.Caption(player, "You have the Pillow! Take it to Santa's Lair. Santa and Rudolph can't resist it... lead them to the ritual site.", 8, GOLD)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastHazard[player] = nil
		if StoryTools.Has(player, "Pillow") and not workspace:GetAttribute("ChristmasSaved") then
			StoryTools.Take(player, "Pillow")
			Inventory.Remove(nil, "Pillow")
			respawnPillow()
			Story.Caption(nil, "The Pillow has floated back to its shrine in the Elysian Fields.", 5, GOLD)
		end
	end)
end

function Underworld.Init()
	root = workspace:WaitForChild("Underworld", 30)
	if not root then
		warn("[Underworld] Workspace.Underworld is missing")
		return
	end
	setUpGate()
	setUpHazards()
	setUpFerry()
	setUpLetheAndCerberus()
	setUpPillow()
end

return Underworld
