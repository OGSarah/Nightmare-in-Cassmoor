-- CreepySounds: the sounds of Frostbite Hollow (the creepy forest) and of
-- Santa and Rudolph's lair.
-- Runs on each client, so every player hears their own surroundings.
--   * Frostbite Hollow (where only the willows and dead Burmis trees grow): cold
--     wind, a ghostly bed of sound, and now and then a snapping branch, distant wolves or a low growl
--     somewhere in the trees around you.
--   * The lair: an evil drone and slow, threatening pulses. When you walk in,
--     giant Santa booms "Who goes there?", laughs and warns you that you should not
--     have come here (see SantaVoice), and Rudolph growls.
-- The owls have their own script (CreepyOwls), and so do the giants' chase
-- sounds (GiantChase).
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter, or AudioMix for 2D);
-- 3D sounds are heard by AudioMix's listener on the camera.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local SantaVoice = require(ReplicatedStorage.Modules.SantaVoice)

local player = Players.LocalPlayer

-- Where things are (matches the map built in Studio)
local CREEPY_START_Z = 2125 -- the archway: the wind and creepy sounds start fading in here
local CREEPY_FULL_Z = 2260 -- full strength from here on
local FOREST_HALF_WIDTH = 260
local LAIR_DOOR_Z = 3357 -- inside the mountain once you're past the door
local LAIR_HALF_WIDTH = 66
local LAIR_END_Z = 3540
local LAIR_ROOF_Y = 160
local CAVERN_START_Z = 3408 -- Santa speaks when you reach the end of the tunnel
local RUDOLPH_HEAD = Vector3.new(-26.7, 127.9, 3478.7)

local FADE_SPEED = 0.8 -- how quickly ambience fades in and out
local SANTA_COOLDOWN = 30 -- seconds before Santa will speak again after you leave and come back

-- Pro Sound Effects / APM / DistroKid library sounds from the Creator Store
local ASSETS = {
	forestWind = "rbxassetid://78611515604605", -- "Midnight Wind Through Woodland"
	forestGhosts = "rbxassetid://9114244977", -- "Electric Forest Airy Washy Shrieky 4 (SFX)"
	branchSnap = "rbxassetid://9119577515", -- "Stalk Snaps 1 (SFX)"
	wolves = "rbxassetid://9120052385", -- "Timber Wolves Small Pack 2 (SFX)"
	coyote = "rbxassetid://9113952977", -- "Coyote Occasional Distant Accompaniment 1 (SFX)"
	growl = "rbxassetid://9114628620", -- "Goliath Vocal Deep Growling Voice 21 (SFX)"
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

local output = AudioMix.Output("Ambience")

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

local function playForestNoise(rootPosition: Vector3)
	local noise = forestNoises[random:NextInteger(1, #forestNoises)]
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = random:NextNumber(noise.minDistance, noise.maxDistance)
	forestSpeaker.Position = rootPosition + Vector3.new(math.cos(angle) * distance, 2, math.sin(angle) * distance)
	playFromStart(noise.audio)
end

---------------------------------------------------------------------------
-- The lair
---------------------------------------------------------------------------

local lairDrone = makeLoop("LairDrone", ASSETS.lairDrone)
local lairPulses = makeLoop("LairPulses", ASSETS.lairPulses)

local rudolphSpeaker, rudolphEmitter = makeSpeaker("RudolphVoice", RUDOLPH_HEAD, { [0] = 1, [60] = 0.6, [160] = 0 })
local rudolphGrowl = makeOneShot(rudolphEmitter, ASSETS.rudolphGrowl, 1.8)
rudolphGrowl.PlaybackSpeed = 0.8

-- Santa's voice (see SantaVoice). ("Ho ho ho" is blocked by the text filter,
-- so Santa laughs "Hah... hah... hah...")
SantaVoice.AddLine("WhoGoesThere", "Who goes there?", -9, 0.8)
SantaVoice.AddLine("Warning", "Hah... hah... hah... You should not have come here.", -11, 0.7)

-- Rudolph's growl follows his head when he leaves to hunt.
local rudolphHead: BasePart? = nil
local function findRudolphHead(): BasePart?
	if rudolphHead and rudolphHead.Parent then
		return rudolphHead
	end
	for _, giant in CollectionService:GetTagged("LairGiant") do
		if giant:GetAttribute("GiantName") == "Rudolph" then
			local head = giant:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				rudolphHead = head
				return head
			end
		end
	end
	return nil
end

local function isSantaHome(): boolean
	if workspace:GetAttribute("ChristmasSaved") then
		return false -- he's good again, and later gone home to the North Pole
	end
	for _, giant in CollectionService:GetTagged("LairGiant") do
		if giant:GetAttribute("GiantName") == "Santa" then
			return (giant:GetAttribute("GiantState") or "Home") == "Home"
		end
	end
	return true
end

local santaSpeaking = false
local lastSantaTime = -math.huge

local function santaSpeaks()
	if santaSpeaking then
		return
	end
	santaSpeaking = true
	lastSantaTime = os.clock()
	task.spawn(function()
		local seconds = SantaVoice.Say("WhoGoesThere")
		task.wait(math.max(seconds, 1.5) + 0.8)
		if isSantaHome() then
			seconds = SantaVoice.Say("Warning")
			task.wait(math.max(seconds, 2) + 1.5)
		end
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

	local head = findRudolphHead()
	if head then
		rudolphSpeaker.Position = head.Position
	end

	if not position then
		return
	end
	local now = os.clock()

	if forestTarget > 0.6 and now >= nextForestNoise then
		nextForestNoise = now + random:NextNumber(9, 20)
		playForestNoise(position)
	end

	local inCavern = lairTarget > 0 and position.Z > CAVERN_START_Z
	if inCavern and not wasInCavern and now - lastSantaTime > SANTA_COOLDOWN and isSantaHome() then
		santaSpeaks()
		nextGrowl = now + random:NextNumber(14, 22)
	end
	wasInCavern = inCavern
	if lairTarget > 0 and not santaSpeaking and now >= nextGrowl then
		nextGrowl = now + random:NextNumber(12, 24)
		playFromStart(rudolphGrowl)
	end
end)
