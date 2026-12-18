-- NorthPole: the moving toys at Santa's Village, on each client.
--   * Models tagged "ToyTrain" go round and round their track. The whole train
--     turns about a vertical axis through its Centre attribute (Vector3) at
--     Speed radians a second (default 0.5), engine first.
--   * Models tagged "ConveyorBelt" carry the toys in their Belt_Toys folder
--     round a stadium-shaped loop: two straights 2 * HalfLength long joined by
--     half circles of Radius, centred on Centre, at Speed studs a second. Each
--     toy's Offset attribute (0 to 1) says how far round the loop it starts.
--   * Parts tagged "SpinningGear" turn about their own X axis (a cylinder's
--     axis) at Spin radians a second.
-- They are all anchored decorations, so each client moves its own copy, and
-- only while the camera is near.
--
-- It also plays the village's sounds, only on this client:
--   * Christmas music, a playlist that fades in once your character is past
--     the front gate (inside the moat, east of the gate) and fades out when
--     you leave.
--   * The toy trains clack round their track and blow their whistle now and
--     then; the conveyor belt hums, the toy machines clank and ding, the
--     elves' workbenches hammer, the reindeer snort and Santa's sleigh
--     jingles (once he's flown home in it). Each sound comes from where it
--     is, so you hear it as you get near.
-- (The fireplace in Santa's House crackles through its FireCrackle tag, in HomeLife.)
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter / AudioDeviceOutput).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local AudioMix = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("AudioMix"))

local ACTIVE_DISTANCE = 220

type Train = { model: Model, centre: Vector3, speed: number, base: CFrame, angle: number }
type Toy = { model: Model, offset: number, rel: CFrame }
type Belt = { model: Model, centre: Vector3, half: number, radius: number, speed: number, toys: { Toy }, travelled: number }
type Gear = { part: BasePart, spin: number, base: CFrame, angle: number }

local trains: { [Model]: Train } = {}
local belts: { [Model]: Belt } = {}
local gears: { [BasePart]: Gear } = {}

-- the train's parts in its own space, relative to the turning axis
local function addTrain(model: Instance)
	if not model:IsA("Model") or trains[model] then
		return
	end
	local centre = model:GetAttribute("Centre")
	if typeof(centre) ~= "Vector3" then
		return
	end
	local axis = CFrame.new(centre)
	local base = axis:ToObjectSpace(model:GetPivot())
	-- turn the way that takes the caboose toward the engine
	local direction = 1
	local engine, caboose = model:FindFirstChild("Engine"), model:FindFirstChild("Caboose")
	if engine and engine:IsA("BasePart") and caboose and caboose:IsA("BasePart") then
		local e = engine.Position - centre
		local c = caboose.Position - centre
		local nudged = CFrame.Angles(0, 0.05, 0):VectorToWorldSpace(c)
		if (nudged - e).Magnitude > (c - e).Magnitude then
			direction = -1
		end
	end
	trains[model] = {
		model = model,
		centre = centre,
		speed = (model:GetAttribute("Speed") or 0.5) * direction,
		base = base,
		angle = 0,
	}
end

-- where a point that has gone `s` studs round the belt is, facing along the belt
local function beltFrame(belt: Belt, s: number): CFrame
	local half, r, c = belt.half, belt.radius, belt.centre
	local straight = 2 * half
	local arc = math.pi * r
	local loop = 2 * straight + 2 * arc
	s %= loop
	local pos, heading
	if s < straight then
		pos = Vector3.new(c.X - half + s, c.Y, c.Z + r)
		heading = Vector3.new(1, 0, 0)
	elseif s < straight + arc then
		local a = (s - straight) / r -- 0 .. pi, from +z round through +x to -z
		pos = Vector3.new(c.X + half + math.sin(a) * r, c.Y, c.Z + math.cos(a) * r)
		heading = Vector3.new(math.cos(a), 0, -math.sin(a))
	elseif s < 2 * straight + arc then
		local d = s - straight - arc
		pos = Vector3.new(c.X + half - d, c.Y, c.Z - r)
		heading = Vector3.new(-1, 0, 0)
	else
		local a = (s - 2 * straight - arc) / r -- 0 .. pi, from -z round through -x to +z
		pos = Vector3.new(c.X - half - math.sin(a) * r, c.Y, c.Z - math.cos(a) * r)
		heading = Vector3.new(-math.cos(a), 0, math.sin(a))
	end
	return CFrame.lookAt(pos, pos + heading)
end

local function beltLength(belt: Belt): number
	return 4 * belt.half + 2 * math.pi * belt.radius
end

local function addBelt(model: Instance)
	if not model:IsA("Model") or belts[model] then
		return
	end
	local centre = model:GetAttribute("Centre")
	local holder = model:FindFirstChild("Belt_Toys")
	if typeof(centre) ~= "Vector3" or not holder then
		return
	end
	local belt: Belt = {
		model = model,
		centre = centre,
		half = model:GetAttribute("HalfLength") or 20,
		radius = model:GetAttribute("Radius") or 5,
		speed = model:GetAttribute("Speed") or 4,
		toys = {},
		travelled = 0,
	}
	local length = beltLength(belt)
	for _, toy in holder:GetChildren() do
		if toy:IsA("Model") then
			local offset = (toy:GetAttribute("Offset") or 0) * length
			-- keep the toy's height and turn as built, relative to the belt
			local frame = beltFrame(belt, offset)
			table.insert(belt.toys, { model = toy, offset = offset, rel = frame:ToObjectSpace(toy:GetPivot()) })
		end
	end
	belts[model] = belt
end

local function addGear(part: Instance)
	if not part:IsA("BasePart") or gears[part] then
		return
	end
	gears[part] = { part = part, spin = part:GetAttribute("Spin") or 1, base = part.CFrame, angle = 0 }
end

local function watch(tag: string, add: (Instance) -> (), list: { [any]: any })
	for _, item in CollectionService:GetTagged(tag) do
		add(item)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(item)
		list[item] = nil
	end)
end

watch("ToyTrain", addTrain, trains)
watch("ConveyorBelt", addBelt, belts)
watch("SpinningGear", addGear, gears)

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < ACTIVE_DISTANCE
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for _, train in trains do
		if near(train.centre) then
			train.angle += train.speed * dt
			train.model:PivotTo(CFrame.new(train.centre) * CFrame.Angles(0, train.angle, 0) * train.base)
		end
	end
	for _, belt in belts do
		if near(belt.centre) then
			belt.travelled += belt.speed * dt
			for _, toy in belt.toys do
				if toy.model.Parent then
					toy.model:PivotTo(beltFrame(belt, toy.offset + belt.travelled) * toy.rel)
				end
			end
		end
	end
	for _, gear in gears do
		if near(gear.base.Position) then
			gear.angle += gear.spin * dt
			gear.part.CFrame = gear.base * CFrame.Angles(gear.angle, 0, 0)
		end
	end
end)

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------

local ISLAND_CENTRE = Vector3.new(570, 0, -1420)
local ISLAND_RADIUS = 150 -- the island's edge, inside the moat
local GATE_X = 436 -- just inside the front gate
local SOUND_DISTANCE = 140 -- sounds only play while the camera is this close

local MUSIC_VOLUME = 0.45
local MUSIC_FADE = 2.5 -- seconds to fade fully in or out
local PLAYLIST = {
	"rbxassetid://1839945406", -- "Jingle Bells" (APM)
	"rbxassetid://1838667168", -- "We Wish You A Merry Christmas (Instrumental)" (APM)
	"rbxassetid://1841342574", -- "Santa Claus is Coming" (APM)
	"rbxassetid://9046740461", -- "Winter Holidays" (APM)
	"rbxassetid://1838667764", -- "Christmas Tree" (APM)
	"rbxassetid://9046741231", -- "Wrapping Gifts" (APM)
	"rbxassetid://1846489582", -- "Jingle Bells" (APM)
	"rbxassetid://1836686862", -- "Xmas Winter" (APM)
}

local SOUNDS = {
	trainClack = "rbxassetid://132385241132916", -- "Toy Train Clack"
	whistles = {
		"rbxassetid://9120223157", -- toy train whistles (ProSoundEffects)
		"rbxassetid://9120223578",
		"rbxassetid://9120223878",
		"rbxassetid://9120222876",
		"rbxassetid://9120223277",
	},
	conveyor = "rbxassetid://9113910414", -- "Conveyor Belt 1"
	clank = "rbxassetid://9116639168", -- "Metal Hammering 1"
	ding = "rbxassetid://138277374585498", -- chime
	hammer = "rbxassetid://9114757198", -- "Hammer Nail Into Wood 4"
	snorts = {
		"rbxassetid://9113629973", -- breaths, pitched up into reindeer snorts
		"rbxassetid://9113630433",
		"rbxassetid://9113629809",
	},
	sleighBells = "rbxassetid://6974173557",
}

local random = Random.new()

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = source
end

-- an AudioPlayer heard from `parent`, fading to nothing `hearing` studs away
local function makeSound(parent: Instance, asset: string, volume: number, hearing: number, looping: boolean): AudioPlayer
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [8] = 0.8, [hearing / 2] = 0.35, [hearing] = 0 })
	emitter.Parent = parent
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Looping = looping
	audio.Volume = volume
	audio.Parent = parent
	connect(audio, emitter)
	return audio
end

-- an invisible local part for sounds that come from a place, not a moving thing
local function speaker(name: string, position: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = "NorthPole_" .. name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	part.Parent = workspace
	return part
end

local function playFromStart(audio: AudioPlayer)
	audio:Stop()
	audio.TimePosition = 0
	audio:Play()
end

local function cameraNear(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < SOUND_DISTANCE
end

-- Music ----------------------------------------------------------------------

local output = AudioMix.Output("Music")

local music = Instance.new("AudioPlayer")
music.Name = "NorthPoleMusic"
music.Volume = 0
music.Parent = SoundService
connect(music, output)

local track = random:NextInteger(1, #PLAYLIST)
music.Asset = PLAYLIST[track]
music.Ended:Connect(function()
	track = track % #PLAYLIST + 1
	music.Asset = PLAYLIST[track]
	music.TimePosition = 0
	if music.Volume > 0 then
		music:Play()
	end
end)

local function insideGate(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local p = root.Position
	local flat = Vector3.new(p.X, 0, p.Z)
	return p.X > GATE_X and (flat - ISLAND_CENTRE).Magnitude < ISLAND_RADIUS and p.Y > -20
end

RunService.Heartbeat:Connect(function(dt)
	local target = if insideGate() then MUSIC_VOLUME else 0
	local step = MUSIC_VOLUME / MUSIC_FADE * dt
	local volume = music.Volume
	if volume < target then
		volume = math.min(target, volume + step)
	elseif volume > target then
		volume = math.max(target, volume - step)
	end
	music.Volume = volume
	if volume > 0 and not music.IsPlaying then
		music:Play() -- carries on where it was paused
	elseif volume == 0 and music.IsPlaying then
		music:Stop() -- pauses; Play picks up from TimePosition
	end
end)

-- Toy trains: a clacking loop on the engine and a whistle now and then -------

type TrainSound = { engine: BasePart, clack: AudioPlayer, whistle: AudioPlayer, nextWhistle: number }
local trainSounds: { [Model]: TrainSound } = {}

local function addTrainSound(model: Instance)
	if not model:IsA("Model") or trainSounds[model] then
		return
	end
	local engine = model:FindFirstChild("Engine")
	if not engine or not engine:IsA("BasePart") then
		return
	end
	trainSounds[model] = {
		engine = engine,
		clack = makeSound(engine, SOUNDS.trainClack, 0.35, 45, true),
		whistle = makeSound(engine, SOUNDS.whistles[1], 0.5, 90, false),
		nextWhistle = os.clock() + random:NextNumber(3, 8),
	}
end

watch("ToyTrain", addTrainSound, trainSounds)

-- Places with sounds of their own, found once the village has streamed in ----

type Ambient = {
	parts: { BasePart },
	audio: { AudioPlayer },
	assets: { string },
	every: NumberRange,
	speed: NumberRange,
	nextAt: number,
	centre: Vector3,
}
local ambients: { Ambient } = {}
local loops: { { audio: AudioPlayer, centre: Vector3 } } = {}

-- one-shots from a random one of `positions` every `every` seconds
local function addAmbient(name: string, positions: { Vector3 }, assets: { string }, volume: number, hearing: number, every: NumberRange, speed: NumberRange?)
	if #positions == 0 then
		return
	end
	local ambient: Ambient = {
		parts = {},
		audio = {},
		assets = assets,
		every = every,
		speed = speed or NumberRange.new(1),
		nextAt = os.clock() + random:NextNumber(every.Min, every.Max),
		centre = Vector3.zero,
	}
	local sum = Vector3.zero
	for i, position in positions do
		local part = speaker(name .. i, position)
		table.insert(ambient.parts, part)
		table.insert(ambient.audio, makeSound(part, assets[1], volume, hearing, false))
		sum += position
	end
	ambient.centre = sum / #positions
	table.insert(ambients, ambient)
end

local function addLoop(name: string, position: Vector3, asset: string, volume: number, hearing: number)
	local part = speaker(name, position)
	table.insert(loops, { audio = makeSound(part, asset, volume, hearing, true), centre = position })
end

local function modelPositions(folder: Instance?, filter: ((Instance) -> boolean)?): { Vector3 }
	local positions = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and (not filter or filter(child)) then
				table.insert(positions, child:GetPivot().Position)
			end
		end
	end
	return positions
end

task.spawn(function()
	local village = workspace:WaitForChild("Cassmoor"):WaitForChild("Greybox"):WaitForChild("North_Pole")

	local workshop = village:WaitForChild("Elf_Workshop"):WaitForChild("Interior")
	local belt = workshop:WaitForChild("Conveyor_Belt")
	local beltCentre = belt:GetAttribute("Centre")
	if typeof(beltCentre) == "Vector3" then
		addLoop("Conveyor", beltCentre, SOUNDS.conveyor, 0.3, 55)
	end
	local machines = {}
	for _, name in { "Toy_O_Matic", "Wrap_O_Matic" } do
		local machine = belt:WaitForChild(name)
		if machine:IsA("Model") then
			table.insert(machines, machine:GetPivot().Position)
		end
	end
	addAmbient("Machine_Clank", machines, { SOUNDS.clank }, 0.25, 60, NumberRange.new(3, 6), NumberRange.new(1.1, 1.4))
	addAmbient("Machine_Ding", machines, { SOUNDS.ding }, 0.4, 60, NumberRange.new(4, 9), NumberRange.new(0.95, 1.2))

	local benches = modelPositions(workshop:WaitForChild("Workbenches"))
	for i, position in benches do
		benches[i] = position - Vector3.new(0, 6, 0) -- down at the bench tops
	end
	addAmbient("Workbench_Hammer", benches, { SOUNDS.hammer }, 0.3, 60, NumberRange.new(5, 10), NumberRange.new(1, 1.25))

	local barn = village:WaitForChild("Reindeer_Barn")
	local reindeer = modelPositions(barn:WaitForChild("Reindeer"))
	addAmbient("Reindeer_Snort", reindeer, SOUNDS.snorts, 0.45, 45, NumberRange.new(3, 8), NumberRange.new(1.3, 1.6))
	addAmbient("Reindeer_Bells", reindeer, { SOUNDS.sleighBells }, 0.2, 45, NumberRange.new(9, 18), NumberRange.new(1, 1.15))

	-- Santa's sleigh is away until he flies home in it at the end
	while not workspace:GetAttribute("SantaHome") do
		workspace:GetAttributeChangedSignal("SantaHome"):Wait()
	end
	local sleigh = village:WaitForChild("Santas_Sleigh", math.huge)
	if sleigh and sleigh:IsA("Model") then
		addAmbient("Sleigh_Bells", { sleigh:GetPivot().Position }, { SOUNDS.sleighBells }, 0.45, 70, NumberRange.new(8, 16))
	end
end)

-- Play the sounds whose place the camera is near ------------------------------

task.spawn(function()
	while true do
		task.wait(0.25)
		local now = os.clock()

		for model, sound in trainSounds do
			if not model.Parent then
				trainSounds[model] = nil
				continue
			end
			local near = cameraNear(sound.engine.Position)
			if near and not sound.clack.IsPlaying then
				sound.clack:Play()
			elseif not near and sound.clack.IsPlaying then
				sound.clack:Stop()
			end
			if near and now >= sound.nextWhistle then
				sound.whistle.Asset = SOUNDS.whistles[random:NextInteger(1, #SOUNDS.whistles)]
				playFromStart(sound.whistle)
				sound.nextWhistle = now + random:NextNumber(10, 20)
			end
		end

		for _, loop in loops do
			local near = cameraNear(loop.centre)
			if near and not loop.audio.IsPlaying then
				loop.audio:Play()
			elseif not near and loop.audio.IsPlaying then
				loop.audio:Stop()
			end
		end

		for _, ambient in ambients do
			if now >= ambient.nextAt then
				ambient.nextAt = now + random:NextNumber(ambient.every.Min, ambient.every.Max)
				if cameraNear(ambient.centre) then
					local audio = ambient.audio[random:NextInteger(1, #ambient.audio)]
					audio.Asset = ambient.assets[random:NextInteger(1, #ambient.assets)]
					audio.PlaybackSpeed = random:NextNumber(ambient.speed.Min, ambient.speed.Max)
					playFromStart(audio)
				end
			end
		end
	end
end)
