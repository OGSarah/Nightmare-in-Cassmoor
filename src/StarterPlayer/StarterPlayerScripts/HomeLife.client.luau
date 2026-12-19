-- HomeLife: little things that move and make noise around the Main House and
-- the farmhouse, on each client.
--   * Fire crackle: parts tagged "FireCrackle" (the flames of the backyard fire
--     pit and the campfire in the pine forest) crackle when you're near them,
--     unless the fire has been put out (its model's Lit attribute is false).
--   * Singing fish: the singing bass on the wall of Declan's room (a Model tagged
--     "SingingFish"). When the server writes SongStart (SingingFish.luau), the
--     song plays from the fish and it flaps its tail, turns its head out from the
--     plaque and moves its mouth along, the same for everyone. The parts named
--     "Fish_*" turn with the head, "Jaw" opens and shuts and "Tail" flaps, around
--     the HeadHinge, JawHinge and TailHinge attachments in the plaque.
--   * Pet snake: Logan's corn snake Elmer (a Model tagged "PetSnake") sways gently in
--     its tank and flicks its tongue every few seconds. Its body is "Seg_N" and
--     "Joint_N" parts (1 behind the head), plus "Head", "Head_Eye", "Tongue" and
--     "Tongue_Fork".
--   * Rocking chairs: Models tagged "RockingChair" (the farmhouse rockers) rock
--     back and forth on their "Rocker" runners while someone sits in the chair's
--     Seat, creaking at each end of the swing, and settle when they get up. The
--     swing follows the server clock, so everyone sees it rock in step.
--   * Playable music: Models tagged "PlayableMusic" (the farmhouse pump organ)
--     play their Song attribute when the server writes SongStart (SingingFish
--     .luau), from the right point if you arrive mid-song. While it plays, the
--     "White_Key" and "Black_Key" parts dip as if someone is playing and the
--     "Pedal" parts pump.
-- Uses the Audio API (AudioPlayer -> Wire -> AudioEmitter).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FIRE_TAG = "FireCrackle"
local FIRE_SOUND = "rbxassetid://84505057446001" -- "Knisterndes Lagerfeuer" (crackling campfire)
local FIRE_HEARING = 45

local FISH_TAG = "SingingFish"
local FISH_SONG = "rbxassetid://9043476036" -- "Amusing Fellow", happy whistling with banjo and tuba (APM Music)
local FISH_HEARING = 45
local FISH_ACTIVE = 70 -- the fish only moves when the camera is this close
local HEAD_TURN = math.rad(32)
local JAW_OPEN = math.rad(28)
local TAIL_FLAP = math.rad(35)

local SNAKE_TAG = "PetSnake"
local SNAKE_ACTIVE = 40
local SNAKE_SWAY = 0.07 -- studs the front of the body sways from side to side
local SNAKE_SPEED = 1.3

local ROCKER_TAG = "RockingChair"
local ROCK_ANGLE = math.rad(7)
local ROCK_PERIOD = 1.9 -- seconds for a full swing back and forth
local ROCK_RADIUS = 2.5 -- how curved the runners are (they roll, not pivot)
local ROCK_EASE = 1.2 -- seconds to start or stop rocking
local ROCK_ACTIVE = 90
local ROCK_HEARING = 35
local CREAKS = { -- "Rocking Chair, Squeaky Creaks" (Pro Sound Effects)
	"rbxassetid://9118636327",
	"rbxassetid://9118638981",
	"rbxassetid://9118638471",
	"rbxassetid://9118636872",
	"rbxassetid://9118638980",
	"rbxassetid://9118638179",
	"rbxassetid://9118638992",
	"rbxassetid://9118639502",
}

local MUSIC_TAG = "PlayableMusic"
local MUSIC_HEARING = 50
local MUSIC_ACTIVE = 60
local KEY_DIP = 0.05 -- studs a key goes down
local PEDAL_TILT = math.rad(9)

local CHECK_EVERY = 0.5

-- A looping or one-shot sound played from a part, fading out by `hearing` studs.
local function makeSound(parent: BasePart, asset: string, volume: number, hearing: number, looping: boolean)
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [8] = 0.8, [hearing / 2] = 0.35, [hearing] = 0 })
	emitter.Parent = parent
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Looping = looping
	player.Volume = volume
	player.Parent = parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = player
	return player, emitter
end

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return camera and camera.Focus.Position or Vector3.zero
end

local function smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Turning about `hinge`: the axis that swings `from` toward `toward`.
local function hingeAxis(from: Vector3, toward: Vector3): Vector3
	local axis = from:Cross(toward)
	if axis.Magnitude < 1e-4 then
		return Vector3.yAxis
	end
	return axis.Unit
end

local function turnAbout(hinge: Vector3, axis: Vector3, angle: number): CFrame
	return CFrame.new(hinge) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-hinge)
end

---------------------------------------------------------------------------------
-- Fire crackle

type Fire = { part: BasePart, player: AudioPlayer, playing: boolean }

-- A fire is out when its model (tagged "Campfire") has Lit = false.
local function isLit(part: BasePart): boolean
	local model = part:FindFirstAncestorWhichIsA("Model")
	return not (model and model:GetAttribute("Lit") == false)
end
local fires: { [BasePart]: Fire } = {}

local function addFire(part: Instance)
	if not part:IsA("BasePart") or fires[part] then
		return
	end
	local player = makeSound(part, FIRE_SOUND, 0.9, FIRE_HEARING, true)
	fires[part] = { part = part, player = player, playing = false }
end

local function removeFire(part: Instance)
	local fire = fires[part :: BasePart]
	if fire then
		fire.player:Stop()
		fires[part :: BasePart] = nil
	end
end

---------------------------------------------------------------------------------
-- Singing fish

type FishPart = { part: BasePart, rest: CFrame, group: string }
type Fish = {
	model: Model,
	parts: { FishPart },
	headHinge: Vector3,
	headAxis: Vector3,
	jawHinge: Vector3,
	jawAxis: Vector3,
	tailHinge: Vector3,
	tailAxis: Vector3,
	song: AudioPlayer,
	playingFrom: number?, -- the SongStart the song is playing for
	posed: boolean, -- false once it's back at rest
	phase: number,
}
local fishes: { [Model]: Fish } = {}

local function songState(fish: Fish): (number, number)
	local start = fish.model:GetAttribute("SongStart") or 0
	local length = fish.model:GetAttribute("SongLength") or 12.3
	return workspace:GetServerTimeNow() - start, length
end

local function startSong(fish: Fish)
	local elapsed, length = songState(fish)
	local start = fish.model:GetAttribute("SongStart") or 0
	if elapsed >= 0 and elapsed < length and fish.playingFrom ~= start then
		fish.playingFrom = start
		fish.song:Stop()
		fish.song.TimePosition = math.max(elapsed, 0)
		fish.song:Play()
	end
end

local function addFish(model: Instance)
	if not model:IsA("Model") or fishes[model] then
		return
	end
	local plaque = model:FindFirstChild("Plaque")
	local body = model:FindFirstChild("Fish_Body")
	local head = model:FindFirstChild("Fish_Head")
	local jaw = model:FindFirstChild("Jaw")
	local tail = model:FindFirstChild("Tail")
	if not (plaque and body and head and jaw and tail) then
		return
	end
	local headHinge = plaque:FindFirstChild("HeadHinge")
	local jawHinge = plaque:FindFirstChild("JawHinge")
	local tailHinge = plaque:FindFirstChild("TailHinge")
	if not (headHinge and jawHinge and tailHinge) then
		return
	end

	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local group = if part.Name == "Jaw" then "Jaw" elseif part.Name == "Tail" then "Tail" elseif part.Name:sub(1, 5) == "Fish_" then "Head" else nil
			if group then
				table.insert(parts, { part = part, rest = part.CFrame, group = group })
			end
		end
	end

	local out = (plaque :: BasePart).CFrame.LookVector -- the plaque's front faces the room
	local h, j, t = headHinge.WorldPosition, jawHinge.WorldPosition, tailHinge.WorldPosition
	local fish: Fish = {
		model = model,
		parts = parts,
		headHinge = h,
		headAxis = hingeAxis((head :: BasePart).Position - h, out),
		jawHinge = j,
		jawAxis = hingeAxis((jaw :: BasePart).Position - j, Vector3.new(0, -1, 0)),
		tailHinge = t,
		tailAxis = hingeAxis((tail :: BasePart).Position - t, out),
		song = (makeSound(body :: BasePart, FISH_SONG, 1, FISH_HEARING, false)),
		playingFrom = nil,
		posed = false,
		phase = 0,
	}
	fishes[model] = fish
	model:GetAttributeChangedSignal("SongStart"):Connect(function()
		startSong(fish)
	end)
	startSong(fish)
end

local function removeFish(model: Instance)
	local fish = fishes[model :: Model]
	if fish then
		fish.song:Stop()
		fishes[model :: Model] = nil
	end
end

-- Where the fish is at `t` seconds into a song `length` long: the tail flaps,
-- the head turns out and it sings, a tail flap between verses, and back again.
local function fishPose(t: number, length: number): (number, number, number)
	local half = length / 2
	local headOut = smoothstep(0.7, 1.1, t) * (1 - smoothstep(half - 0.4, half, t))
		+ smoothstep(half + 0.7, half + 1.1, t) * (1 - smoothstep(length - 0.7, length - 0.3, t))
	local flapping = (t < 0.8) or (t > half and t < half + 0.8) or (t > length - 0.5)
	local tail = if flapping then math.sin(t * math.pi * 2 * 3.5) else 0
	-- the mouth opens and shuts a little out of step, like it's singing words
	local mouth = 0
	if headOut > 0.5 then
		local beat = math.sin(t * math.pi * 2 * 2.6) * 0.6 + math.sin(t * math.pi * 2 * 4.1) * 0.4
		mouth = math.clamp(beat, 0, 1)
	end
	return headOut, mouth, tail
end

local function updateFish(fish: Fish, focus: Vector3)
	local elapsed, length = songState(fish)
	local singing = elapsed >= 0 and elapsed < length
	if not singing then
		fish.playingFrom = nil
		if not fish.posed then
			return
		end
	end
	if (fish.parts[1].rest.Position - focus).Magnitude > FISH_ACTIVE and not fish.posed then
		return
	end
	local headOut, mouth, tail = 0, 0, 0
	if singing then
		headOut, mouth, tail = fishPose(elapsed, length)
	end
	local headTurn = turnAbout(fish.headHinge, fish.headAxis, headOut * HEAD_TURN)
	local jawTurn = turnAbout(fish.jawHinge, fish.jawAxis, mouth * JAW_OPEN)
	local tailTurn = turnAbout(fish.tailHinge, fish.tailAxis, tail * TAIL_FLAP)
	local parts, cframes = {}, {}
	for _, piece in fish.parts do
		local cf = piece.rest
		if piece.group == "Jaw" then
			cf = jawTurn * cf
		elseif piece.group == "Tail" then
			cf = tailTurn * cf
		end
		table.insert(parts, piece.part)
		table.insert(cframes, headTurn * cf)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	fish.posed = singing
end

---------------------------------------------------------------------------------
-- Pet snake

type SnakePart = { part: BasePart, rest: CFrame, index: number, tongue: boolean }
type Snake = {
	model: Model,
	parts: { SnakePart },
	side: Vector3, -- sideways across the snake's body
	forward: Vector3, -- the way the head points
	nextFlick: number,
	flickStart: number,
}
local snakes: { [Model]: Snake } = {}
local random = Random.new()

local function addSnake(model: Instance)
	if not model:IsA("Model") or snakes[model] then
		return
	end
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local number = tonumber(part.Name:match("^%a+_(%d+)$"))
			local isTongue = part.Name == "Tongue" or part.Name == "Tongue_Fork"
			local index = number or 0
			table.insert(parts, { part = part, rest = part.CFrame, index = index, tongue = isTongue })
		end
	end
	local forward = head.CFrame.LookVector
	forward = Vector3.new(forward.X, 0, forward.Z).Unit
	snakes[model] = {
		model = model,
		parts = parts,
		side = forward:Cross(Vector3.yAxis).Unit,
		forward = forward,
		nextFlick = os.clock() + random:NextNumber(1, 3),
		flickStart = -10,
	}
end

local function removeSnake(model: Instance)
	snakes[model :: Model] = nil
end

local function updateSnake(snake: Snake, focus: Vector3, now: number)
	if (snake.parts[1].rest.Position - focus).Magnitude > SNAKE_ACTIVE then
		return
	end
	if now > snake.nextFlick then
		snake.flickStart = now
		snake.nextFlick = now + random:NextNumber(2, 5)
	end
	-- three quick flicks in about 0.6 seconds, otherwise tucked in the mouth
	local sinceFlick = now - snake.flickStart
	local tongueOut = -0.3
	if sinceFlick < 0.6 then
		tongueOut = -0.3 + 0.32 * math.abs(math.sin(sinceFlick / 0.6 * math.pi * 3))
	end
	local parts, cframes = {}, {}
	for _, piece in snake.parts do
		local weight = math.max(0, 1 - piece.index / 16)
		local sway = math.sin(now * SNAKE_SPEED - piece.index * 0.45) * SNAKE_SWAY * weight
		local lift = if piece.index == 0 then 0.04 * math.max(0, math.sin(now * 0.7)) else 0
		local offset = snake.side * sway + Vector3.new(0, lift, 0)
		if piece.tongue then
			offset += snake.forward * tongueOut
		end
		table.insert(parts, piece.part)
		table.insert(cframes, piece.rest + offset)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------------
-- Rocking chairs

type RockerPart = { part: BasePart, rest: CFrame }
type Rocker = {
	model: Model,
	parts: { RockerPart },
	seat: Seat,
	center: Vector3, -- middle of the runners' curve, ROCK_RADIUS above the floor
	right: Vector3,
	forward: Vector3,
	amount: number, -- 0 still .. 1 rocking fully
	swing: number, -- which way it was last swinging (1 or -1)
	creaks: { AudioPlayer },
}
local rockers: { [Model]: Rocker } = {}

local function addRocker(model: Instance)
	if not model:IsA("Model") or rockers[model] then
		return
	end
	local seat = model:FindFirstChildWhichIsA("Seat", true)
	if not seat then
		return
	end
	local parts = {}
	local runnerSum, runners, lowest = Vector3.zero, 0, math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, { part = part, rest = part.CFrame })
			lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2)
			if part.Name == "Rocker" then
				runnerSum += part.Position
				runners += 1
			end
		end
	end
	local middle = if runners > 0 then runnerSum / runners else seat.Position
	local contact = Vector3.new(middle.X, lowest, middle.Z)
	local look = seat.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z).Unit

	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [6] = 0.8, [ROCK_HEARING / 2] = 0.3, [ROCK_HEARING] = 0 })
	emitter.Parent = seat
	local creaks = {}
	for _, asset in CREAKS do
		local player = Instance.new("AudioPlayer")
		player.Asset = asset
		player.Volume = 0.8
		player.Parent = seat
		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = emitter
		wire.Parent = player
		table.insert(creaks, player)
	end

	rockers[model] = {
		model = model,
		parts = parts,
		seat = seat,
		center = contact + Vector3.new(0, ROCK_RADIUS, 0),
		right = forward:Cross(Vector3.yAxis).Unit,
		forward = forward,
		amount = 0,
		swing = 1,
		creaks = creaks,
	}
end

local function removeRocker(model: Instance)
	rockers[model :: Model] = nil
end

local function updateRocker(rocker: Rocker, focus: Vector3, dt: number)
	local target = if rocker.seat.Occupant then 1 else 0
	if rocker.amount == target then
		if target == 0 then
			return
		end
	else
		local step = dt / ROCK_EASE
		rocker.amount = math.clamp(rocker.amount + (if target > rocker.amount then step else -step), 0, 1)
	end
	local distance = (rocker.center - focus).Magnitude
	if distance > ROCK_ACTIVE then
		return
	end
	local phase = workspace:GetServerTimeNow() / ROCK_PERIOD * math.pi * 2
	local angle = ROCK_ANGLE * smoothstep(0, 1, rocker.amount) * math.sin(phase)

	-- creak as it turns round at each end of the swing
	local swing = if math.cos(phase) >= 0 then 1 else -1
	if swing ~= rocker.swing then
		rocker.swing = swing
		if rocker.amount > 0.3 and distance < ROCK_HEARING then
			local creak = rocker.creaks[random:NextInteger(1, #rocker.creaks)]
			creak.PlaybackSpeed = random:NextNumber(0.9, 1.1)
			creak:Play()
		end
	end

	-- leaning back (positive angle) rolls the chair backward on its runners
	local roll = CFrame.new(-rocker.forward * ROCK_RADIUS * angle) * turnAbout(rocker.center, rocker.right, angle)
	local parts, cframes = {}, {}
	for _, piece in rocker.parts do
		table.insert(parts, piece.part)
		table.insert(cframes, roll * piece.rest)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------------
-- Playable music (the pump organ)

type MusicPart = { part: BasePart, rest: CFrame, kind: string, seed: number }
type Music = {
	model: Model,
	parts: { MusicPart },
	song: AudioPlayer,
	playingFrom: number?,
	posed: boolean,
}
local musics: { [Model]: Music } = {}

local function musicState(music: Music): (number, number)
	local start = music.model:GetAttribute("SongStart") or 0
	local length = music.model:GetAttribute("SongLength") or 30
	return workspace:GetServerTimeNow() - start, length
end

local function startMusic(music: Music)
	local elapsed, length = musicState(music)
	local start = music.model:GetAttribute("SongStart") or 0
	if elapsed >= 0 and elapsed < length and music.playingFrom ~= start then
		music.playingFrom = start
		music.song:Stop()
		music.song.TimePosition = math.max(elapsed, 0)
		music.song:Play()
	end
end

local function addMusic(model: Instance)
	if not model:IsA("Model") or musics[model] then
		return
	end
	local song = model:GetAttribute("Song")
	local source = model:FindFirstChild("Keys") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if typeof(song) ~= "string" or not (source and source:IsA("BasePart")) then
		return
	end
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Name == "White_Key" or part.Name == "Black_Key" or part.Name == "Pedal") then
			table.insert(parts, { part = part, rest = part.CFrame, kind = part.Name, seed = random:NextNumber(0, 100) })
		end
	end
	local music: Music = {
		model = model,
		parts = parts,
		song = (makeSound(source, song, 0.9, MUSIC_HEARING, false)),
		playingFrom = nil,
		posed = false,
	}
	musics[model] = music
	model:GetAttributeChangedSignal("SongStart"):Connect(function()
		startMusic(music)
	end)
	startMusic(music)
end

local function removeMusic(model: Instance)
	local music = musics[model :: Model]
	if music then
		music.song:Stop()
		musics[model :: Model] = nil
	end
end

-- Keys dip in a busy, uneven pattern (like a tune being played) and the
-- pedals pump in turn while the song is on.
local function updateMusic(music: Music, focus: Vector3)
	local elapsed, length = musicState(music)
	local playing = elapsed >= 0 and elapsed < length
	if not playing then
		if music.posed then
			music.posed = false
			local parts, cframes = {}, {}
			for _, piece in music.parts do
				table.insert(parts, piece.part)
				table.insert(cframes, piece.rest)
			end
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
		return
	end
	if #music.parts == 0 or (music.parts[1].rest.Position - focus).Magnitude > MUSIC_ACTIVE then
		return
	end
	music.posed = true
	local beat = elapsed * 4 -- quavers at about 120 bpm
	local parts, cframes = {}, {}
	for i, piece in music.parts do
		local cf = piece.rest
		if piece.kind == "Pedal" then
			local pump = math.sin(elapsed * 4 + (i % 2) * math.pi) * 0.5 + 0.5
			cf = piece.rest * CFrame.Angles(-PEDAL_TILT * pump, 0, 0)
		else
			local n = math.noise(piece.seed, math.floor(beat) * 0.37)
			if n > (piece.kind == "Black_Key" and 0.3 or 0.12) then
				cf = piece.rest - Vector3.new(0, KEY_DIP, 0)
			end
		end
		table.insert(parts, piece.part)
		table.insert(cframes, cf)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------------

for _, part in CollectionService:GetTagged(FIRE_TAG) do
	addFire(part)
end
CollectionService:GetInstanceAddedSignal(FIRE_TAG):Connect(addFire)
CollectionService:GetInstanceRemovedSignal(FIRE_TAG):Connect(removeFire)

for _, model in CollectionService:GetTagged(FISH_TAG) do
	addFish(model)
end
CollectionService:GetInstanceAddedSignal(FISH_TAG):Connect(addFish)
CollectionService:GetInstanceRemovedSignal(FISH_TAG):Connect(removeFish)

for _, model in CollectionService:GetTagged(SNAKE_TAG) do
	addSnake(model)
end
CollectionService:GetInstanceAddedSignal(SNAKE_TAG):Connect(addSnake)
CollectionService:GetInstanceRemovedSignal(SNAKE_TAG):Connect(removeSnake)

for _, model in CollectionService:GetTagged(ROCKER_TAG) do
	addRocker(model)
end
CollectionService:GetInstanceAddedSignal(ROCKER_TAG):Connect(addRocker)
CollectionService:GetInstanceRemovedSignal(ROCKER_TAG):Connect(removeRocker)

for _, model in CollectionService:GetTagged(MUSIC_TAG) do
	addMusic(model)
end
CollectionService:GetInstanceAddedSignal(MUSIC_TAG):Connect(addMusic)
CollectionService:GetInstanceRemovedSignal(MUSIC_TAG):Connect(removeMusic)

local nextCheck = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local focus = cameraPosition()

	if now >= nextCheck then
		nextCheck = now + CHECK_EVERY
		for _, fire in fires do
			local near = (fire.part.Position - focus).Magnitude < FIRE_HEARING + 10 and isLit(fire.part)
			if near and not fire.playing then
				fire.playing = true
				fire.player:Play()
			elseif not near and fire.playing then
				fire.playing = false
				fire.player:Stop()
			end
		end
	end

	for _, fish in fishes do
		updateFish(fish, focus)
	end
	for _, snake in snakes do
		updateSnake(snake, focus, now)
	end
	for _, rocker in rockers do
		updateRocker(rocker, focus, dt)
	end
	for _, music in musics do
		updateMusic(music, focus)
	end
end)
