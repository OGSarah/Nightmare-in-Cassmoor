-- GhostDeer: evil ghost deer wander through the creepy forest (client).
-- When you're in the creepy part of the Lair Forest, up to MAX_DEER see-through,
-- glowing deer with red eyes drift between the trees around you (they walk
-- straight through trunks). They wander and stop to stand still, and every so
-- often one fades in beside the dirt path ahead of you and crosses over it with
-- a ghostly moan. Get close and a deer stops and stares at you; get too close
-- and it fades away.
-- The deer are only ambience, so each player has their own: they're cloned
-- locally from ReplicatedStorage.Assets.Ghost_Deer (built in Studio; front is
-- -Z, pivot on the ground, legs "Leg_XX" with "Hoof_XX", HipHeight attribute).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Ghost_Deer") :: Model

local MAX_DEER = 6
local ZONE_MIN_Z = 2000 -- the creepy-only forest (from about here) up to the mountain
local ZONE_MAX_Z = 2750
local ZONE_HALF_WIDTH = 230
local SPAWN_DISTANCE = { 60, 170 }
local DESPAWN_DISTANCE = 240
local WALK_SPEED = 4.5
local CROSS_SPEED = 7
local CROSS_INTERVAL = { 16, 32 } -- seconds between deer crossing the path ahead of you
local STARE_RADIUS = 28
local VANISH_RADIUS = 13
local FADE_SPEED = 0.6 -- of full visibility per second
local PATH_CLEARANCE = 10 -- deer don't stop on the path

local MOAN = "rbxassetid://9116964200" -- "Monk Vocal Sting Deep Guttural Reverberant 9 (SFX)", Pro Sound Effects
local SNORT = "rbxassetid://9113630441" -- "Bull Breaths 18 (SFX)", Pro Sound Effects

local random = Random.new()

local function smoothstep(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- x of the middle of the winding dirt path at a given z (matches the path built in Studio)
local function pathX(z: number): number
	local wiggle = 14 * math.sin((z - 1560) / 30) * smoothstep(1556, 1575, z) * (1 - smoothstep(1700, 1760, z))
	local amplitude = 125 * smoothstep(1690, 1800, z) * (1 - smoothstep(2650, 2760, z))
	local x = wiggle + amplitude * (math.sin((z - 1700) / 80) + 0.25 * math.sin((z - 1700) / 31 + 0.7))
	return math.clamp(x, -160, 160)
end

local function inZone(position: Vector3, margin: number): boolean
	return position.Z > ZONE_MIN_Z - margin
		and position.Z < ZONE_MAX_Z + margin
		and math.abs(position.X) < ZONE_HALF_WIDTH + margin
end

local function clampToZone(position: Vector3): Vector3
	return Vector3.new(
		math.clamp(position.X, -ZONE_HALF_WIDTH, ZONE_HALF_WIDTH),
		0,
		math.clamp(position.Z, ZONE_MIN_Z, ZONE_MAX_Z)
	)
end

local function offPath(position: Vector3): Vector3
	local fromPath = position.X - pathX(position.Z)
	if math.abs(fromPath) < PATH_CLEARANCE then
		local side = if fromPath < 0 then -1 else 1
		return Vector3.new(pathX(position.Z) + side * PATH_CLEARANCE, 0, position.Z)
	end
	return position
end

---------------------------------------------------------------------------
-- Sounds: a ghostly echo on everything the deer make
---------------------------------------------------------------------------

local voice = Instance.new("Part")
voice.Name = "GhostDeerVoice"
voice.Anchored = true
voice.CanCollide = false
voice.CanQuery = false
voice.CanTouch = false
voice.Transparency = 1
voice.Size = Vector3.new(1, 1, 1)
voice.Parent = workspace

local emitter = Instance.new("AudioEmitter")
emitter:SetDistanceAttenuation({ [0] = 1, [40] = 0.6, [140] = 0 })
emitter.Parent = voice

local echo = Instance.new("AudioReverb")
echo.DecayTime = 3
echo.WetLevel = -2
echo.Parent = voice

local function wire(source: Instance, target: Instance)
	local connection = Instance.new("Wire")
	connection.SourceInstance = source
	connection.TargetInstance = target
	connection.Parent = target
end
wire(echo, emitter)

local function makeSound(asset: string, volume: number, speed: number): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Asset = asset
	audio.Volume = volume
	audio.PlaybackSpeed = speed
	audio.Parent = voice
	wire(audio, echo)
	return audio
end

local moan = makeSound(MOAN, 0.9, 1.15)
local snort = makeSound(SNORT, 1.2, 1.3)
local voiceDeer: Model? = nil

local function playFrom(audio: AudioPlayer, model: Model)
	voiceDeer = model
	voice.Position = model:GetPivot().Position + Vector3.new(0, 6, 0)
	audio:Stop()
	audio.TimePosition = 0
	audio:Play()
end

---------------------------------------------------------------------------
-- Deer
---------------------------------------------------------------------------

type Piece = { part: BasePart, offset: CFrame, transparency: number }
type Leg = { pieces: { Piece }, hip: Vector3, phase: number }

type Deer = {
	model: Model,
	pieces: { Piece }, -- everything that isn't a leg
	legs: { Leg },
	parts: { BasePart },
	mist: ParticleEmitter?,
	light: PointLight?,
	position: Vector3, -- on the ground
	groundY: number,
	nextGroundCheck: number,
	yaw: number,
	target: Vector3,
	mode: string, -- Wander, Pause, Cross, Stare, Vanish
	pauseUntil: number,
	alpha: number,
	alphaTarget: number,
	shownAlpha: number,
	walkPhase: number,
	walking: number,
	seed: number,
}

local deers: { Deer } = {}
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

local function newDeer(): Deer
	local model = template:Clone()
	local pivot = model:GetPivot()
	local hipHeight = model:GetAttribute("HipHeight") or 4
	local pieces, legsByName, parts = {}, {}, {}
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
			table.insert(parts, part)
		elseif part:IsA("ParticleEmitter") then
			mist = part
		elseif part:IsA("PointLight") then
			light = part
		end
	end
	local legs = {}
	for name, leg in legsByName do
		-- diagonal pairs step together
		leg.phase = if name == "FL" or name == "BR" then 0 else math.pi
		table.insert(legs, leg)
	end
	return {
		model = model,
		pieces = pieces,
		legs = legs,
		parts = parts,
		mist = mist,
		light = light,
		position = Vector3.zero,
		groundY = 0,
		nextGroundCheck = 0,
		yaw = 0,
		target = Vector3.zero,
		mode = "Pause",
		pauseUntil = 0,
		alpha = 0,
		alphaTarget = 0,
		shownAlpha = -1,
		walkPhase = 0,
		walking = 0,
		seed = random:NextNumber(0, 100),
	}
end

local function setAlpha(deer: Deer)
	if deer.alpha == deer.shownAlpha or (math.abs(deer.alpha - deer.shownAlpha) < 0.02 and deer.alpha > 0 and deer.alpha < 1) then
		return
	end
	deer.shownAlpha = deer.alpha
	for _, part in deer.parts do
		local base = (part:GetAttribute("BaseTransparency") :: number?) or part.Transparency
		if part:GetAttribute("BaseTransparency") == nil then
			part:SetAttribute("BaseTransparency", base)
		end
		part.Transparency = 1 - (1 - base) * deer.alpha
	end
	if deer.mist then
		deer.mist.Enabled = deer.alpha > 0.4
	end
	if deer.light then
		deer.light.Brightness = 1.6 * deer.alpha
	end
end

local function faceTowards(deer: Deer, point: Vector3, dt: number, rate: number)
	local direction = (point - deer.position) * Vector3.new(1, 0, 1)
	if direction.Magnitude < 0.1 then
		return
	end
	local goal = math.atan2(-direction.X, -direction.Z)
	local difference = (goal - deer.yaw + math.pi) % (2 * math.pi) - math.pi
	deer.yaw += difference * math.min(dt * rate, 1)
end

local function pickWanderTarget(deer: Deer)
	local here = deer.position
	local target
	if random:NextNumber() < 0.3 then
		-- wander over to the other side of the path
		local side = if here.X < pathX(here.Z) then 1 else -1
		local z = here.Z + random:NextNumber(-20, 20)
		target = Vector3.new(pathX(z) + side * random:NextNumber(20, 50), 0, z)
	else
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(25, 70)
		target = here + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	end
	deer.target = offPath(clampToZone(target))
	deer.mode = "Wander"
end

local function placeAt(deer: Deer, position: Vector3)
	deer.position = position
	deer.nextGroundCheck = 0
	deer.alpha = 0
	deer.walking = 0
end

local function spawnNear(deer: Deer, center: Vector3)
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = random:NextNumber(SPAWN_DISTANCE[1], SPAWN_DISTANCE[2])
	placeAt(deer, offPath(clampToZone(center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance))))
	deer.yaw = random:NextNumber(0, math.pi * 2)
	deer.alphaTarget = 1
	deer.model.Parent = workspace
	pickWanderTarget(deer)
end

-- One deer fades in beside the path ahead of you and walks across it.
local function crossAhead(deer: Deer, playerPosition: Vector3, lookZ: number)
	local z = math.clamp(playerPosition.Z + lookZ * random:NextNumber(35, 70), ZONE_MIN_Z, ZONE_MAX_Z)
	local side = if random:NextNumber() < 0.5 then -1 else 1
	local start = Vector3.new(pathX(z) - side * random:NextNumber(30, 45), 0, z + random:NextNumber(-6, 6))
	placeAt(deer, clampToZone(start))
	deer.target = clampToZone(Vector3.new(pathX(z) + side * random:NextNumber(30, 45), 0, z + random:NextNumber(-6, 6)))
	deer.yaw = math.atan2(-(deer.target.X - start.X), -(deer.target.Z - start.Z))
	deer.alphaTarget = 1
	deer.mode = "Cross"
	deer.model.Parent = workspace
	task.delay(1.2, function()
		if deer.mode == "Cross" then
			playFrom(moan, deer.model)
		end
	end)
end

local function draw(deer: Deer, now: number)
	local hover = 0.6 + 0.25 * math.sin(now * 1.5 + deer.seed)
	local pivot = CFrame.new(deer.position.X, deer.groundY + hover, deer.position.Z) * CFrame.Angles(0, deer.yaw, 0)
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

local function update(deer: Deer, dt: number, now: number, playerPosition: Vector3?, playerInZone: boolean)
	-- fade
	if not playerInZone then
		deer.alphaTarget = 0
	end
	deer.alpha = math.clamp(deer.alpha + math.sign(deer.alphaTarget - deer.alpha) * FADE_SPEED * dt, 0, 1)
	if math.abs(deer.alpha - deer.alphaTarget) < FADE_SPEED * dt then
		deer.alpha = deer.alphaTarget
	end
	setAlpha(deer)
	if deer.alpha <= 0 and deer.alphaTarget <= 0 then
		deer.model.Parent = nil
		return
	end

	local distanceToPlayer = if playerPosition
		then ((playerPosition - deer.position) * Vector3.new(1, 0, 1)).Magnitude
		else math.huge
	if distanceToPlayer > DESPAWN_DISTANCE then
		deer.alphaTarget = 0
	elseif distanceToPlayer < VANISH_RADIUS and deer.mode ~= "Vanish" then
		deer.mode = "Vanish"
		deer.alphaTarget = 0
		playFrom(snort, deer.model)
	elseif distanceToPlayer < STARE_RADIUS and deer.mode ~= "Cross" and deer.mode ~= "Vanish" then
		deer.mode = "Stare"
	elseif deer.mode == "Stare" and distanceToPlayer > STARE_RADIUS + 8 then
		pickWanderTarget(deer)
	end

	local moved = 0
	if deer.mode == "Wander" or deer.mode == "Cross" then
		local toTarget = (deer.target - deer.position) * Vector3.new(1, 0, 1)
		if toTarget.Magnitude < 1 then
			if deer.mode == "Cross" then
				deer.alphaTarget = 0 -- crossed over: fade back into the trees
				deer.mode = "Vanish"
			else
				deer.mode = "Pause"
				deer.pauseUntil = now + random:NextNumber(2, 6)
			end
		else
			local speed = if deer.mode == "Cross" then CROSS_SPEED else WALK_SPEED
			local stepLength = math.min(speed * dt, toTarget.Magnitude)
			deer.position += toTarget.Unit * stepLength
			moved = stepLength
			faceTowards(deer, deer.target, dt, 3)
		end
	elseif deer.mode == "Pause" then
		if now >= deer.pauseUntil then
			pickWanderTarget(deer)
		end
	elseif deer.mode == "Stare" and playerPosition then
		faceTowards(deer, playerPosition, dt, 2)
	end
	deer.walking += ((if moved > 0 then 1 else 0) - deer.walking) * math.min(dt * 5, 1)
	deer.walkPhase += moved / 1.6 * math.pi

	if now >= deer.nextGroundCheck then
		deer.nextGroundCheck = now + 0.3
		local hit = workspace:Raycast(Vector3.new(deer.position.X, 40, deer.position.Z), Vector3.new(0, -52, 0), groundParams)
		deer.groundY = math.max(if hit then hit.Position.Y else 0, 0.2)
	end
	draw(deer, now)
end

for _ = 1, MAX_DEER do
	table.insert(deers, newDeer())
end

local nextCross = os.clock() + random:NextNumber(6, 12)
local nextSnort = os.clock() + random:NextNumber(12, 25)
local nextSpawn = 0

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local playerPosition = root and root.Position
	local playerInZone = playerPosition ~= nil and inZone(playerPosition, 40)

	for _, deer in deers do
		local active = deer.model.Parent ~= nil
		if active then
			update(deer, dt, now, playerPosition, playerInZone)
		elseif playerInZone and playerPosition and now >= nextSpawn then
			nextSpawn = now + random:NextNumber(1, 3)
			spawnNear(deer, playerPosition)
		end
	end

	if voiceDeer and voiceDeer.Parent then
		voice.Position = voiceDeer:GetPivot().Position + Vector3.new(0, 6, 0)
	end

	if not playerInZone or not playerPosition then
		return
	end

	if now >= nextCross then
		nextCross = now + random:NextNumber(CROSS_INTERVAL[1], CROSS_INTERVAL[2])
		-- the deer furthest from you is the one that comes to cross
		local chosen, furthest = nil, -1
		for _, deer in deers do
			if deer.mode ~= "Cross" then
				local distance = if deer.model.Parent then (deer.position - playerPosition).Magnitude else math.huge
				if distance > furthest then
					chosen, furthest = deer, distance
				end
			end
		end
		if chosen then
			local look = workspace.CurrentCamera.CFrame.LookVector
			crossAhead(chosen, playerPosition, if look.Z < 0 then -1 else 1)
		end
	end

	if now >= nextSnort then
		nextSnort = now + random:NextNumber(12, 25)
		for _, deer in deers do
			if deer.model.Parent and deer.alpha > 0.8 and (deer.position - playerPosition).Magnitude < 80 then
				playFrom(snort, deer.model)
				break
			end
		end
	end
end)
