-- CreepySounds: the sounds of the Lair Forest and of Santa and Rudolph's lair.
-- Runs on each client, so every player hears their own surroundings.
--   * Creepy forest (where only the dead trees grow): cold wind, a ghostly bed of
--     sound, and now and then a snapping branch, distant wolves or a low growl
--     somewhere in the trees around you.
--   * Creepy owls (Models tagged "CreepyOwl", built in Studio): they hoot from
--     their branches and turn their heads to watch you walk past.
--   * The lair: an evil drone and slow, threatening pulses. When you walk in,
--     giant Santa booms "Who goes there?", laughs and warns you that you should not
--     have come here, and Rudolph growls.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter / AudioDeviceOutput);
-- SoundService.DefaultListenerLocation is Camera, so 3D sounds are heard from
-- the camera.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")

local player = Players.LocalPlayer

-- Where things are (matches the map built in Studio)
local CREEPY_START_Z = 1900 -- creepy trees are mixing in with the last pines here
local CREEPY_FULL_Z = 2050 -- only creepy trees from here on
local FOREST_HALF_WIDTH = 260
local LAIR_DOOR_Z = 2797 -- inside the mountain once you're past the door
local LAIR_HALF_WIDTH = 66
local LAIR_END_Z = 2980
local LAIR_ROOF_Y = 64
local CAVERN_START_Z = 2848 -- Santa speaks when you reach the end of the tunnel
local SANTA_HEAD = Vector3.new(0, 42.9, 2958.5)
local RUDOLPH_HEAD = Vector3.new(-26.7, 31.9, 2918.7)

local FADE_SPEED = 0.8 -- how quickly ambience fades in and out
local SANTA_COOLDOWN = 30 -- seconds before Santa will speak again after you leave and come back
local OWL_WATCH_RADIUS = 70 -- owls turn their heads toward players this close
local OWL_HOOT_RADIUS = 90
local OWL_MAX_TURN = math.rad(160) -- owls can turn their heads a long way round

-- Pro Sound Effects / APM / DistroKid library sounds from the Creator Store
local ASSETS = {
	forestWind = "rbxassetid://78611515604605", -- "Midnight Wind Through Woodland"
	forestGhosts = "rbxassetid://9114244977", -- "Electric Forest Airy Washy Shrieky 4 (SFX)"
	branchSnap = "rbxassetid://9119577515", -- "Stalk Snaps 1 (SFX)"
	wolves = "rbxassetid://9120052385", -- "Timber Wolves Small Pack 2 (SFX)"
	coyote = "rbxassetid://9113952977", -- "Coyote Occasional Distant Accompaniment 1 (SFX)"
	growl = "rbxassetid://9114628620", -- "Goliath Vocal Deep Growling Voice 21 (SFX)"
	owlHoots = {
		"rbxassetid://9117181540", -- "Owl Hooting Reverberant Several 1 (SFX)"
		"rbxassetid://9117181875", -- "Owl Hooting Reverberant Several 3 (SFX)"
		"rbxassetid://9117181886", -- "Owl Hooting Reverberant Several 2 (SFX)"
	},
	lairDrone = "rbxassetid://9114353273", -- "Evil Drone Deep Rumbly Mystical Ghostly 2 (SFX)"
	lairPulses = "rbxassetid://9039689747", -- "Invisible Threat" (APM)
	rudolphGrowl = "rbxassetid://9114628818", -- "Goliath Vocal Deep Growling Voice 22 (SFX)"
}

local random = Random.new()

---------------------------------------------------------------------------
-- Audio helpers
---------------------------------------------------------------------------

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = target
end

local output = Instance.new("AudioDeviceOutput")
output.Name = "CreepySoundsOutput"
output.Parent = SoundService

-- A looping 2D sound, faded in and out by setting its volume each frame.
local function makeLoop(name: string, asset: string): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Name = name
	audio.Asset = asset
	audio.Looping = true
	audio.Volume = 0
	audio.Parent = SoundService
	connect(audio, output)
	return audio
end

-- An invisible, local-only part that 3D one-shot sounds play from.
local function makeSpeaker(name: string, position: Vector3, curve: { [number]: number }): (BasePart, AudioEmitter)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = position
	part.Parent = workspace

	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation(curve)
	emitter.Parent = part
	return part, emitter
end

local function makeOneShot(emitter: AudioEmitter, asset: string, volume: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.Parent = emitter.Parent
	connect(audio, emitter)
	return audio
end

local function playFromStart(audio: AudioPlayer)
	audio:Stop()
	audio.TimePosition = 0
	audio:Play()
end

---------------------------------------------------------------------------
-- Forest
---------------------------------------------------------------------------

local forestWind = makeLoop("ForestWind", ASSETS.forestWind)
local forestGhosts = makeLoop("ForestGhosts", ASSETS.forestGhosts)

local forestSpeaker, forestEmitter = makeSpeaker("ForestNoise", Vector3.zero, { [0] = 1, [40] = 0.6, [160] = 0 })
local forestNoises = {
	{ audio = makeOneShot(forestEmitter, ASSETS.branchSnap, 1.6), minDistance = 14, maxDistance = 28 },
	{ audio = makeOneShot(forestEmitter, ASSETS.wolves, 0.9), minDistance = 70, maxDistance = 110 },
	{ audio = makeOneShot(forestEmitter, ASSETS.coyote, 1.0), minDistance = 60, maxDistance = 100 },
	{ audio = makeOneShot(forestEmitter, ASSETS.growl, 0.8), minDistance = 30, maxDistance = 45 },
}

local owlSpeaker, owlEmitter = makeSpeaker("OwlHoot", Vector3.zero, { [0] = 1, [30] = 0.7, [OWL_HOOT_RADIUS + 30] = 0 })
local owlHoots = {}
for _, asset in ASSETS.owlHoots do
	table.insert(owlHoots, makeOneShot(owlEmitter, asset, 1.3))
end

local function playForestNoise(rootPosition: Vector3)
	local noise = forestNoises[random:NextInteger(1, #forestNoises)]
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = random:NextNumber(noise.minDistance, noise.maxDistance)
	forestSpeaker.Position = rootPosition + Vector3.new(math.cos(angle) * distance, 2, math.sin(angle) * distance)
	playFromStart(noise.audio)
end

---------------------------------------------------------------------------
-- Owls: hoot, and turn their heads to watch the player
---------------------------------------------------------------------------

type Owl = {
	model: Model,
	head: Model,
	restPivot: CFrame, -- the head's pivot when looking straight ahead
	turn: number, -- current head turn in radians
}

local owls: { [Model]: Owl } = {}

local function addOwl(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local head = model:FindFirstChild("Owl_Head")
	if not head or not head:IsA("Model") or not head.PrimaryPart then
		return
	end
	owls[model] = { model = model, head = head, restPivot = head:GetPivot(), turn = 0 }
end

for _, model in CollectionService:GetTagged("CreepyOwl") do
	addOwl(model)
end
CollectionService:GetInstanceAddedSignal("CreepyOwl"):Connect(addOwl)
CollectionService:GetInstanceRemovedSignal("CreepyOwl"):Connect(function(model)
	owls[model] = nil
end)

local function updateOwls(dt: number, watchPosition: Vector3?)
	for model, owl in owls do
		if not model.Parent then
			owls[model] = nil
			continue
		end
		local target = 0
		local rest = owl.restPivot
		if watchPosition and (watchPosition - rest.Position).Magnitude < OWL_WATCH_RADIUS then
			local toPlayer = rest:PointToObjectSpace(watchPosition)
			-- the owl's face is on its -Z side; angle round the vertical axis toward the player
			target = math.clamp(math.atan2(-toPlayer.X, -toPlayer.Z), -OWL_MAX_TURN, OWL_MAX_TURN)
		end
		local turn = owl.turn + (target - owl.turn) * math.min(dt * 2.5, 1)
		if math.abs(turn - owl.turn) > 0.0005 then
			owl.turn = turn
			owl.head:PivotTo(rest * CFrame.Angles(0, turn, 0))
		end
	end
end

local function hootFromNearestOwl(rootPosition: Vector3): boolean
	local best, bestDistance = nil, OWL_HOOT_RADIUS
	for _, owl in owls do
		local distance = (owl.restPivot.Position - rootPosition).Magnitude
		if distance < bestDistance then
			best, bestDistance = owl, distance
		end
	end
	if not best then
		return false
	end
	owlSpeaker.Position = best.restPivot.Position
	playFromStart(owlHoots[random:NextInteger(1, #owlHoots)])
	return true
end

---------------------------------------------------------------------------
-- The lair
---------------------------------------------------------------------------

local lairDrone = makeLoop("LairDrone", ASSETS.lairDrone)
local lairPulses = makeLoop("LairPulses", ASSETS.lairPulses)

local rudolphSpeaker, rudolphEmitter = makeSpeaker("RudolphVoice", RUDOLPH_HEAD, { [0] = 1, [60] = 0.6, [160] = 0 })
local rudolphGrowl = makeOneShot(rudolphEmitter, ASSETS.rudolphGrowl, 1.8)
rudolphGrowl.PlaybackSpeed = 0.8

-- Santa's voice: deep, slow text-to-speech with a big cave echo
local santaSpeaker, santaEmitter = makeSpeaker("SantaVoice", SANTA_HEAD, { [0] = 1, [80] = 0.8, [200] = 0 })
local santaReverb = Instance.new("AudioReverb")
santaReverb.DecayTime = 2.5
santaReverb.WetLevel = -4
santaReverb.Parent = santaSpeaker
connect(santaReverb, santaEmitter)

local function makeSantaLine(text: string, pitch: number, speed: number): AudioTextToSpeech
	local speech = Instance.new("AudioTextToSpeech")
	speech.Text = text
	speech.VoiceId = "1" -- British male, pitched down
	speech.Pitch = pitch
	speech.Speed = speed
	speech.Volume = 2.5
	speech.Parent = santaSpeaker
	connect(speech, santaReverb)
	return speech
end

local whoGoesThere = makeSantaLine("Who goes there?", -9, 0.8)
-- ("Ho ho ho" is blocked by the text filter, so Santa laughs "Hah... hah... hah...")
local SANTA_WARNING = "Hah... hah... hah... You should not have come here."
local santaLaugh = makeSantaLine(SANTA_WARNING, -11, 0.7)

-- Generate the voice lines one at a time: asking for both at once gets rate limited.
task.spawn(function()
	for _, speech in { whoGoesThere, santaLaugh } do
		local loaded = false
		for attempt = 1, 4 do
			local ok, status = pcall(function()
				return speech:LoadAsync()
			end)
			if ok and status == Enum.AssetFetchStatus.Success then
				loaded = true
				break
			end
			task.wait(3 * attempt)
		end
		if not loaded then
			warn("[CreepySounds] Couldn't generate Santa's line: " .. speech.Text)
		end
	end
end)

local santaSpeaking = false
local lastSantaTime = -math.huge

local function santaSpeaks()
	if santaSpeaking then
		return
	end
	santaSpeaking = true
	lastSantaTime = os.clock()
	task.spawn(function()
		pcall(function()
			TextChatService:DisplayBubble(santaSpeaker, "Who goes there?")
		end)
		whoGoesThere.TimePosition = 0
		whoGoesThere:Play()
		task.wait(math.max(whoGoesThere.TimeLength, 1.5) + 0.8)
		pcall(function()
			TextChatService:DisplayBubble(santaSpeaker, SANTA_WARNING)
		end)
		santaLaugh.TimePosition = 0
		santaLaugh:Play()
		task.wait(math.max(santaLaugh.TimeLength, 2) + 1.5)
		playFromStart(rudolphGrowl)
		santaSpeaking = false
	end)
end

---------------------------------------------------------------------------
-- Main loop
---------------------------------------------------------------------------

local function forestStrength(position: Vector3): number
	if math.abs(position.X) > FOREST_HALF_WIDTH or position.Z >= LAIR_DOOR_Z then
		return 0
	end
	return math.clamp((position.Z - CREEPY_START_Z) / (CREEPY_FULL_Z - CREEPY_START_Z), 0, 1)
end

local function isInLair(position: Vector3): boolean
	return position.Z > LAIR_DOOR_Z
		and position.Z < LAIR_END_Z
		and math.abs(position.X) < LAIR_HALF_WIDTH
		and position.Y < LAIR_ROOF_Y
end

local function setLoop(audio: AudioPlayer, volume: number)
	audio.Volume = volume
	if volume > 0.01 and not audio.IsPlaying then
		audio:Play()
	elseif volume <= 0.01 and audio.IsPlaying then
		audio:Stop()
	end
end

local forestLevel, lairLevel = 0, 0
local nextForestNoise = os.clock() + 6
local nextHoot = os.clock() + 4
local nextGrowl = os.clock() + 12
local wasInCavern = false

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and root.Position

	local forestTarget = position and forestStrength(position) or 0
	local lairTarget = (position and isInLair(position)) and 1 or 0
	local step = math.min(dt * FADE_SPEED, 1)
	forestLevel += (forestTarget - forestLevel) * step
	lairLevel += (lairTarget - lairLevel) * step

	setLoop(forestWind, 0.9 * forestLevel)
	setLoop(forestGhosts, 0.55 * forestLevel)
	setLoop(lairDrone, 1.2 * lairLevel)
	setLoop(lairPulses, 0.7 * lairLevel)

	local head = character and character:FindFirstChild("Head")
	updateOwls(dt, head and head.Position or position)

	if not position then
		return
	end
	local now = os.clock()

	if forestTarget > 0.6 then
		if now >= nextHoot then
			nextHoot = now + random:NextNumber(7, 16)
			hootFromNearestOwl(position)
		end
		if now >= nextForestNoise then
			nextForestNoise = now + random:NextNumber(9, 20)
			playForestNoise(position)
		end
	end

	local inCavern = lairTarget > 0 and position.Z > CAVERN_START_Z
	if inCavern and not wasInCavern and now - lastSantaTime > SANTA_COOLDOWN then
		santaSpeaks()
		nextGrowl = now + random:NextNumber(14, 22)
	end
	wasInCavern = inCavern
	if lairTarget > 0 and not santaSpeaking and now >= nextGrowl then
		nextGrowl = now + random:NextNumber(12, 24)
		playFromStart(rudolphGrowl)
	end
end)
