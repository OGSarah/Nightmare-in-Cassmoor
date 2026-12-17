-- GhostDeer: draws the six evil ghost deer of the creepy forest (client).
-- The server (GhostDeerHerd) decides where every deer goes, so all players see
-- the same deer. Each deer is a Configuration in ReplicatedStorage.GhostDeerHerd
-- describing its walk (From, To, Speed, MoveStart), whether it is shown (Shown,
-- ShownAt), its Mode and who it stares at (StareAt). This script works out where
-- each deer is right now, and draws it: a see-through, glowing deer with red eyes
-- cloned from ReplicatedStorage.Assets.Ghost_Deer (built in Studio; front is -Z,
-- pivot on the ground, legs "Leg_XX" with "Hoof_XX", HipHeight attribute).
-- It floats a little above the ground, walks straight through tree trunks and
-- turns to stare at whoever it is watching.
-- Sounds come from each deer, with a ghostly echo: a scream whenever it fades
-- away, a moan as it crosses the path, and now and then a snort.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Ghost_Deer") :: Model
local herdFolder = ReplicatedStorage:WaitForChild("GhostDeerHerd")

local DRAW_DISTANCE = 320 -- deer further from the camera than this aren't drawn
local SNORT_RADIUS = 80
local FADE_TIME = herdFolder:GetAttribute("FadeTime") or 1.6

local SCREAM = "rbxassetid://1835354800" -- "Cry Of The Undead Screech" (APM)
local MOAN = "rbxassetid://9116964200" -- "Monk Vocal Sting Deep Guttural Reverberant 9 (SFX)", Pro Sound Effects
local SNORT = "rbxassetid://9113630441" -- "Bull Breaths 18 (SFX)", Pro Sound Effects

local random = Random.new()
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

---------------------------------------------------------------------------
-- Building a deer
---------------------------------------------------------------------------

type Piece = { part: BasePart, offset: CFrame, transparency: number }
type Leg = { pieces: { Piece }, hip: Vector3, phase: number }

type Deer = {
	config: Configuration,
	model: Model,
	pieces: { Piece }, -- everything that isn't a leg
	legs: { Leg },
	mist: ParticleEmitter?,
	light: PointLight?,
	scream: AudioPlayer,
	moan: AudioPlayer,
	snort: AudioPlayer,
	yaw: number,
	groundY: number,
	groundAt: Vector3,
	walkPhase: number,
	walking: number,
	shownAlpha: number,
	lastPosition: Vector3,
	seed: number,
}

local deers: { [Configuration]: Deer } = {}

local function wire(source: Instance, target: Instance)
	local connection = Instance.new("Wire")
	connection.SourceInstance = source
	connection.TargetInstance = target
	connection.Parent = target
end

local function addSounds(body: BasePart): (AudioPlayer, AudioPlayer, AudioPlayer)
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [50] = 0.6, [170] = 0 })
	emitter.Parent = body
	local echo = Instance.new("AudioReverb")
	echo.DecayTime = 3
	echo.WetLevel = -2
	echo.Parent = body
	wire(echo, emitter)
	local function sound(asset: string, volume: number, speed: number): AudioPlayer
		local audio = Instance.new("AudioPlayer")
		audio.Asset = asset
		audio.Volume = volume
		audio.PlaybackSpeed = speed
		audio.Parent = body
		wire(audio, echo)
		return audio
	end
	return sound(SCREAM, 1.6, 1), sound(MOAN, 0.9, 1.15), sound(SNORT, 1.2, 1.3)
end

local function playFromStart(audio: AudioPlayer)
	audio:Stop()
	audio.TimePosition = 0
	audio:Play()
end

local function buildDeer(config: Configuration): Deer
	local model = template:Clone()
	model.Name = "Ghost_" .. config.Name
	local pivot = model:GetPivot()
	local hipHeight = model:GetAttribute("HipHeight") or 4
	local pieces, legsByName = {}, {}
	local mist, light = nil, nil
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			local piece = { part = part, offset = pivot:ToObjectSpace(part.CFrame), transparency = part.Transparency }
			local legName = part.Name:match("^Leg_(%u+)$") or part.Name:match("^Hoof_(%u+)$")
			if legName then
				legsByName[legName] = legsByName[legName] or { pieces = {}, hip = Vector3.zero, phase = 0 }
				table.insert(legsByName[legName].pieces, piece)
				if part.Name:sub(1, 4) == "Leg_" then
					legsByName[legName].hip = Vector3.new(piece.offset.Position.X, hipHeight, piece.offset.Position.Z)
				end
			else
				table.insert(pieces, piece)
			end
		elseif part:IsA("ParticleEmitter") then
			mist = part
		elseif part:IsA("PointLight") then
			light = part
		end
	end
	local legs = {}
	for name, leg in legsByName do
		leg.phase = if name == "FL" or name == "BR" then 0 else math.pi -- diagonal pairs step together
		table.insert(legs, leg)
	end
	local scream, moan, snort = addSounds(model:FindFirstChild("Body") :: BasePart)
	return {
		config = config,
		model = model,
		pieces = pieces,
		legs = legs,
		mist = mist,
		light = light,
		scream = scream,
		moan = moan,
		snort = snort,
		yaw = random:NextNumber(0, math.pi * 2),
		groundY = 0,
		groundAt = Vector3.new(math.huge, 0, 0),
		walkPhase = 0,
		walking = 0,
		shownAlpha = -1,
		lastPosition = Vector3.zero,
		seed = random:NextNumber(0, 100),
	}
end

---------------------------------------------------------------------------
-- Where a deer is and how visible it is, from the server's description
---------------------------------------------------------------------------

local function walkOf(config: Configuration, now: number): (Vector3, Vector3?)
	local from = config:GetAttribute("From") or Vector3.zero
	local to = config:GetAttribute("To") or from
	local speed = config:GetAttribute("Speed") or 0
	local moveStart = config:GetAttribute("MoveStart") or now
	local route = to - from
	local length = route.Magnitude
	if length < 0.01 or speed <= 0 then
		return from, nil
	end
	local travelled = speed * math.max(now - moveStart, 0)
	local position = from + route.Unit * math.min(travelled, length)
	local moving = travelled > 0 and travelled < length
	return position, if moving then route.Unit else nil
end

local function alphaOf(config: Configuration, now: number): number
	local shownAt = config:GetAttribute("ShownAt") or 0
	local progress = math.clamp((now - shownAt) / FADE_TIME, 0, 1)
	return if config:GetAttribute("Shown") then progress else 1 - progress
end

local function setAlpha(deer: Deer, alpha: number)
	if math.abs(alpha - deer.shownAlpha) < 0.02 and alpha > 0 and alpha < 1 or alpha == deer.shownAlpha then
		return
	end
	deer.shownAlpha = alpha
	for _, piece in deer.pieces do
		piece.part.Transparency = 1 - (1 - piece.transparency) * alpha
	end
	for _, leg in deer.legs do
		for _, piece in leg.pieces do
			piece.part.Transparency = 1 - (1 - piece.transparency) * alpha
		end
	end
	if deer.mist then
		deer.mist.Enabled = alpha > 0.4
	end
	if deer.light then
		deer.light.Brightness = 1.6 * alpha
	end
end

local function turnTowards(deer: Deer, direction: Vector3, dt: number, rate: number)
	if direction.Magnitude < 0.1 then
		return
	end
	local goal = math.atan2(-direction.X, -direction.Z)
	local difference = (goal - deer.yaw + math.pi) % (2 * math.pi) - math.pi
	deer.yaw += difference * math.min(dt * rate, 1)
end

local function draw(deer: Deer, position: Vector3, now: number)
	local hover = 0.6 + 0.25 * math.sin(now * 1.5 + deer.seed)
	local pivot = CFrame.new(position.X, deer.groundY + hover, position.Z) * CFrame.Angles(0, deer.yaw, 0)
	local parts, cframes = {}, {}
	for _, piece in deer.pieces do
		table.insert(parts, piece.part)
		table.insert(cframes, pivot * piece.offset)
	end
	for _, leg in deer.legs do
		local swing = math.sin(deer.walkPhase + leg.phase) * 0.5 * deer.walking
		local hip = CFrame.new(leg.hip)
		local legFrame = pivot * hip * CFrame.Angles(swing, 0, 0) * hip:Inverse()
		for _, piece in leg.pieces do
			table.insert(parts, piece.part)
			table.insert(cframes, legFrame * piece.offset)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function update(deer: Deer, dt: number, now: number, cameraPosition: Vector3)
	local config = deer.config
	local position, direction = walkOf(config, now)
	local alpha = alphaOf(config, now)
	local inRange = ((position - cameraPosition) * Vector3.new(1, 0, 1)).Magnitude < DRAW_DISTANCE
	if (alpha <= 0 and not deer.scream.IsPlaying) or not inRange then
		deer.model.Parent = nil -- (kept, invisible, until its scream has finished)
		deer.lastPosition = position
		return
	end
	if not deer.model.Parent then
		deer.model.Parent = workspace
	end

	local moved = ((position - deer.lastPosition) * Vector3.new(1, 0, 1)).Magnitude
	if moved > 20 then
		moved = 0 -- it reappeared somewhere else
		if direction then
			deer.yaw = math.atan2(-direction.X, -direction.Z)
		end
	end
	deer.lastPosition = position

	local stareAt = config:GetAttribute("StareAt") or 0
	if config:GetAttribute("Mode") == "Stare" and stareAt ~= 0 then
		local watched = Players:GetPlayerByUserId(stareAt)
		local root = watched and watched.Character and watched.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			turnTowards(deer, (root.Position - position) * Vector3.new(1, 0, 1), dt, 2)
		end
	elseif direction then
		turnTowards(deer, direction, dt, 3)
	end
	deer.walking += ((if direction then 1 else 0) - deer.walking) * math.min(dt * 5, 1)
	deer.walkPhase += moved / 1.6 * math.pi

	if (position - deer.groundAt).Magnitude > 2 then
		deer.groundAt = position
		-- the Hollow climbs from y 40 at the archway to 96 at the lair
		local hit = workspace:Raycast(Vector3.new(position.X, 300, position.Z), Vector3.new(0, -320, 0), groundParams)
		if hit then
			deer.groundY = hit.Position.Y
		end
	end

	setAlpha(deer, alpha)
	draw(deer, position, now)
end

---------------------------------------------------------------------------
-- The herd
---------------------------------------------------------------------------

local function addDeer(config: Instance)
	if not config:IsA("Configuration") or deers[config] then
		return
	end
	local deer = buildDeer(config)
	deers[config] = deer
	deer.lastPosition = walkOf(config, workspace:GetServerTimeNow())

	config:GetAttributeChangedSignal("Shown"):Connect(function()
		-- it screams as it fades away (if you could see it)
		if not config:GetAttribute("Shown") and deer.model.Parent and deer.shownAlpha > 0.3 then
			playFromStart(deer.scream)
		end
	end)
	config:GetAttributeChangedSignal("Mode"):Connect(function()
		if config:GetAttribute("Mode") == "Cross" then
			task.delay(FADE_TIME + 0.4, function()
				if config:GetAttribute("Mode") == "Cross" and deer.model.Parent then
					playFromStart(deer.moan)
				end
			end)
		end
	end)
end

for _, config in herdFolder:GetChildren() do
	addDeer(config)
end
herdFolder.ChildAdded:Connect(addDeer)

local nextSnort = os.clock() + random:NextNumber(12, 25)

RunService.Heartbeat:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	local cameraPosition = workspace.CurrentCamera.CFrame.Position
	for _, deer in deers do
		update(deer, dt, now, cameraPosition)
	end

	if os.clock() >= nextSnort then
		nextSnort = os.clock() + random:NextNumber(12, 25)
		for _, deer in deers do
			if deer.model.Parent and deer.shownAlpha > 0.8 and (deer.lastPosition - cameraPosition).Magnitude < SNORT_RADIUS then
				playFromStart(deer.snort)
				break
			end
		end
	end
end)
