-- CastleDreadmoor: the castle on the hill at the end of Wraithwood Road, which
-- hides the ritual site (the stone circle is in its courtyard). Built in Studio
-- under Workspace.Cassmoor.Greybox.Castle_Dreadmoor; this runs its moving parts
-- and the hazards on the way in:
--   * Boulder Run: the steep dirt ramp up the hill. Boulders roll out of the
--     stone arch at the top every few seconds while anyone is near. Get hit and
--     you're knocked back to the bottom of the ramp.
--   * Two spiked logs swing across the ramp from timber gantries. The clients
--     swing them (CastleDreadmoor.client.luau) from the same clock, and the
--     server works out where they are to see who they hit. Hit = back to the
--     bottom of the ramp.
--   * The drawbridge starts raised. Hold E at the winch on the bank to lower it
--     (or at the lever inside the gate). It rises again on its own after a while
--     once nobody is near it.
--   * Two gargoyles over the gate take turns breathing fire onto the drawbridge.
--     Their eyes flare just before. Caught in the fire = back to the bank.
--   * The moat: alligators (MoatGators) swim in it. Fall in and the nearest one
--     races over and lunges, throwing you back out onto the bank (unless you
--     climb out first).
-- The Magic Wand floats over a pedestal in the gazebo at Creek Spring (a model
-- tagged FloatingWand). Whoever picks it up (it goes in their hand, StoryTools
-- "Magic_Wand") breaks the castle's spell for everyone in the server: the
-- boulders crumble and stop, the logs swing to a stop, the gargoyles go dark
-- and the alligators fall asleep, so the moat lets you swim. The drawbridge isn't magic, so it still has to be
-- cranked down at the winch. Workspace attribute CastleSpellBroken.
--   * The keep: its door (Keep.Keep_Door, tagged Door, run by Doors) opens
--     onto the hall where the book's secrets are kept. Parts tagged
--     "KeepSecret" there (the great black book on the lectern, the tapestry
--     and four glass display cases) get a "Read" prompt; reading one shows its
--     Text attribute to you, under its Label, with a whisper and a page turn.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local CharacterSelect = require(ServerScriptService.CharacterSelect)
local MoatGators = require(ServerScriptService.MoatGators)
local Story = require(ServerScriptService.Story)
local StoryTools = require(ServerScriptService.StoryTools)

local CastleDreadmoor = {}

CastleDreadmoor.CENTER = Vector3.new(-700, 48, -1560) -- the middle of the courtyard, on the ground
local CENTER = CastleDreadmoor.CENTER
local GROUND_Y = 48

local RAMP_FOOT = Vector3.new(-248, 3, -1560) -- where ramp hazards send you
local BANK = Vector3.new(-548, 52, -1560) -- the bank in front of the drawbridge
local RAMP_MIDDLE = Vector3.new(-385, 24, -1560)

local HAZARD_COOLDOWN = 1.5 -- seconds before the same player can be thrown back again
local BOULDER_EVERY = { 3.2, 5.2 } -- seconds between boulders
local BOULDER_SIZE = 8
local BOULDER_LIFETIME = 25
local BOULDER_TOP_SPEED = 42 -- studs a second
local BOULDER_END_X = -258 -- past the foot of the ramp
local BOULDER_NEAR = 320 -- only roll boulders while someone is this close to the ramp

local BRIDGE_TIME = 6 -- seconds to raise or lower
local BRIDGE_AUTO_RAISE = 90 -- seconds down before it may rise on its own
local BRIDGE_CLEAR_DISTANCE = 80 -- ...and only once nobody is this close

local FIRE_CYCLE = 7 -- seconds; each gargoyle breathes once a cycle
local FIRE_WINDOWS = { { 0, 2.2 }, { 3.5, 5.7 } } -- when gargoyle 1 and 2 breathe
local FIRE_WARNING = 0.8 -- their eyes flare this long before
local FIRE_HALF_LENGTH = 8 -- how far along the bridge each burst reaches either way

local MOAT_IN, MOAT_OUT = 103, 137 -- distance from the centre (square) of the moat's edges
local MOAT_SURFACE = 47

local ROLL = "rbxassetid://9118661726" -- "Rock Rolls Down Concrete Ramp Tumble 2 (SFX)"
local RUMBLE = "rbxassetid://9125879362" -- "Rock Scrape Deep Clunky Slides Rumbling Thunks 14 (SFX)"
local CHAINS = "rbxassetid://9116793372" -- "Metal Rattle 3 (SFX)"
local SLAM = "rbxassetid://9114129501" -- "Door Bang Rattle 7 (SFX)"
local FIRE = "rbxassetid://9114429860" -- "Fire Burst 9 (SFX)"
local THUD = "rbxassetid://9125879362"
local SPELL = "rbxassetid://9119466852" -- "Spirit Pass Bys Fast Overlapping Whooshes 2 (SFX)"
local PAGE = "rbxassetid://9118835414" -- a page turning
local WHISPER = "rbxassetid://9125440141" -- a ghostly whisper

local SECRET_TAG = "KeepSecret"
local SECRET_COLOR = Color3.fromRGB(205, 170, 255)

local castle: Model?
local lastHazard: { [Player]: number } = {}
local random = Random.new()
local spellBroken = false

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function playSound(part: BasePart, asset: string, volume: number, speed: number?, hearing: number?): AudioPlayer
	local emitter = part:FindFirstChild("CastleEmitter") :: AudioEmitter?
	if not emitter then
		local newEmitter = Instance.new("AudioEmitter")
		newEmitter.Name = "CastleEmitter"
		local far = hearing or 160
		newEmitter:SetDistanceAttenuation({ [0] = 1, [far / 3] = 0.5, [far] = 0 })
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
	return audio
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

local function anyoneNear(position: Vector3, distance: number): boolean
	for _, player in Players:GetPlayers() do
		local _, hrp = characterParts(player)
		if hrp and (hrp.Position - position).Magnitude < distance then
			return true
		end
	end
	return false
end

-- Sends a player back to a safe spot, facing the castle, with a flash and a caption.
local function throwBack(player: Player, spot: Vector3, caption: string, color: Color3)
	local now = os.clock()
	if lastHazard[player] and now - lastHazard[player] < HAZARD_COOLDOWN then
		return
	end
	local humanoid, hrp = characterParts(player)
	if not (humanoid and hrp) or humanoid.SeatPart then
		return
	end
	lastHazard[player] = now
	Story.Flash(player, color, 1)
	Story.Shake(player, 0.6, 0.5)
	hrp.AssemblyLinearVelocity = Vector3.zero
	local facing = Vector3.new(CENTER.X, spot.Y, CENTER.Z)
	player.Character:PivotTo(CFrame.lookAt(spot, facing))
	Story.Caption(player, caption, 4, Color3.fromRGB(230, 190, 150))
end

local function playerFromPart(part: BasePart): Player?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			return player
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

---------------------------------------------------------------------------
-- The drawbridge
---------------------------------------------------------------------------

local bridgeDown = false
local bridgeBusy = false
local bridgeDownSince = 0
local setBridge: (down: boolean) -> ()

local function setUpDrawbridge()
	local bridge = castle and castle:FindFirstChild("Drawbridge")
	local deck = bridge and bridge:FindFirstChild("Deck")
	local dressing = castle and castle:FindFirstChild("Gate_Dressing")
	if not (bridge and deck and deck:IsA("BasePart")) then
		warn("[CastleDreadmoor] the drawbridge is missing")
		return
	end
	local hingeX = bridge:GetAttribute("HingeX") or -595
	local hinge = CFrame.new(hingeX, GROUND_Y, CENTER.Z)
	-- the deck as it lies when it's down, kept in the hinge's space
	local downOffset = bridge:GetAttribute("DeckOffset")
	if typeof(downOffset) ~= "CFrame" then
		downOffset = hinge:ToObjectSpace(deck.CFrame)
		bridge:SetAttribute("DeckOffset", downOffset)
	end
	local angle = Instance.new("NumberValue")
	angle.Value = 90
	local function place()
		deck.CFrame = hinge * CFrame.Angles(0, 0, math.rad(angle.Value)) * downOffset
	end
	angle.Changed:Connect(place)
	place()

	local winch = dressing and dressing:FindFirstChild("Drawbridge_Winch")
	local lever = dressing and dressing:FindFirstChild("Drawbridge_Lever")
	local winchPrompt = winch and winch:FindFirstChild("Winch_Prompt", true) :: ProximityPrompt?
	local leverPrompt = lever and lever:FindFirstChild("Lever_Prompt", true) :: ProximityPrompt?
	local leverHandle = lever and lever:FindFirstChild("Lever_Handle") :: BasePart?
	local leverKnob = lever and lever:FindFirstChild("Lever_Knob") :: BasePart?
	local leverBase = lever and lever:FindFirstChild("Lever_Base") :: BasePart?
	local crank = winch and winch:FindFirstChild("Crank_Arm") :: BasePart?
	local handleUp = leverHandle and leverHandle.CFrame
	local knobUp = leverKnob and leverKnob.CFrame

	local function updatePrompts()
		local text = if bridgeDown then "Raise the drawbridge" else "Lower the drawbridge"
		for _, prompt in { winchPrompt, leverPrompt } do
			if prompt then
				prompt.ActionText = text
				prompt.Enabled = not bridgeBusy
			end
		end
		-- the lever leans one way when it's up and the other when it's down
		if leverHandle and leverBase and handleUp and knobUp then
			local pivot = CFrame.new(leverBase.Position + Vector3.new(0, 1, 0))
			local flip = if bridgeDown then CFrame.Angles(0, 0, math.rad(-50)) else CFrame.identity
			leverHandle.CFrame = pivot * flip * pivot:ToObjectSpace(handleUp)
			if leverKnob then
				leverKnob.CFrame = pivot * flip * pivot:ToObjectSpace(knobUp)
			end
		end
	end

	setBridge = function(down: boolean)
		if bridgeBusy or bridgeDown == down then
			return
		end
		bridgeBusy = true
		updatePrompts()
		local chains = playSound(deck, CHAINS, 1.2, 0.7, 200)
		chains.Looping = true
		playSound(deck, RUMBLE, 1.4, 0.55, 200)
		-- the winch's crank turns while it moves
		local spinning = true
		if crank then
			local crankHome = crank.CFrame
			local drum = winch and winch:FindFirstChild("Winch_Drum") :: BasePart?
			local axis = drum and drum.Position or crank.Position
			task.spawn(function()
				local a = 0
				while spinning do
					a += math.rad(if down then 20 else -20)
					local pivot = CFrame.new(axis)
					crank.CFrame = pivot * CFrame.Angles(0, 0, 0) * CFrame.fromAxisAngle(Vector3.zAxis, a) * pivot:ToObjectSpace(crankHome)
					task.wait(1 / 15)
				end
				crank.CFrame = crankHome
			end)
		end
		local tween = TweenService:Create(angle, TweenInfo.new(BRIDGE_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = if down then 0 else 90 })
		tween:Play()
		tween.Completed:Wait()
		spinning = false
		chains:Stop()
		playSound(deck, SLAM, 1.6, 0.6, 220)
		bridgeDown = down
		bridgeDownSince = os.clock()
		bridgeBusy = false
		updatePrompts()
	end

	for _, prompt in { winchPrompt, leverPrompt } do
		if prompt then
			prompt.Triggered:Connect(function()
				task.spawn(setBridge, not bridgeDown)
			end)
		end
	end
	updatePrompts()

	-- rise again on its own once it's been down a while and nobody's around
	task.spawn(function()
		while true do
			task.wait(5)
			if bridgeDown and not bridgeBusy and os.clock() - bridgeDownSince > BRIDGE_AUTO_RAISE then
				local middle = deck.Position
				if not anyoneNear(middle, BRIDGE_CLEAR_DISTANCE) and not workspace:GetAttribute("RitualPerforming") then
					setBridge(false)
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Boulder Run
---------------------------------------------------------------------------

local boulderFolder: Folder

local function rollBoulder(spawnPart: BasePart)
	local z = spawnPart.Position.Z + random:NextNumber(-spawnPart.Size.Z / 2 + 1, spawnPart.Size.Z / 2 - 1)
	local boulder = Instance.new("Part")
	boulder.Name = "Boulder"
	boulder.Shape = Enum.PartType.Ball
	boulder.Size = Vector3.one * BOULDER_SIZE
	boulder.Material = Enum.Material.Slate
	boulder.Color = Color3.fromRGB(78 + random:NextInteger(-8, 8), 74, 70)
	boulder.CustomPhysicalProperties = PhysicalProperties.new(2.4, 0.5, 0.1, 1, 1)
	boulder.CFrame = CFrame.new(spawnPart.Position.X, spawnPart.Position.Y, z) * CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
	boulder.AssemblyLinearVelocity = Vector3.new(random:NextNumber(18, 26), -4, 0)
	boulder.AssemblyAngularVelocity = Vector3.new(0, 0, -6)
	boulder.Parent = boulderFolder
	boulder:SetNetworkOwner(nil)
	local roll = playSound(boulder, ROLL, 1.1, random:NextNumber(0.45, 0.6), 140)
	roll.Looping = true
	playSound(spawnPart, THUD, 0.9, 0.5, 160)
	local born = os.clock()
	local touched
	touched = boulder.Touched:Connect(function(hit)
		local player = playerFromPart(hit)
		if player and boulder.AssemblyLinearVelocity.Magnitude > 6 then
			throwBack(player, RAMP_FOOT, "A boulder flattens you! Dodge them on the way up.", Color3.fromRGB(120, 100, 80))
		end
	end)
	task.spawn(function()
		while boulder.Parent do
			task.wait()
			-- keep them dodgeable: the ramp is steep enough to get them going far too fast
			local velocity = boulder.AssemblyLinearVelocity
			if velocity.Magnitude > BOULDER_TOP_SPEED then
				boulder.AssemblyLinearVelocity = velocity.Unit * BOULDER_TOP_SPEED
			end
			local p = boulder.Position
			if p.X > BOULDER_END_X or p.Y < -20 or os.clock() - born > BOULDER_LIFETIME then
				break
			end
		end
		touched:Disconnect()
		boulder:Destroy()
	end)
end

local function setUpBoulders()
	local hazards = castle and castle:FindFirstChild("Hazards")
	local arch = hazards and hazards:FindFirstChild("Boulder_Arch")
	local spawnPart = arch and arch:FindFirstChild("Boulder_Spawn")
	if not (spawnPart and spawnPart:IsA("BasePart")) then
		warn("[CastleDreadmoor] Boulder_Spawn is missing")
		return
	end
	boulderFolder = Instance.new("Folder")
	boulderFolder.Name = "Castle_Boulders"
	boulderFolder.Parent = workspace
	task.spawn(function()
		while true do
			task.wait(random:NextNumber(BOULDER_EVERY[1], BOULDER_EVERY[2]))
			if not spellBroken and anyoneNear(RAMP_MIDDLE, BOULDER_NEAR) then
				rollBoulder(spawnPart)
			end
		end
	end)
end

---------------------------------------------------------------------------
-- The swinging logs (the clients swing them; this only works out who they hit)
---------------------------------------------------------------------------

type Pendulum = { pivot: Vector3, length: number, amplitude: number, period: number, phase: number }
local pendulums: { Pendulum } = {}

-- Same formula as CastleDreadmoor.client.luau.
local function swingAngle(p: Pendulum, now: number): number
	return math.rad(p.amplitude) * math.sin(now / p.period * math.pi * 2 + p.phase)
end

local function setUpPendulums()
	for _, model in CollectionService:GetTagged("CastlePendulum") do
		if model:IsA("Model") then
			table.insert(pendulums, {
				pivot = model.WorldPivot.Position,
				length = model:GetAttribute("Length") or 27,
				amplitude = model:GetAttribute("Amplitude") or 58,
				period = model:GetAttribute("Period") or 3.4,
				phase = model:GetAttribute("Phase") or 0,
			})
		end
	end
end

local function checkPendulums(now: number)
	for _, p in pendulums do
		local angle = swingAngle(p, now)
		local blade = p.pivot + Vector3.new(0, -p.length * math.cos(angle), -p.length * math.sin(angle))
		for _, player in Players:GetPlayers() do
			local _, hrp = characterParts(player)
			if hrp then
				local offset = hrp.Position - blade
				if math.abs(offset.X) < 5 and Vector2.new(offset.Y, offset.Z).Magnitude < 4 then
					throwBack(player, RAMP_FOOT, "WHAM! The swinging log knocks you right back down the hill!", Color3.fromRGB(130, 40, 30))
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- The fire-breathing gargoyles
---------------------------------------------------------------------------

type Gargoyle = { model: Model, mouth: BasePart, fire: ParticleEmitter, light: PointLight, eyes: { BasePart }, targetX: number, window: { number }, state: string }
local gargoyles: { Gargoyle } = {}
local EYE_DIM = Color3.fromRGB(255, 120, 20)
local EYE_BRIGHT = Color3.fromRGB(255, 40, 20)

local function setUpGargoyles()
	local hazards = castle and castle:FindFirstChild("Hazards")
	if not hazards then
		return
	end
	for i, window in FIRE_WINDOWS do
		local model = hazards:FindFirstChild("Gargoyle_" .. i)
		local mouth = model and model:FindFirstChild("Mouth")
		local fire = mouth and mouth:FindFirstChild("Fire_Breath")
		local light = mouth and mouth:FindFirstChild("Fire_Light")
		if model and mouth and fire and light then
			local eyes = {}
			for _, part in model:GetChildren() do
				if part.Name == "Eye" and part:IsA("BasePart") then
					table.insert(eyes, part)
				end
			end
			table.insert(gargoyles, {
				model = model,
				mouth = mouth,
				fire = fire,
				light = light,
				eyes = eyes,
				targetX = model:GetAttribute("TargetX") or mouth.Position.X + 15,
				window = window,
				state = "idle",
			})
		end
	end
end

local function updateGargoyles(now: number)
	local t = now % FIRE_CYCLE
	for _, g in gargoyles do
		local start, finish = g.window[1], g.window[2]
		local state = "idle"
		if t >= start and t < finish then
			state = "fire"
		elseif (t >= start - FIRE_WARNING and t < start) or (start - FIRE_WARNING < 0 and t >= FIRE_CYCLE + start - FIRE_WARNING) then
			state = "warn"
		end
		if state ~= g.state then
			g.state = state
			g.fire.Enabled = state == "fire"
			g.light.Enabled = state == "fire"
			for _, eye in g.eyes do
				eye.Color = if state == "idle" then EYE_DIM else EYE_BRIGHT
				eye.Size = if state == "idle" then Vector3.new(0.5, 0.35, 0.2) else Vector3.new(0.6, 0.5, 0.2)
			end
			if state == "fire" then
				playSound(g.mouth, FIRE, 1.4, random:NextNumber(0.85, 1), 150)
			end
		end
		if state == "fire" then
			for _, player in Players:GetPlayers() do
				local _, hrp = characterParts(player)
				if hrp then
					local p = hrp.Position
					if math.abs(p.X - g.targetX) < FIRE_HALF_LENGTH and math.abs(p.Z - CENTER.Z) < 11 and p.Y < GROUND_Y + 10 and p.Y > GROUND_Y - 6 then
						throwBack(player, BANK, "The gargoyles' fire drives you back! Cross between their breaths.", Color3.fromRGB(255, 120, 40))
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- The moat
---------------------------------------------------------------------------

local function inMoat(player: Player): boolean
	local _, hrp = characterParts(player)
	if not hrp then
		return false
	end
	local p = hrp.Position
	local square = math.max(math.abs(p.X - CENTER.X), math.abs(p.Z - CENTER.Z))
	return square > MOAT_IN and square < MOAT_OUT and p.Y < MOAT_SURFACE and p.Y > GROUND_Y - 24
end

local function checkMoat()
	for _, player in Players:GetPlayers() do
		if inMoat(player) then
			-- an alligator comes for them; its bite throws them out
			MoatGators.Attack(player, function()
				return not spellBroken and inMoat(player)
			end, function()
				throwBack(player, BANK, "SNAP! An alligator lunges at you and you scramble out onto the bank!", Color3.fromRGB(60, 90, 40))
			end)
		end
	end
end

---------------------------------------------------------------------------
-- The Magic Wand: picking it up breaks the castle's spell
---------------------------------------------------------------------------

local GARGOYLE_EYE_DEAD = Color3.fromRGB(70, 70, 74)

local function stillHazards()
	-- the boulders already rolling crumble away
	if boulderFolder then
		for _, boulder in boulderFolder:GetChildren() do
			if boulder:IsA("BasePart") then
				boulder.Anchored = true
				TweenService:Create(boulder, TweenInfo.new(1.2), { Transparency = 1, Size = Vector3.one }):Play()
				task.delay(1.3, boulder.Destroy, boulder)
			end
		end
	end
	-- the gargoyles go dark for good
	for _, g in gargoyles do
		g.state = "dead"
		g.fire.Enabled = false
		g.light.Enabled = false
		for _, eye in g.eyes do
			eye.Color = GARGOYLE_EYE_DEAD
			eye.Material = Enum.Material.Slate
			eye.Size = Vector3.new(0.5, 0.35, 0.2)
		end
	end
end

local function breakSpell(player: Player?)
	if spellBroken then
		return
	end
	spellBroken = true
	workspace:SetAttribute("CastleSpellBroken", true)
	stillHazards()
	Story.Flash(nil, Color3.fromRGB(190, 120, 255), 1.2)
	local who = if player then CharacterSelect.NameOf(player) else "Someone"
	Story.Caption(nil, who .. " found the magic wand! Castle Dreadmoor's spell is broken: the boulders, logs and gargoyles fall still, and the alligators fall asleep.", 7, Color3.fromRGB(215, 180, 255))
end

local function setUpWand()
	local wand = CollectionService:GetTagged("FloatingWand")[1]
	local prompt = wand and wand:FindFirstChild("Wand_Prompt", true) :: ProximityPrompt?
	if not (wand and prompt) then
		warn("[CastleDreadmoor] the magic wand (tagged FloatingWand) is missing")
		return
	end
	local taken = false
	prompt.Triggered:Connect(function(player)
		local humanoid = characterParts(player)
		if taken or not humanoid then
			return
		end
		taken = true
		prompt.Enabled = false
		local tip = wand:FindFirstChild("Tip_Crystal", true) :: BasePart?
		playSound(tip or wand.PrimaryPart or prompt.Parent :: BasePart, SPELL, 1.2, 1.3, 120)
		StoryTools.Give(player, "Magic_Wand")
		breakSpell(player)
		-- the wand on the stump fades away (it's in the player's hand now)
		for _, part in wand:GetDescendants() do
			if part:IsA("BasePart") then
				TweenService:Create(part, TweenInfo.new(0.6), { Transparency = 1 }):Play()
			elseif part:IsA("ParticleEmitter") or part:IsA("Light") then
				part.Enabled = false
			end
		end
		task.delay(0.7, wand.Destroy, wand)
	end)
end

---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- The keep: where the book's secrets are kept
---------------------------------------------------------------------------

local function setUpSecret(part: Instance)
	if not part:IsA("BasePart") or part:FindFirstChild("Read_Prompt") then
		return
	end
	local label = part:GetAttribute("Label") or "Secret"
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Read_Prompt"
	prompt.ActionText = "Read"
	prompt.ObjectText = label
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		local text = part:GetAttribute("Text")
		if typeof(text) ~= "string" then
			return
		end
		playSound(part, PAGE, 0.8, 1, 30)
		playSound(part, WHISPER, 0.35, 0.8, 30)
		Story.Caption(player, label .. "\n" .. text, 7, SECRET_COLOR)
	end)
end

local function setUpSecrets()
	for _, part in CollectionService:GetTagged(SECRET_TAG) do
		setUpSecret(part)
	end
	CollectionService:GetInstanceAddedSignal(SECRET_TAG):Connect(setUpSecret)
end

function CastleDreadmoor.Init()
	castle = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("Castle_Dreadmoor", 30) :: Model?
	if not castle then
		warn("[CastleDreadmoor] Workspace.Cassmoor.Greybox.Castle_Dreadmoor is missing")
		return
	end
	Players.PlayerRemoving:Connect(function(player)
		lastHazard[player] = nil
	end)
	setUpDrawbridge()
	setUpBoulders()
	setUpPendulums()
	setUpGargoyles()
	setUpWand()
	setUpSecrets()
	MoatGators.Init()
	if workspace:GetAttribute("CastleSpellBroken") then
		breakSpell(nil)
	end

	local moatTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		if spellBroken then
			return
		end
		local now = workspace:GetServerTimeNow()
		checkPendulums(now)
		updateGargoyles(now)
		moatTimer += dt
		if moatTimer > 0.25 then
			moatTimer = 0
			checkMoat()
		end
	end)
end

return CastleDreadmoor
